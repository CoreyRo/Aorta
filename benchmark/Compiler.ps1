#requires -Version 7
$ErrorActionPreference = 'Stop'
$compiler = if ($env:BLOOD_BIN) {
    if (![IO.Path]::IsPathFullyQualified($env:BLOOD_BIN) -or
        [IO.Path]::GetExtension($env:BLOOD_BIN) -ne '.exe' -or ![IO.File]::Exists($env:BLOOD_BIN)) {
        throw 'Set BLOOD_BIN to the absolute path of the Blood compiler executable.'
    }
    (Get-Item -LiteralPath $env:BLOOD_BIN).FullName
} else {
    (Get-Command blood.exe -CommandType Application | Select-Object -First 1).Source
}
$version = & $compiler --version
if ($LASTEXITCODE -ne 0 -or "$version" -notmatch '^blood 0\.0\.30(?:\s|$)') {
    throw "Expected Blood 0.0.30. Got $version from $compiler"
}
$compiler
