#requires -Version 7.0
[CmdletBinding()]
param(
    [string]$Destination = (Join-Path $env:LOCALAPPDATA 'Programs/Aorta'),
    [switch]$AddToPath
)
$ErrorActionPreference = 'Stop'

function Assert-RegularPath([string]$Path) {
    for ($item = $Path; $item; $item = [IO.Path]::GetDirectoryName($item)) {
        $entry = Get-Item -LiteralPath $item -Force -ErrorAction Ignore
        if ($entry -and ($entry.LinkType -or ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint))) {
            throw "Linked path refused at $item"
        }
    }
}

$exe = Join-Path $PSScriptRoot 'bin/aorta.exe'
Assert-RegularPath $exe
if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Build first with ./Build.ps1 or use the Windows release ZIP.' }
$target = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
$file = Join-Path $target 'aorta.exe'
Assert-RegularPath $file
if ($AddToPath -and $target.Contains(';')) { throw 'Invalid PATH entry' }
& $exe doctor
if ($LASTEXITCODE -ne 0) { throw 'Check Blood 0.0.30 and BLOOD_BIN before installing.' }
[void][IO.Directory]::CreateDirectory($target)
if (Test-Path -LiteralPath $file) {
    if (!(Test-Path -LiteralPath $file -PathType Leaf) -or (Get-FileHash -LiteralPath $exe).Hash -ne (Get-FileHash -LiteralPath $file).Hash) {
        throw "An existing installation was left unchanged at $file. Move it aside before upgrading."
    }
} else { [IO.File]::Copy($exe,$file) }
if ($AddToPath) {
    $old = [Environment]::GetEnvironmentVariable('Path','User')
    if ($target -notin ($old -split ';')) {
        $new = (@($old,$target) | Where-Object { $_ }) -join ';'
        [Environment]::SetEnvironmentVariable('Path',$new,'User')
    }
    Write-Host 'Open a new terminal to use aorta by name.'
}
Write-Host "Installed $file"
