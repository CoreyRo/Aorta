[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Project
)

$ErrorActionPreference = 'Stop'
$binary = Join-Path $PSScriptRoot 'bin\artery.exe'
$skill = Join-Path $PSScriptRoot 'SKILL.md'
foreach ($file in @($binary, $skill)) {
    if (![IO.File]::Exists($file) -or [IO.File]::GetAttributes($file) -band [IO.FileAttributes]::ReparsePoint) {
        throw "Expected a regular file at $file. Run Build.ps1 to prepare the binary."
    }
}

$root = Get-Item -LiteralPath $Project -Force
if ($root -isnot [IO.DirectoryInfo]) { throw "Expected a project directory at $Project" }
for ($dir = $root; $null -ne $dir; $dir = $dir.Parent) {
    if ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw "Refusing to install through a linked directory at $dir"
    }
}

$parent = $root.FullName
foreach ($part in @('.agents', 'skills')) {
    $parent = Join-Path $parent $part
    $dir = [IO.Directory]::CreateDirectory($parent)
    if ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw "Refusing to install through a linked directory at $parent"
    }
}

$target = Join-Path $parent 'artery'
if (Test-Path -LiteralPath $target) { throw "Existing skill left unchanged at $target" }
$stage = Join-Path $parent ('.blood-stage-' + [Guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $stage)
try {
    [IO.File]::Copy($binary, (Join-Path $stage 'artery.exe'))
    [IO.File]::Copy($skill, (Join-Path $stage 'SKILL.md'))
    [IO.Directory]::Move($stage, $target)
} finally {
    if ([IO.Directory]::Exists($stage)) {
        Remove-Item -LiteralPath $stage -Recurse -Force
    }
}
Write-Output "Installed $target"
