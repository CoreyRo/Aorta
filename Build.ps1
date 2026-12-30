[CmdletBinding()]
param(
    [string]$Database = (Join-Path $env:LOCALAPPDATA 'Artery\build-db')
)

$ErrorActionPreference = 'Stop'
$compiler = $env:BLOOD_BIN
if ($compiler) {
    if ($compiler -notmatch '^(?:[a-z]:[\\/]|\\\\)' -or
        [IO.Path]::GetExtension($compiler) -ne '.exe' -or ![IO.File]::Exists($compiler)) {
        throw 'Set BLOOD_BIN to the absolute path of the Blood compiler executable.'
    }
} else {
    $compiler = (Get-Command blood.exe -CommandType Application).Source
}

$version = & $compiler --version
if ($LASTEXITCODE -ne 0 -or "$version" -notmatch '^blood 0\.0\.28(?:\s|$)') {
    throw "Expected Blood 0.0.28. Got $version from $compiler"
}

$Database = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Database)
$bin = Join-Path $PSScriptRoot 'bin'
$output = Join-Path $bin 'artery.exe'
[void][IO.Directory]::CreateDirectory($bin)
if ([IO.File]::GetAttributes($bin) -band [IO.FileAttributes]::ReparsePoint) {
    throw "Refusing to build into a linked directory at $bin"
}

Push-Location -LiteralPath (Join-Path $PSScriptRoot 'native')
try {
    & $compiler --db $Database build -o $output
    if ($LASTEXITCODE -ne 0 -or ![IO.File]::Exists($output)) {
        throw "Blood build failed with exit code $LASTEXITCODE"
    }
    Write-Output "Built $output"
} finally {
    Pop-Location
}
