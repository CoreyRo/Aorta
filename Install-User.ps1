#requires -Version 7.0
[CmdletBinding()]
param(
    [string]$Destination = (Join-Path $env:LOCALAPPDATA 'Programs/Artery'),
    [switch]$AddToPath
)
$ErrorActionPreference = 'Stop'
$exe = Join-Path $PSScriptRoot 'bin/artery.exe'
if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Build first with ./Build.ps1 or use the Windows release ZIP.' }
& $exe doctor
if ($LASTEXITCODE -ne 0) { throw 'Check Blood 0.0.28 and BLOOD_BIN before installing.' }
$target = [IO.Directory]::CreateDirectory($Destination)
for ($dir = $target; $dir; $dir = $dir.Parent) {
    if ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked path refused at $dir" }
}
$file = Join-Path $target.FullName 'artery.exe'
if (Test-Path -LiteralPath $file) {
    if ((Get-Item -Force -LiteralPath $file).LinkType -or (Get-FileHash -LiteralPath $exe).Hash -ne (Get-FileHash -LiteralPath $file).Hash) {
        throw "An existing installation was left unchanged at $file. Move it aside before upgrading."
    }
} else { [IO.File]::Copy($exe,$file) }
if ($AddToPath) {
    if ($target.FullName.Contains(';')) { throw 'Invalid PATH entry' }
    $old = [Environment]::GetEnvironmentVariable('Path','User')
    if ($target.FullName -notin ($old -split ';')) {
        $new = (@($old,$target.FullName) | Where-Object { $_ }) -join ';'
        [Environment]::SetEnvironmentVariable('Path',$new,'User')
    }
    Write-Host 'Open a new terminal to use artery by name.'
}
Write-Host "Installed $file"
