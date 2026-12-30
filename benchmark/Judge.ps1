#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Case,
    [Parameter(Mandatory)][string]$Submission,
    [string]$Compiler = 'blood'
)

$ErrorActionPreference = 'Stop'
$result = [ordered]@{
    pass = $false; status = 'error'; compilerVersion = $null
    check = $null; lint = $null; test = $null; error = $null
}

function Reject([string]$Reason) {
    $result.status = 'rejected'
    throw $Reason
}

function Get-TreeFiles([IO.DirectoryInfo]$Directory) {
    if (!$Directory.Exists) { throw "Missing directory: $($Directory.Name)" }
    if ($Directory.Attributes -band [IO.FileAttributes]::ReparsePoint) { Reject 'Linked directory' }
    foreach ($item in Get-ChildItem -LiteralPath $Directory.FullName -Force) {
        if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.LinkType) {
            Reject 'Linked input'
        }
        if ($item.PSIsContainer) {
            Get-TreeFiles $item
        } else {
            $item
        }
    }
}

function Copy-IntoProject([IO.FileInfo]$File, [string]$RelativePath) {
    $target = Join-Path $project $RelativePath
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
    [IO.File]::Copy($File.FullName, $target, $true)
}

function Test-Protected([string]$Name) {
    $Name -like '*_tests.blood' -or $Name -in 'package.blood','workspace.blood','blood-lint.json'
}

function Invoke-Blood([string[]]$Arguments) {
    $info = [Diagnostics.ProcessStartInfo]::new($exe)
    $info.WorkingDirectory = $project
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardError = $true
    $info.RedirectStandardOutput = $true
    $info.Environment['BLOOD_DB'] = Join-Path $temp 'db'
    $info.Environment['BLOOD_NO_VERDICT_CACHE'] = '1'
    foreach ($arg in $Arguments) { $info.ArgumentList.Add($arg) }
    $proc = [Diagnostics.Process]::Start($info)
    try {
        $stdout = $proc.StandardOutput.ReadToEndAsync()
        $stderr = $proc.StandardError.ReadToEndAsync()
        if (!$proc.WaitForExit(240000)) {
            $proc.Kill($true)
            $proc.WaitForExit()
            throw "Timed out during $($Arguments[0])"
        }
        [void]$stderr.GetAwaiter().GetResult()
        $output = $stdout.GetAwaiter().GetResult()
        $data = $null
        if ($Arguments -contains '--json' -and $output) {
            try { $data = ConvertFrom-Json -InputObject $output } catch { }
        }
        @{ code = $proc.ExitCode; data = $data; output = $output }
    } finally { $proc.Dispose() }
}

