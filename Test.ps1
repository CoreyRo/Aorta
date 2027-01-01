#requires -Version 7.0
[CmdletBinding(DefaultParameterSetName = 'All')]
param(
    [Parameter(ParameterSetName = 'Integration')]
    [switch]$SkipSearch,
    [Parameter(ParameterSetName = 'Retrieval')]
    [switch]$SearchOnly
)

$ErrorActionPreference = 'Stop'
$fixtures = Join-Path $PSScriptRoot 'fixtures'
$root = Join-Path ([IO.Path]::GetTempPath()) ("aorta-" + [Guid]::NewGuid().ToString('N'))
$project = Join-Path $root 'sample'
$cli = Join-Path $project '.agents/skills/aorta/aorta.exe'

function Invoke-Checked {
    param([string]$File, [string[]]$Arguments, [int]$Expected = 0, [string]$Directory = $project)

    $start = [Diagnostics.ProcessStartInfo]::new($File)
    $start.WorkingDirectory = $Directory
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = [Text.Encoding]::UTF8
    $start.StandardErrorEncoding = [Text.Encoding]::UTF8
    $start.Environment['BLOOD_DB'] = Join-Path $root 'db'
    if ($Directory -ne $project -and $Directory -ne $root) {
        $start.Environment['BLOOD_DB'] = Join-Path $root ((Split-Path $Directory -Leaf) + '-db')
    }
    $start.Environment['BLOOD_NO_VERDICT_CACHE'] = '1'
    foreach ($argument in $Arguments) { $start.ArgumentList.Add($argument) }

    $process = [Diagnostics.Process]::Start($start)
    try {
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (!$process.WaitForExit(240000)) {
            $process.Kill($true)
            $process.WaitForExit()
            throw "Timed out running $File $Arguments"
        }
        $output = $stdout.GetAwaiter().GetResult()
        $errors = $stderr.GetAwaiter().GetResult()
        if ($process.ExitCode -ne $Expected) {
            throw "$File $Arguments exited $($process.ExitCode), expected $Expected. $errors $output"
        }
        return $output
    } finally {
        $process.Dispose()
    }
}

function Invoke-Probe {
    param([string[]]$Arguments, [int]$Expected = 0, [string]$Directory = $project)

    $output = Invoke-Checked $cli $Arguments $Expected $Directory
    $result = ConvertFrom-Json -InputObject $output
    if ($result.ok -isnot [bool] -or $result.ok -ne ($Expected -eq 0)) {
        throw "Unexpected result for $Arguments. $output"
    }
    return $result
}

function Set-Fixture([string]$Name) {
    Copy-Item -LiteralPath (Join-Path $fixtures $Name) -Destination (Join-Path $project 'lib.blood') -Force
}

function Test-Package {
    $context = Invoke-Probe @('context')
    if ($context.map -notmatch 'record') { throw 'Missing record in package map' }
    $symbol = Invoke-Probe @('context', 'sample.record')
    if ($symbol.signature -notmatch 'record') { throw 'Missing record signature' }
    $utf8 = Invoke-Probe @('reuse', 'utf8')
    if ($utf8.probes[1].output -notmatch 'utf8') { throw 'Missing utf8 library match' }
    $record = Invoke-Probe @('reuse', 'record')
    if ($record.probes[2].output -notmatch 'sample\.record') { throw 'Missing sample.record match' }
    $missing = Invoke-Probe @('reuse', 'parquet')
    if ($missing.probes[1].empty -ne $true) { throw 'Expected an empty parquet search' }
    if (!(Invoke-Probe @('ask', 'errdefer')).hits.Count) { throw 'Missing errdefer hits' }

    Set-Fixture 'type-error.txt'
    $invalid = Invoke-Probe @('verify') 1
    if ($invalid.stages[0].name -ne 'check' -or ($invalid.stages[0].diagnostics -join ' ') -notmatch 'type_mismatch') {
        throw 'Expected a type_mismatch during check'
    }
    Set-Fixture 'wrong-result.txt'
    $failed = (Invoke-Probe @('verify', 'record captures elapsed time') 1).stages[-1]
    if ($failed.name -ne 'test' -or $failed.counts.failed -ne 1 -or ($failed.diagnostics -join ' ') -notmatch '0 != 7|assertion') {
        throw 'Expected one failed assertion in the filtered test'
    }
    Set-Fixture 'sample/lib.blood'
    $unmatched = Invoke-Probe @('verify', 'missing-test-name') 1
    if ($unmatched.stages[-1].name -ne 'test') { throw 'Missing filter should fail at test' }
    $good = Invoke-Probe @('finish')
    if (($good.stages.name -join ',') -ne 'check,lint,test' -or $good.stages[-1].counts.executed -ne 2) {
        throw 'Expected check, lint and two executed tests'
    }
    $stale = Invoke-Probe @('finish') 2 $root
    if ($stale.error -notmatch 'store-only') { throw 'Expected refusal outside the package' }
    Write-Host 'Package checks passed'
}

