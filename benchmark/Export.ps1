#requires -Version 7
$ErrorActionPreference='Stop'
$rows = foreach ($series in 'opus','confirmation','paired') {
    $cases = if ($series -eq 'paired') { 'scanner-runs','manifest-pages','dispatch-quota' } else { 'alarm-debounce','label-expansion' }
    $hosts = if ($series -eq 'opus') { 'blood','pi','stock','opencode' } else { 'blood','stock' }
    foreach ($case in $cases) {
        foreach ($arm in $hosts) {
            $r = Get-Content "$PSScriptRoot/evidence/$series/$case-$arm/result.json" -Raw | ConvertFrom-Json
            if ($r.arm -ne $arm -or !$r.completed_pass -or !$r.judge.pass -or !$r.usage_complete -or
                $r.judge.test.executed -ne $r.judge.test.passed -or $r.exit_code -ne 0 -or $r.timed_out) { throw "Inconsistent $series/$case-$arm" }
            $name = switch ($arm) {
                'blood' { 'Artery' }
                'pi' { 'Pi' }
                'opencode' { 'OpenCode' }
                'stock' { if ($series -eq 'opus') { 'Claude Code' } else { 'Codex' } }
            }
            [pscustomobject]@{
                series=$series; task=$case; harness=$name; requested=$r.model; resolved=$r.resolved_model
                effort=$r.reasoning_effort; seconds=$r.elapsed_seconds; input_including_cache=$r.usage.input_tokens
                output=$r.usage.output_tokens; cache_reads=$r.usage.cached_input_tokens
                cache_writes=$r.usage.cache_creation_input_tokens; total=$r.usage.input_tokens+$r.usage.output_tokens
                public=$r.judge.test.publicExecuted; held_out=$r.judge.test.hiddenExecuted; passed=$r.judge.test.passed
            }
        }
    }
}
$rows | ConvertTo-Csv -NoTypeInformation
