#requires -Version 7.0
[CmdletBinding()]
param([string]$LegacyExe)

$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ("Aorta update " + [Guid]::NewGuid().ToString('N'))
$source = Join-Path $root 'native'
$install = Join-Path $root 'installed with spaces'
$exe = Join-Path $install 'aorta.exe'
$candidate = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot 'bin/aorta.exe')).Path
$candidateHash = (Get-FileHash -LiteralPath $candidate).Hash.ToLowerInvariant()
$version = & $candidate version
if ($LASTEXITCODE -or !$version) { throw 'Build Aorta before testing the updater.' }
$channel = if ($version.Contains('-nightly.')) { 'nightly' } else { 'stable' }
$manifest = @{ version = $version; blood = '0.0.30'; sha256 = $candidateHash; channel = $channel }
$payload = $candidate
$compiler = if ($env:BLOOD_BIN) { $env:BLOOD_BIN } else { (Get-Command blood.exe -CommandType Application).Source }

function Invoke-Fixture([string[]]$Arguments, [bool]$Success = $true, [switch]$Notify, [string]$BloodBin = $compiler) {
    $start = [Diagnostics.ProcessStartInfo]::new($exe)
    $start.WorkingDirectory = $install
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.RedirectStandardInput = $true
    foreach ($arg in $Arguments) { $start.ArgumentList.Add($arg) }
    $start.Environment['BLOOD_BIN'] = $BloodBin
    $start.Environment['AORTA_CHANNEL'] = $channel
    $start.Environment['AORTA_NO_UPDATE_CHECK'] = if ($Notify) { '0' } else { '1' }
    $start.Environment['LOCALAPPDATA'] = Join-Path $root 'local profile'
    $start.Environment['AORTA_FIXTURE_MANIFEST'] = ConvertTo-Json -Compress $manifest
    $start.Environment['AORTA_FIXTURE_PAYLOAD'] = $payload
    $process = [Diagnostics.Process]::Start($start)
    try {
        $process.StandardInput.Close()
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (!$process.WaitForExit(60000)) {
            $process.Kill($true)
            throw "Timed out running aorta $Arguments"
        }
        $output = ($stdout.GetAwaiter().GetResult() + $stderr.GetAwaiter().GetResult()).Trim()
        if (($process.ExitCode -eq 0) -ne $Success) {
            throw "Unexpected exit $($process.ExitCode) running aorta $Arguments. $output"
        }
        return $output
    } finally { $process.Dispose() }
}

function Assert-Installed([string]$Hash, [string]$Version) {
    if ((Get-FileHash -LiteralPath $exe).Hash -ne $Hash) { throw "Installed executable differs from expected $Version" }
    $reported = Invoke-Fixture -Arguments '--version'
    if ($reported -notmatch [regex]::Escape($Version)) { throw "Expected $Version, got $reported" }
}

function Replace-Once([string]$Content, [string]$Before, [string]$After) {
    if ([regex]::Matches($Content, [regex]::Escape($Before)).Count -ne 1) {
        throw "Expected one fixture substitution for $Before"
    }
    $Content.Replace($Before, $After)
}

try {
    [void][IO.Directory]::CreateDirectory($source)
    [void][IO.Directory]::CreateDirectory($install)
    Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'native') -Filter '*.blood' -File |
        Copy-Item -Destination $source
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Build.ps1') -Destination $root
    $versionFile = Join-Path $source 'update.blood'
    $sourceText = Replace-Once ([IO.File]::ReadAllText($versionFile)) ('priv const AORTA_VERSION: str = "' + $version + '"') 'priv const AORTA_VERSION: str = "0.1.9"'
    [IO.File]::WriteAllText($versionFile, $sourceText)
    $ioFile = Join-Path $source 'update_io.blood'
    $sourceText = [IO.File]::ReadAllText($ioFile)
    foreach ($name in 'fetch_manifest', 'fetch_candidate') {
        $sourceText = Replace-Once $sourceText "priv fn ${name}(" "priv fn unused_real_${name}("
    }
    $sourceText += @"

priv fn fetch_manifest(channel: str, quiet: bool) -> str needs { std.sys.Env, std.sys.Process } {
    if channel != "$channel" { return "" }
    std.sys.Env.var("AORTA_FIXTURE_MANIFEST") ?? ""
}