function Test-Search {
    $failures = @()
    foreach ($name in 'queries', 'holdout', 'transfer') {
        $cases = Get-Content -LiteralPath (Join-Path $fixtures "$name.json") -Raw | ConvertFrom-Json
        if (!$cases.Count) { throw "Empty fixture set $name" }
        $first = 0
        $top5 = 0
        foreach ($case in $cases) {
            $answer = Invoke-Probe @('ask', $case.query)
            $rank = 0
            $matched = $false
            foreach ($hit in ($answer.hits | Select-Object -First 5)) {
                $rank++
                if ($case.topics -ccontains $hit.topic -and $hit.text -match $case.pattern) {
                    $matched = $true
                    if ($rank -eq 1) { $first++ }
                    $top5++
                    break
                }
            }
            if (!$matched) { Write-Host "MISS $($case.query)" }
        }
        $total = $cases.Count
        Write-Host "$name  top 1 $first/$total  top 5 $top5/$total"
        if ($first * 10 -lt $total * 3 -or $top5 * 5 -lt $total * 4) { $failures += $name }
    }
    if ($failures.Count) { throw "Below 30% top 1 or 80% top 5 in $failures" }
}

[void][IO.Directory]::CreateDirectory($root)
try {
    if ($PSCmdlet.ParameterSetName -eq 'All') {
        $sourceDb = Join-Path $root 'source-db'
        & (Join-Path $PSScriptRoot 'Build.ps1') -Database $sourceDb
        $native = Join-Path $PSScriptRoot 'native'
        $compiler = if ($env:BLOOD_BIN) { $env:BLOOD_BIN } else { (Get-Command blood.exe -CommandType Application).Source }
        foreach ($verb in 'check','lint','test') {
            Invoke-Checked $compiler @('--db',$sourceDb,$verb) 0 $native
        }
    }
    Copy-Item -LiteralPath (Join-Path $fixtures 'sample') -Destination $project -Recurse
    $install = @('-NoProfile', '-NonInteractive', '-File', (Join-Path $PSScriptRoot 'Install.ps1'), '-Project', $project)
    $pwsh = Join-Path $PSHOME 'pwsh.exe'
    Invoke-Checked $pwsh $install
    $null = Invoke-Checked $pwsh $install 1
    $doctor = Invoke-Probe @('doctor')
    if ($doctor.version -notmatch '^blood 0\.0\.30(?:\s|$)' -or !$doctor.topics.Count) { throw 'Expected Blood 0.0.30 and guide topics' }
    Write-Host $doctor.version
    if (!$SearchOnly) { Test-Package }
    if (!$SkipSearch) { Test-Search }
    if ($PSCmdlet.ParameterSetName -eq 'All') {
        & "$PSScriptRoot/Test-Repairs.ps1"
        & "$PSScriptRoot/Test-Agent.ps1"
        & "$PSScriptRoot/Test-Update.ps1"
        foreach ($name in 'baseline','assisted') {
            $submission = Join-Path $root $name
            Copy-Item -LiteralPath (Join-Path $PSScriptRoot "comparisons/$name") -Destination $submission -Recurse
            Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'comparisons/acceptance.txt') -Destination (Join-Path $submission 'acceptance_tests.blood')
            $proof = Invoke-Probe @('verify','acceptance') 0 $submission
            if ($proof.stages[-1].counts.executed -ne 2) { throw "Missing acceptance tests for $name" }
            Write-Host "$name passed both independent acceptance tests"
        }
    }
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction Stop
}
