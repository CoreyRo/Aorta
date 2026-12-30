#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Candidate,
    [Parameter(Mandatory)][string]$Champion,
    [switch]$Speed,
    [switch]$Blind
)

$ErrorActionPreference = 'Stop'

function Read-Cases([string[]]$Suites) {
    foreach ($suite in $Suites) {
        $path = Join-Path $PSScriptRoot "fixtures/$suite.json"
        $cases = ConvertFrom-Json -InputObject (Get-Content -LiteralPath $path -Raw) -NoEnumerate
        if ($cases -isnot [array] -or !$cases.Count) { throw "Empty or invalid fixture suite $suite" }
        foreach ($case in $cases) {
            if (!$case.query -or !$case.pattern -or !$case.topics.Count) { throw "Incomplete fixture in $suite" }
            [pscustomobject]@{ Suite = $suite; Query = $case.query; Topics = $case.topics; Pattern = $case.pattern }
        }
    }
}

function Invoke-Ranking([string]$Executable, [string]$Payload, [int]$Count) {
    $start = [Diagnostics.ProcessStartInfo]::new($Executable)
    $start.ArgumentList.Add('rank-batch')
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardInputEncoding = [Text.UTF8Encoding]::new($false)
    $start.StandardOutputEncoding = $start.StandardErrorEncoding = [Text.Encoding]::UTF8
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $process = [Diagnostics.Process]::Start($start)
    try {
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        $write = $process.StandardInput.WriteAsync($Payload)
        if (!$write.Wait(60000)) { throw "Timed out writing to $Executable" }
        $process.StandardInput.Close()
        if (!$process.WaitForExit(240000)) { throw "Timed out waiting for $Executable" }
        $raw = $stdout.GetAwaiter().GetResult()
        $errors = $stderr.GetAwaiter().GetResult()
        $timer.Stop()
        if ($process.ExitCode) { throw "$Executable exited $($process.ExitCode). $errors" }
        $rows = ConvertFrom-Json -InputObject $raw -NoEnumerate
        if ($rows -isnot [array] -or $rows.Count -ne $Count) { throw "$Executable returned an invalid batch size" }
        foreach ($row in $rows) {
            if ($row -isnot [array] -or $row.Count -gt 5) { throw "$Executable returned an invalid hit list" }
            foreach ($hit in $row) {
                if ($hit.topic -isnot [string] -or $hit.text -isnot [string] -or $null -eq $hit.line -or $null -eq $hit.score) {
                    throw "$Executable returned an invalid hit"
                }
            }
        }
        [pscustomobject]@{ Rows = $rows; Raw = $raw; Milliseconds = $timer.Elapsed.TotalMilliseconds }
    } finally {
        if (!$process.HasExited) {
            $process.Kill($true)
            $process.WaitForExit()
        }
        $process.Dispose()
    }
}

function Get-Ranks($Cases, $Rows) {
    for ($i = 0; $i -lt $Cases.Count; $i++) {
        $case = $Cases[$i]
        $rank = 0
        for ($j = 0; $j -lt $Rows[$i].Count; $j++) {
            $hit = $Rows[$i][$j]
            if ($case.Topics -ccontains $hit.topic -and $hit.text -match $case.Pattern) {
                $rank = $j + 1
                break
            }
        }
        $rank
    }
}

function Get-Median($Times) {
    $ordered = @($Times | Sort-Object)
    $mid = [int][math]::Floor($ordered.Count / 2)
    ($ordered[$mid] + $ordered[$ordered.Count - 1 - $mid]) / 2
}