priv fn fetch_candidate(version: str, destination: str) -> bool needs { std.sys.Env, std.sys.Process, std.sys.Fs } {
    let path = std.sys.Env.var("AORTA_FIXTURE_PAYLOAD") ?? return false
    (try std.sys.Fs.copy_file(path, destination)).is_ok()
}
"@
    [IO.File]::WriteAllText($ioFile, $sourceText)
    & (Join-Path $root 'Build.ps1') -Database (Join-Path $root 'build db')
    Copy-Item -LiteralPath (Join-Path $root 'bin/aorta.exe') -Destination $exe
    $previousHash = (Get-FileHash -LiteralPath $exe).Hash
    Assert-Installed $previousHash '0.1.9'
    Copy-Item "$PSScriptRoot/fixtures/sample/package.blood" $install
    if ((Invoke-Fixture -Arguments 'chat').Contains('available (')) { throw 'Disabled check displayed a notice' }
    if (!(Invoke-Fixture -Arguments 'chat' -Notify).Contains("Aorta $version available")) { throw 'Missing startup notice' }
    if ((Invoke-Fixture -Arguments 'chat' -Notify).Contains('available (')) { throw 'Repeated daily notice' }
    $null = Invoke-Fixture -Arguments @('update','--channel','untrusted') -Success $false

    $checked = Invoke-Fixture -Arguments @('update', '--check')
    if (!$checked.Contains($version)) { throw "Missing available version in check output. $checked" }
    Assert-Installed $previousHash '0.1.9'

    $manifest.sha256 = '0' * 64
    $failure = Invoke-Fixture -Arguments 'update' -Success $false
    if ($failure -notmatch 'hash|digest|sha') { throw "Unexpected hash failure. $failure" }
    Assert-Installed $previousHash '0.1.9'
    $manifest.sha256 = $candidateHash
    $manifest.blood = '0.0.29'
    $failure = Invoke-Fixture -Arguments 'update' -Success $false
    if (!$failure.Contains('requires Blood 0.0.29')) { throw "Unexpected compatibility failure. $failure" }
    Assert-Installed $previousHash '0.1.9'
    $manifest.blood = '0.0.30'

    $null = Invoke-Fixture -Arguments 'update'
    Assert-Installed $candidateHash $version
    if ((Get-FileHash -LiteralPath "$exe.previous.exe").Hash -ne $previousHash -or
        [IO.File]::ReadAllText("$exe.previous.exe.sha256") -ne $previousHash) { throw 'Backup or digest differs from original executable' }
    # A rollback with the wrong compiler must leave both images available for retry.
    $failure = Invoke-Fixture -Arguments @('update', '--rollback') -BloodBin (Join-Path $root 'missing.exe') -Success $false
    if (!$failure.Contains('doctor failed')) { throw "Unexpected rollback failure. $failure" }
    Assert-Installed $candidateHash $version
    $null = Invoke-Fixture -Arguments @('update', '--rollback')
    Assert-Installed $previousHash '0.1.9'
    if ((Get-FileHash -LiteralPath "$exe.previous.exe").Hash -ne $candidateHash -or
        [IO.File]::ReadAllText("$exe.previous.exe.sha256") -ne $candidateHash) { throw 'Rollback lost the candidate or its digest' }
    $installer = Join-Path $PSScriptRoot 'Install-User.ps1'
    $fresh = Join-Path $root 'fresh install'
    $null = & $installer -Destination $fresh
    $null = & $installer -Destination $fresh
    if ((Get-FileHash -LiteralPath "$fresh/aorta.exe").Hash -ne $candidateHash) { throw 'User installer copied an unexpected executable' }
    try {
        $null = & $installer -Destination $install
        throw 'Installer overwrote a different version'
    } catch {
        if ($_.Exception.Message -notlike 'An existing installation was left unchanged*') { throw }
    }
    Assert-Installed $previousHash '0.1.9'
    if ($LegacyExe) {
        $legacy = Join-Path $root 'legacy'
        [void][IO.Directory]::CreateDirectory($legacy)
        $old = Join-Path $legacy 'artery.exe'
        $new = Join-Path $legacy 'aorta.exe'
        Copy-Item -LiteralPath $LegacyExe -Destination $old
        $hash = (Get-FileHash $old).Hash
        $null = & "$PSScriptRoot/Upgrade.ps1" -Target $old
        $null = & "$PSScriptRoot/Upgrade.ps1" -Target $old
        if ((Get-FileHash $new).Hash -ne $candidateHash -or (Get-FileHash $old).Hash -ne $hash) { throw 'Migration failed' }
        Write-Host 'Verified side-by-side migration from Artery.'
    }

    $payload = Join-Path $root 'broken candidate.exe'
    [IO.File]::WriteAllText($payload, 'Not an executable')
    $manifest.sha256 = (Get-FileHash -LiteralPath $payload).Hash.ToLowerInvariant()
    $failure = Invoke-Fixture -Arguments 'update' -Success $false
    if ($failure -notmatch 'restor|health|roll.*back') { throw "Unexpected post-install failure. $failure" }
    Assert-Installed $previousHash '0.1.9'
    Write-Output 'Offline update checks passed.'
} finally {
    $temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\', '/')
    if ((Split-Path -Parent ([IO.Path]::GetFullPath($root))) -eq $temp -and
        (Split-Path -Leaf $root) -match '^Aorta update [0-9a-f]{32}$' -and
        (Test-Path -LiteralPath $root)) {
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
