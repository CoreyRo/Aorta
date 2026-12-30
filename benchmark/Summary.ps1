#requires -Version 7.0
[CmdletBinding()]
param([ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Run = 'paired')
$ErrorActionPreference = 'Stop'
$folder = Join-Path $PSScriptRoot "results/$Run"
if (!(Test-Path -LiteralPath $folder -PathType Container)) { throw "Unknown run: $Run" }

function Format-Count($Value) {
    if ($null -eq $Value) { return '—' }
    $Value.ToString('N0', [cultureinfo]::InvariantCulture)
}

function Format-Seconds($Value) {
    if ($null -eq $Value) { return '—' }
    $Value.ToString('F3', [cultureinfo]::InvariantCulture)
}

$cases = 'scanner-runs', 'manifest-pages', 'dispatch-quota'
if (Test-Path "$folder/tasks.txt") { $cases = @(Get-Content "$folder/tasks.txt") }
$arms = 'stock', 'blood'
$pairs = @()
$invalid = $false
$missing = 0
$claude = Test-Path -LiteralPath (Join-Path $folder 'claude.txt') -PathType Leaf
"# Blood comparison · $Run"
''
if ($claude) {
    'Stock runs Claude Code. Blood uses the Claude CLI for model access. Both request `claude-opus-5-6` with low effort.'
    ''
}
$modelHeader = if ($claude) { ' CLI-reported model |' }
$modelDivider = if ($claude) { '---|' }
"| Case | Arm | Outcome | Public / hidden run | Tests passed | Seconds | Tokens | Cached input | Tool calls | Turns |$modelHeader"
"|---|---|---|---:|---:|---:|---:|---:|---:|---:|$modelDivider"
foreach ($case in $cases) {
    $pair = @{}
    foreach ($arm in $arms) {
        $path = Join-Path $folder "$case-$arm/result.json"
        if (!(Test-Path -LiteralPath $path)) {
            $missing++
            $noModel = if ($claude) { ' — |' }
            "| $case | $arm | Missing result | — | — | — | — | — | — | — |$noModel"
            continue
        }
        $row = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
        if ($row.arm -ne $arm) { throw "Arm mismatch at $path" }
        $pair[$arm] = $row
        $test = $row.judge.test
        $outcome = if ($row.judge.status -eq 'error' -or ($row.exit_code -eq 2 -and !$row.usage_records)) {
            $invalid = $true
            'Infrastructure error'
        } elseif ($row.timed_out) { 'Timeout' }
        elseif ($row.exit_code -ne 0) { "Exit $($row.exit_code)" }
        elseif ($row.completed_pass) { 'Completed' }
        else { $row.judge.status }
        if ($row.judge.pass -and !$row.completed_pass) { $outcome += ' (artifact pass)' }
        $row | Add-Member -NotePropertyName tokens -NotePropertyValue $(
            if ($null -ne $row.usage.input_tokens -and $null -ne $row.usage.output_tokens) {
                $row.usage.input_tokens + $row.usage.output_tokens
            }
        )
        $tokens = Format-Count $row.tokens
        if (!$row.usage_complete -or $null -eq $row.tokens) { $tokens += ' (incomplete)' }
        $counts = "$(Format-Count $test.publicExecuted) / $(Format-Count $test.hiddenExecuted)"
        $passed = "$(Format-Count $test.passed) / $(Format-Count $test.executed)"
        $model = if ($claude) { " $($row.resolved_model ?? '—') |" }
        "| $case | $arm | $outcome | $counts | $passed | $(Format-Seconds $row.elapsed_seconds) | $tokens | $(Format-Count $row.usage.cached_input_tokens) | $(Format-Count $row.tool_calls) | $(Format-Count $row.turns_started) |$model"
    }
    $pairs += $pair
}

$joint = @($pairs | Where-Object { $_.stock.completed_pass -and $_.blood.completed_pass })
$eligible = @($joint | Where-Object {
    $_.stock.usage_complete -and $_.blood.usage_complete -and
    $null -ne $_.stock.tokens -and $null -ne $_.blood.tokens -and
    $null -ne $_.stock.elapsed_seconds -and $null -ne $_.blood.elapsed_seconds
})
''
"Efficiency totals use $($eligible.Count) of $($joint.Count) jointly completed pairs with complete usage and timing."
''
'| Arm | Completed | Artifact-only passes | Timeouts | Recorded seconds | Paired seconds | Paired tokens | Paired cached input |'
'|---|---:|---:|---:|---:|---:|---:|---:|'
$totals = @{}
foreach ($arm in $arms) {
    $rows = @($pairs | ForEach-Object { $_[$arm] } | Where-Object { $_ })
    $completed = @($rows | Where-Object completed_pass).Count
    $artifact = @($rows | Where-Object { $_.judge.pass -and !$_.completed_pass }).Count
    $timeouts = @($rows | Where-Object timed_out).Count
    $elapsed = ($rows | Measure-Object elapsed_seconds -Sum).Sum
    $paired = @($eligible | ForEach-Object { $_[$arm] })
    $seconds = ($paired | Measure-Object elapsed_seconds -Sum).Sum
    $tokens = ($paired | Measure-Object tokens -Sum).Sum
    $cache = if ($paired.Count -and !($paired | Where-Object { $null -eq $_.usage.cached_input_tokens })) {
        ($paired.usage | Measure-Object cached_input_tokens -Sum).Sum
    }
    $totals[$arm] = @{ completed = $completed; seconds = $seconds; tokens = $tokens }
    "| $arm | $completed/$($cases.Count) | $artifact | $timeouts | $(Format-Seconds $elapsed) | $(Format-Seconds $seconds) | $(Format-Count $tokens) | $(Format-Count $cache) |"
}

''
$blood = $totals.blood
$stock = $totals.stock
if ($invalid) { 'Inconclusive due to infrastructure errors. Review the affected trials.' }
elseif ($missing) { "Incomplete run with $missing missing results." }
elseif (!$eligible.Count) { 'No efficiency comparison is possible.' }
elseif ($blood.completed -ge $stock.completed -and $blood.seconds -lt $stock.seconds -and $blood.tokens -lt $stock.tokens) {
    'Blood meets the measured efficiency criterion for this run.'
} else { 'Blood falls short of the measured efficiency criterion for this run.' }
''
'A win requires at least as many on-time, clean exits with passing grades and strictly lower paired seconds and tokens. Tokens include cached input plus uncached input and output. A dash means unavailable.'
''
if ($claude) {
    'Input includes cache reads and writes. Cached input shows reads alone. Tool calls and turns use different definitions across arms and cannot be compared directly. Prompt caching and local settings can affect timing.'
} else {
    'Stock counts completed tool events and CLI turns. Blood reports model turns. The counts have different scopes. Prompt caching, local settings and unverified backend revisions limit comparison across these cases.'
}
