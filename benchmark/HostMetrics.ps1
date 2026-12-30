#requires -Version 7
param([string]$Folder,[ValidateSet('pi','opencode')][string]$Arm)
$ErrorActionPreference='Stop'
$items = $steps = $calls = 0
$valid = $true
$inputCount = $outputCount = $writes = $reads = 0L
$model = 'claude-opus-5-6'
$reported = $null
foreach ($line in [IO.File]::ReadLines("$Folder/stdout.log")) {
    if (!$line.StartsWith('{')) { continue }
    $e = $line | ConvertFrom-Json -AsHashtable -Depth 100
    if ($e.type -eq 'error') { $valid = $false }
    if ($Arm -eq 'pi') {
        if ($e.type -eq 'tool_execution_start') { $calls++ }
        if ($e.type -eq 'message_start' -and $e.message.role -eq 'assistant') { $steps++ }
        if ($e.type -ne 'message_end' -or $e.message.role -ne 'assistant') { continue }
        $msg = $e.message
        $reported = $msg.model
        if ($reported -ne $model -or $msg.provider -ne 'anthropic' -or $msg.stopReason -in 'error','aborted') { $valid=$false }
        $t = $msg.usage
        $read = $t.cacheRead
        $write = $t.cacheWrite
        $out = $t.output
    } else {
        if ($e.type -eq 'tool_use') { $calls++ }
        if ($e.type -eq 'step_start') { $steps++ }
        if ($e.type -ne 'step_finish') { continue }
        $t = $e.part.tokens
        $read = $t.cache.read
        $write = $t.cache.write
        $out = $t.output + $t.reasoning
        if ($null -ne $t.total -and $t.total -ne ($t.input + $out + $read + $write)) { $valid=$false }
    }
    if ($null -eq $t.input -or $null -eq $t.output -or $null -eq $read -or $null -eq $write) { $valid=$false }
    $inputCount += $t.input
    $outputCount += $out
    $reads += $read
    $writes += $write
    $items++
}
# Conservatively price all cache writes at the one-hour rate.
$estimate = ($inputCount*4 + $outputCount*20 + $reads*0.20 + $writes*8)/1000000
[ordered]@{
    model=$model;resolved_model=$reported;model_source=if ($reported) { 'Pi assistant event' } else { 'requested' }
    usage=if ($items) { [ordered]@{input_tokens=$inputCount+$reads+$writes;output_tokens=$outputCount;cached_input_tokens=$reads;cache_creation_input_tokens=$writes} }
    usage_records=$items; turns_started=$steps;usage_complete=($items -gt 0 -and $items -eq $steps -and $valid -and $outputCount -gt 0)
    estimated_usd=$estimate;tool_calls=$calls
}