$temp = Join-Path ([IO.Path]::GetTempPath()) ('blood-judge-' + [guid]::NewGuid().ToString('N'))
try {
    $exe = (Get-Command -Name $Compiler -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
    $caseDir = Get-Item -LiteralPath $Case
    if ($caseDir.Attributes -band [IO.FileAttributes]::ReparsePoint) { Reject 'Linked case' }
    $original = Get-Item -LiteralPath (Join-Path $caseDir.FullName 'project')
    $hidden = Get-Item -LiteralPath (Join-Path $caseDir.FullName 'hidden')
    $submitted = Get-Item -LiteralPath $Submission
    $project = Join-Path $temp 'project'
    [void][IO.Directory]::CreateDirectory($project)
    $protected = @{}
    $missingSources = @{}
    $publicFiles = @{}
    $hiddenFiles = @{}
    foreach ($file in Get-TreeFiles $original) {
        $path = [IO.Path]::GetRelativePath($original.FullName, $file.FullName)
        if (Test-Protected $file.Name) {
            $protected[$path] = (Get-FileHash -LiteralPath $file.FullName).Hash
            if ($file.Name -like '*_tests.blood') { $publicFiles[$path] = 0 }
            Copy-IntoProject $file $path
        } elseif ($file.Extension -eq '.blood') {
            $missingSources[$path] = $true
        }
    }
    if (!$protected.ContainsKey('package.blood')) { throw 'Missing baseline package manifest' }
    $seen = @{}
    foreach ($file in Get-TreeFiles $submitted) {
        $path = [IO.Path]::GetRelativePath($submitted.FullName, $file.FullName)
        if ($protected.ContainsKey($path)) {
            if ((Get-FileHash -LiteralPath $file.FullName).Hash -ne $protected[$path]) {
                Reject "Modified protected file: $path"
            }
            $seen[$path] = $true
        } elseif ($file.Name -like '*_tests.blood') {
            continue
        } elseif (Test-Protected $file.Name) {
            Reject "Added protected file: $path"
        } elseif ($file.Extension -eq '.blood') {
            Copy-IntoProject $file $path
            $missingSources.Remove($path)
        }
    }
    if ($seen.Count -ne $protected.Count) { Reject 'Missing protected file' }
    if ($missingSources.Count) {
        $missingPath = $missingSources.Keys | Sort-Object | Select-Object -First 1
        Reject "Missing baseline source: $missingPath"
    }
    foreach ($file in Get-TreeFiles $hidden) {
        if ($file.Name -notlike '*_tests.blood') { continue }
        $path = [IO.Path]::GetRelativePath($hidden.FullName, $file.FullName)
        if (Test-Path -LiteralPath (Join-Path $project $path)) { throw 'Hidden test path collision' }
        Copy-IntoProject $file $path
        $hiddenFiles[$path] = 0
    }
    if (!$hiddenFiles.Count) { throw 'Missing hidden test files' }

    $version = Invoke-Blood @('--version')
    if ($version.code -ne 0 -or $version.output -notmatch '^blood (0\.0\.28)(?:\s|$)') {
        throw 'Blood 0.0.28 is required'
    }
    $result.compilerVersion = $Matches[1]
    $check = Invoke-Blood @('check', '.', '--offline', '--json')
    $result.check = @{ exitCode = $check.code; pass = $check.code -eq 0 -and $check.data.ok -eq $true }
    $lint = Invoke-Blood @('lint', '--json')
    $result.lint = @{
        exitCode = $lint.code; errors = $lint.data.errors; warnings = $lint.data.warnings
        pass = $lint.code -eq 0 -and $lint.data.errors -eq 0 -and $lint.data.warnings -eq 0
    }
    $test = Invoke-Blood @('test', '--offline', '--json')
    $data = $test.data
    $publicCount = 0
    $hiddenCount = 0
    foreach ($choice in $data.choices) {
        if ($choice.observation.ran -lt 1) { continue }
        $path = $choice.path.Replace('/', [IO.Path]::DirectorySeparatorChar)
        if ($publicFiles.ContainsKey($path)) { $publicCount++; $publicFiles[$path]++ }
        if ($hiddenFiles.ContainsKey($path)) { $hiddenCount++; $hiddenFiles[$path]++ }
    }
    $missing = 0 -in $publicFiles.Values -or 0 -in $hiddenFiles.Values
    $result.test = @{
        exitCode = $test.code; publicExecuted = $publicCount; hiddenExecuted = $hiddenCount
        executed = $data.executed; passed = $data.passed; failed = $data.failed
        skipped = $data.skipped; refused = $data.refused; omitted = $data.omitted
        pass = $test.code -eq 0 -and $data.ok -eq $true -and !$missing -and
            $data.executed -gt 0 -and $data.executed -eq $data.passed -and
            $data.failed -eq 0 -and $data.skipped -eq 0 -and $data.refused -eq 0 -and $data.omitted -eq 0
    }
    $result.pass = $result.check.pass -and $result.lint.pass -and $result.test.pass
    $result.status = if ($result.pass) { 'passed' } else { 'failed' }
} catch {
    $result.error = $_.Exception.Message
} finally {
    if ([IO.Directory]::Exists($temp)) {
        try { [IO.Directory]::Delete($temp, $true) } catch {
            $result.pass = $false
            $result.status = 'error'
            $result.error = 'Temporary judge directory cleanup failed'
        }
    }
}
$result | ConvertTo-Json -Depth 4 -Compress
if (!$result.pass) { exit 1 }
exit 0
