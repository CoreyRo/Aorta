#requires -Version 7
$ErrorActionPreference = 'Stop'
$root = "$PSScriptRoot/evidence/opus"
'# Opus 5.6 on Blood 0.0.28'
''
'We ran these trials and published the results under the name Artery before the rename to Aorta. The measurements are unchanged.'
''
'| Host | Completed | Debounce (s) | Labels (s) | Total (s) | Tests passed | Tokens including cache | Cache reads | Cache writes |'
'|---|---:|---:|---:|---:|---:|---:|---:|---:|'
foreach ($item in ([ordered]@{blood='Aorta';stock='Claude Code';pi='Pi';opencode='OpenCode'}).GetEnumerator()) {
    $rows = @(foreach ($case in 'alarm-debounce','label-expansion') {
        $file = "$root/$case-$($item.Key)/result.json"
        if (!(Test-Path -LiteralPath $file)) { continue }
        $r = Get-Content $file -Raw | ConvertFrom-Json
        if ($r.model -ne 'claude-opus-5-6' -or $r.reasoning_effort -ne 'low' -or $r.arm -ne $item.Key -or $r.candidate_test_engine -ne 'vm' -or ($r.resolved_model -and $r.resolved_model -ne $r.model)) { throw "Inconsistent settings in $file" }
        $r
    })
    if ($rows.Count -ne 2) { "| $($item.Value) | Pending | — | — | — | — | — | — | — |"; continue }
    $passes = @($rows | Where-Object completed_pass).Count
    $passed = ($rows.judge.test | Measure-Object passed -Sum).Sum
    $sec = ($rows | Measure-Object elapsed_seconds -Sum).Sum
    $reads = $writes = $total = '—'
    if (!($rows | Where-Object { !$_.usage_complete })) {
        $total = ($rows.usage | Measure-Object input_tokens -Sum).Sum + ($rows.usage | Measure-Object output_tokens -Sum).Sum
        $reads = ($rows.usage | Measure-Object cached_input_tokens -Sum).Sum
        $writes = ($rows.usage | Measure-Object cache_creation_input_tokens -Sum).Sum
    }
    "| $($item.Value) | $passes/2 | $($rows[0].elapsed_seconds) | $($rows[1].elapsed_seconds) | $sec | $passed/11 | $total | $reads | $writes |"
}
''
'Each task ran once per host. Seconds include model and tool use through candidate exit. Independent grading is outside the clock. Token totals include input, cache reads, cache writes and output. Usage comes from each host, with different telemetry. A dash means missing or incomplete data.'
''
'Claude Code and Aorta used the signed-in Claude CLI. Pi and OpenCode used direct Anthropic API access. All requested claude-opus-5-6 at low effort. Claude CLI reported the canonical model and Pi reported its model on assistant events. OpenCode recorded the request only. The transports and available shell commands differ. See [evaluation notes](README.md) before interpreting differences.'
