#requires -Version 7.0
$ErrorActionPreference = 'Stop'
$cli = Join-Path $PSScriptRoot 'bin/artery.exe'
$fixtures = Join-Path $PSScriptRoot 'fixtures/repairs'
$cases = Get-Content -LiteralPath (Join-Path $fixtures 'cases.json') -Raw | ConvertFrom-Json
$guidance = @{
    old_syntax = 'Replace `let mut` with `let`'
    service_wiring = 'Clock|service|needs|effect'
    use_after_move = 'final read before|clone'
    cannot_mutate_immutable_borrow = 'mut|entries'
    unbound_name = 'recorded_at'
}
$root = Join-Path ([IO.Path]::GetTempPath()) ("blood repairs-" + [Guid]::NewGuid().ToString('N'))

function Test-Repair($case) {
    $directory = Join-Path $root $case.file
    $project = Join-Path $directory 'sample'
    $null = New-Item -ItemType Directory -Path $directory
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/sample') -Destination $project -Recurse
    Copy-Item -LiteralPath (Join-Path $fixtures $case.file) -Destination (Join-Path $project 'lib.blood') -Force

    $start = [Diagnostics.ProcessStartInfo]::new($cli)
    $start.WorkingDirectory = $project
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = [Text.Encoding]::UTF8
    $start.StandardErrorEncoding = [Text.Encoding]::UTF8
    $start.Environment['BLOOD_DB'] = Join-Path $directory 'db'
    $start.Environment['BLOOD_NO_VERDICT_CACHE'] = '1'
    $start.ArgumentList.Add('verify')
    $process = [Diagnostics.Process]::Start($start)
    try {
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (!$process.WaitForExit(240000)) {
            $process.Kill($true)
            $process.WaitForExit()
            throw "Timed out verifying $($case.file)"
        }
        $output = $stdout.GetAwaiter().GetResult()
        $errors = $stderr.GetAwaiter().GetResult()
        if ($process.ExitCode -ne 1) {
            throw "$($case.file) exited $($process.ExitCode), expected 1. $errors $output"
        }
    } finally {
        $process.Dispose()
    }

    $result = ConvertFrom-Json -InputObject $output
    $check = $result.stages[0]
    $primary = '^\[(?<phase>[^\]]+)\] rejected ' + [regex]::Escape($case.code) + ': '
    if ($result.ok -isnot [bool] -or $result.ok -or $check.name -cne 'check' -or
        $check.ok -isnot [bool] -or $check.ok -or $check.diagnostics[0] -cnotmatch $primary) {
        throw "$($case.file) expected primary check diagnostic $($case.code). $output"
    }
    $topic = if ($case.code -eq 'service_wiring') { 'effects' } elseif ($Matches.phase -ceq 'access' -or $case.code -in 'use_after_move','cannot_mutate_immutable_borrow') { 'ownership' } else { 'language' }
    $repair = $result.repair
    if (!$guidance.ContainsKey($case.code) -or $repair.code -cne $case.code -or
        $repair.action -isnot [string] -or $repair.action -notmatch $guidance[$case.code] -or
        $repair.topic -cne $topic -or $repair.rerun -isnot [array] -or
        $repair.rerun.Count -ne 1 -or $repair.rerun[0] -cne 'verify') {
        throw "$($case.file) invalid repair for $($case.code). $output"
    }
    Write-Host "PASS $($case.file) $($case.code)"
}

try {
    if ($cases.Count -ne 5 -or ($cases.file | Sort-Object -Unique).Count -ne 5) {
        throw 'Expected five distinct repair fixtures in cases.json'
    }
    foreach ($case in $cases) { Test-Repair $case }
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
