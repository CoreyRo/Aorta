#requires -Version 7
[CmdletBinding()]
param([Parameter(Mandatory)][ValidateRange(0.01,5)][decimal]$Budget)
$ErrorActionPreference='Stop'
$cases = Join-Path $PSScriptRoot 'confirmation'
$folder = Join-Path $PSScriptRoot 'results/opus'
$actual = Get-ChildItem $cases -File -Recurse | Sort-Object FullName | ForEach-Object {
    "$((Get-FileHash -LiteralPath $_.FullName).Hash) $([IO.Path]::GetRelativePath($cases,$_.FullName))"
}
if (Compare-Object (Get-Content "$PSScriptRoot/confirmation.sha256") $actual) { throw 'Case drift' }
$spent = 0
foreach ($case in 'alarm-debounce','label-expansion') {
    $hosts = if ($case -eq 'alarm-debounce') { 'pi','opencode' } else { 'opencode','pi' }
    foreach ($arm in $hosts) {
        if ($spent -ge $Budget) { throw 'Stop at budget' }
        $dir = "$folder/$case-$arm"
        if (!(Test-Path -LiteralPath $dir)) {
            Write-Host "Starting $case $arm"
            $null = & "$PSScriptRoot/Trial.ps1" -Case "$cases/$case" -Output $dir -Arm $arm -Vm -Claude
        }
        $row = Get-Content "$dir/result.json" -Raw | ConvertFrom-Json
        if (!$row.usage_complete -or $null -eq $row.estimated_usd -or $row.arm -ne $arm) { throw "Stop for incomplete usage $case $arm" }
        $spent += $row.estimated_usd
        Write-Host "$case $arm passed=$($row.completed_pass) time=$($row.elapsed_seconds) cumulative estimate USD $spent"
    }
}