function Compare-Suites([string[]]$Suites, [switch]$MeasureSpeed, [switch]$AggregateOnly) {
    $cases = @(Read-Cases $Suites)
    $payload = ConvertTo-Json -InputObject @($cases.Query) -Compress
    $results = @{}
    $times = @{ champion = @(); candidate = @() }
    $rounds = if ($MeasureSpeed) { 7 } else { 1 }
    for ($r = 0; $r -lt $rounds; $r++) {
        $order = if ($r % 2) { 'candidate','champion' } else { 'champion','candidate' }
        foreach ($name in $order) {
            $batch = Invoke-Ranking $executables[$name] $payload $cases.Count
            $ranks = @(Get-Ranks $cases $batch.Rows)
            if ($r -eq 0) {
                $results[$name] = @{ Rows = $batch.Rows; Ranks = $ranks; Raw = $batch.Raw }
            } elseif ($results[$name].Raw -cne $batch.Raw) {
                throw "Unstable hit lists from $name"
            }
            if (!$MeasureSpeed -or $r -gt 0) { $times[$name] += $batch.Milliseconds }
        }
    }

    $totalFirst = @{ champion = 0; candidate = 0 }
    $totalRR = @{ champion = 0.0; candidate = 0.0 }
    $noLoss = $true
    foreach ($suite in $Suites) {
        $top5 = @{}
        foreach ($name in 'champion','candidate') {
            $first = $five = $count = 0
            $rr = 0.0
            for ($i = 0; $i -lt $cases.Count; $i++) {
                if ($cases[$i].Suite -ne $suite) { continue }
                $count++
                $rank = $results[$name].Ranks[$i]
                if ($rank -eq 1) { $first++ }
                if ($rank -gt 0) { $rr += 1.0 / $rank }
                if ($rank -in 1..5) {
                    $five++
                } elseif (!$AggregateOnly) {
                    $shown = @($results[$name].Rows[$i] | Select-Object -First 5 | ForEach-Object { "$($_.topic):$($_.line) $($_.text)" })
                    Write-Host "MISS $name $suite [$($cases[$i].Query)]  top 5 [$($shown -join ' | ')]"
                }
            }
            $top5[$name] = $five
            $totalFirst[$name] += $first
            $totalRR[$name] += $rr
            Write-Host ('{0} {1}  top1 {2}/{3}  top5 {4}/{3}  MRR {5:F6}' -f $suite,$name,$first,$count,$five,($rr/$count))
        }
        if ($top5.candidate -lt $top5.champion) { $noLoss = $false }
    }

    $medians = @{}
    foreach ($name in 'champion','candidate') {
        $medians[$name] = Get-Median $times[$name]
        Write-Host ('overall {0}  top1 {1}/{2}  MRR {3:F6}  elapsed {4:F2} ms (median of {5})' -f $name,$totalFirst[$name],$cases.Count,($totalRR[$name]/$cases.Count),$medians[$name],$times[$name].Count)
    }
    $identical = $results.candidate.Raw -ceq $results.champion.Raw
    $qualityWin = $noLoss -and $totalFirst.candidate -ge $totalFirst.champion -and ($totalRR.candidate - $totalRR.champion) -gt 1e-10
    if ($AggregateOnly) {
        return ($noLoss -and $totalFirst.candidate -ge $totalFirst.champion -and
            $totalRR.candidate + 1e-10 -ge $totalRR.champion)
    }
    $wins = 0
    for ($i = 0; $i -lt $times.candidate.Count; $i++) {
        if ($times.candidate[$i] -lt $times.champion[$i]) { $wins++ }
    }
    $speedWin = $MeasureSpeed -and $identical -and $wins -ge 5 -and
        $medians.candidate -lt 0.90 * $medians.champion -and
        (Get-FileHash $executables.candidate).Hash -ne (Get-FileHash $executables.champion).Hash
    return ($qualityWin -or $speedWin)
}

try {
    $executables = @{
        candidate = (Get-Item -LiteralPath $Candidate).FullName
        champion = (Get-Item -LiteralPath $Champion).FullName
    }
    $keep = Compare-Suites @('queries','holdout','transfer','blind','unseen') -MeasureSpeed:$Speed
    if ($Blind) {
        Write-Host 'Blind evaluation'
        $safe = Compare-Suites @('locked') -AggregateOnly
        $keep = $keep -and $safe
    }
    if ($keep) { Write-Host 'Verdict KEEP'; exit 0 }
    Write-Host 'Verdict REJECT'
    exit 1
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 2
}
