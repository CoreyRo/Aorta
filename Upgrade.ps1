#requires -Version 7.0
[CmdletBinding()]
param(
    [string]$Target = (Join-Path $env:LOCALAPPDATA 'Programs/Artery/artery.exe')
)

$ErrorActionPreference = 'Stop'
$v1Hash = 'C179B2491F8B00D2782B6F8DABCE503DE72CD76A590B88AA179357DCAA654F24'

function Get-ArteryFile([string]$Path) {
    if ($Path -notmatch '^[a-zA-Z]:[\\/]' -or $Path.Substring(2).Contains(':')) {
        throw "Expected an absolute local drive path to artery.exe. Got $Path"
    }
    $file = Get-Item -LiteralPath ([IO.Path]::GetFullPath($Path)) -Force
    if ($file -isnot [IO.FileInfo] -or $file.Name -ine 'artery.exe' -or
        $file.LinkType -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Expected a regular artery.exe at $Path"
    }
    for ($dir = $file.Directory; $dir; $dir = $dir.Parent) {
        if ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Linked directory refused at $dir"
        }
    }
    return $file.FullName
}

$bundled = Get-ArteryFile (Join-Path $PSScriptRoot 'bin/artery.exe')
$installed = Get-ArteryFile $Target
if ($installed -ieq $bundled) { throw 'Target must be the installed copy of Artery.' }
if ((Get-FileHash -LiteralPath $installed).Hash -ne $v1Hash) {
    throw "Expected the official Artery 0.1.0 executable at $installed"
}
if ((Get-FileHash -LiteralPath $bundled).Hash -eq $v1Hash) {
    throw 'Run Upgrade.ps1 from the extracted newer release ZIP.'
}

& $bundled update --upgrade-from-v1 $installed
if ($LASTEXITCODE -ne 0) { throw "Artery update failed with exit code $LASTEXITCODE." }

$installed = Get-ArteryFile $installed
if ((Get-FileHash -LiteralPath $installed).Hash -eq $v1Hash) {
    throw "The 0.1.0 executable is still installed at $installed"
}
& $installed --version
if ($LASTEXITCODE -ne 0) { throw "Version check failed at $installed" }
& $installed doctor
if ($LASTEXITCODE -ne 0) { throw "Doctor failed at $installed" }
