#requires -Version 7
# Execute trusted local submissions including the candidate's own tests.
[CmdletBinding()]
param([ValidateSet('paired','confirmation','opus')][string]$Run = 'confirmation', [switch]$ApiHosts, [switch]$Published)
if ($ApiHosts -and $Run -ne 'opus') { throw 'API hosts require the opus dataset' }
$arms = if ($ApiHosts) { 'pi','opencode' } else { 'stock','blood' }
$ErrorActionPreference = 'Stop'
if ($Published -and $Run -ne 'opus') { throw 'Published submissions cover Opus only' }
$dataset = if ($Published) { 'evidence' } else { 'results' }
$cases = if ($Run -eq 'paired') { 'cases' } else { 'confirmation' }
$blood = if ($env:BLOOD_BIN) { $env:BLOOD_BIN } else { (Get-Command blood.exe -CommandType Application).Source }
$base = Join-Path ([IO.Path]::GetTempPath()) ("blood-replay-" + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($base)
try {
    foreach ($case in (Get-ChildItem "$PSScriptRoot/$cases" -Directory)) {
        foreach ($arm in $arms) {
            $id = "$($case.Name)-$arm"
            $project = Join-Path $base $id
            Copy-Item -LiteralPath "$PSScriptRoot/$dataset/$Run/$id/submission" -Destination $project -Recurse
            $extra = Join-Path $project 'acceptance_tests.blood'
            if (Test-Path -LiteralPath $extra) { throw "Acceptance path collision $id" }
            Copy-Item -LiteralPath "$($case.FullName)/hidden/acceptance_tests.blood" -Destination $extra
            Push-Location $project
            try {
                foreach ($engine in 'vm','native') {
                    Write-Host "$id $engine"
                    & $blood --db "$base/db-$id-$engine" test --offline --engine $engine
                    if ($LASTEXITCODE) { throw "Failed $id $engine" }
                }
            } finally { Pop-Location }
        }
    }
} finally {
    if ((Resolve-Path -LiteralPath $base).ProviderPath -ne $base) { throw "Unexpected cleanup path $base" }
    Remove-Item -LiteralPath $base -Recurse -Force
}
