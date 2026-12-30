#requires -Version 7.0
[CmdletBinding()]
param(
    [string]$Target = (Join-Path $env:LOCALAPPDATA 'Programs/Artery/artery.exe')
)

$ErrorActionPreference = 'Stop'

function Get-RegularExecutable([string]$Path, [string]$Name) {
    if ($Path -notmatch '^[a-zA-Z]:[\\/]' -or $Path.Substring(2).Contains(':')) {
        throw "Expected an absolute local drive path to $Name. Got $Path"
    }
    $file = Get-Item -LiteralPath ([IO.Path]::GetFullPath($Path)) -Force
    if ($file -isnot [IO.FileInfo] -or $file.Name -ine $Name -or
        $file.LinkType -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Expected a regular $Name at $Path"
    }
    for ($dir = $file.Directory; $dir; $dir = $dir.Parent) {
        if ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Linked directory refused at $dir"
        }
    }
    return $file.FullName
}

$bundled = Get-RegularExecutable (Join-Path $PSScriptRoot 'bin/aorta.exe') 'aorta.exe'
$installed = Get-RegularExecutable $Target 'artery.exe'
& $bundled update --migrate $installed
if ($LASTEXITCODE -ne 0) { throw "Aorta migration failed with exit code $LASTEXITCODE." }
