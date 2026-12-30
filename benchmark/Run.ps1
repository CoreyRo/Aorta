#requires -Version 7.0
[CmdletBinding()]
param([Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Run, [switch]$Confirmation, [switch]$Claude)
$ErrorActionPreference = 'Stop'
$folder = Join-Path $PSScriptRoot "results/$Run"
$suite = if ($Confirmation) { 'confirmation' } else { 'cases' }
$cases = Join-Path $PSScriptRoot $suite
$ids = if ($Confirmation) { 'alarm-debounce','label-expansion' } else { 'scanner-runs','manifest-pages','dispatch-quota' }
$exe = Join-Path $PSScriptRoot '../bin/artery.exe'
$actual = Get-ChildItem $cases -Recurse -File | Sort-Object FullName | ForEach-Object {
    "$((Get-FileHash -LiteralPath $_.FullName).Hash) $([IO.Path]::GetRelativePath($cases,$_.FullName))"
}
if (Compare-Object (Get-Content "$PSScriptRoot/$suite.sha256") $actual) { throw 'Benchmark case drift' }
[void](New-Item -ItemType Directory -Path $folder)
$binary = (Get-FileHash $exe).Hash
$binary | Set-Content "$folder/binary.sha256"
$ids | Set-Content "$folder/tasks.txt"
if ($Claude) { 'claude-opus-5-6' | Set-Content "$folder/claude.txt" }
[void](New-Item -ItemType Directory -Path "$folder/frozen")
Copy-Item $exe "$folder/frozen/"
Copy-Item "$PSScriptRoot/../native" "$folder/frozen/native" -Recurse
foreach ($id in $ids) {
    $arms = if ($id -eq $ids[1]) { 'blood','stock' } else { 'stock','blood' }
    foreach ($arm in $arms) {
        if ((Get-FileHash $exe).Hash -ne $binary) { throw 'Benchmark binary changed' }
        Write-Host "Starting $id $arm"
        $result = & "$PSScriptRoot/Trial.ps1" -Case "$cases/$id" -Arm $arm -Output "$folder/$id-$arm" -Vm:($Confirmation -or $Claude) -Claude:$Claude
        $row = ($result -join [Environment]::NewLine) | ConvertFrom-Json
        Write-Host "$id $arm ok=$($row.completed_pass) time=$($row.elapsed_seconds) tokens=$($row.usage.input_tokens)/$($row.usage.output_tokens) grade=$($row.judge.status)"
        if ($row.judge.status -eq 'error' -or ($row.exit_code -eq 2 -and !$row.usage_records)) { throw "Check infrastructure in $id-$arm" }
    }
}
