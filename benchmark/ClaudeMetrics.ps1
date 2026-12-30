#requires -Version 7.0
param([string]$Folder, [ValidateSet('stock','blood')][string]$Arm)
$ErrorActionPreference = 'Stop'
$id = 'claude-opus-5-6'
$usage = [ordered]@{input_tokens=0L;output_tokens=0L;cached_input_tokens=0L;cache_creation_input_tokens=0L}
$attempts = $calls = $denials = 0
$valid = $true
$records = @(
    if ($Arm -eq 'stock') {
        foreach ($line in [IO.File]::ReadLines("$Folder/stdout.log")) {
            if (!$line.StartsWith('{')) { continue }
            $event = $line | ConvertFrom-Json -AsHashtable
            if ($event.type -eq 'assistant') {
                foreach ($part in $event.message.content) { if ($part.type -eq 'tool_use') { $calls++ } }
            }
            if ($event.type -ne 'result') { continue }
            $attempts = $event.num_turns
            $denials = @($event.permission_denials).Count
            if ($event.is_error) { $valid = $false }
            $event.modelUsage
        }
    } else {
        $attempts = @(Select-String -LiteralPath "$Folder/stdout.log" -Pattern '^Turn \d+/\d+\s+·\s+claude').Count
        foreach ($line in [IO.File]::ReadLines("$Folder/stderr.log")) {
            if ($line -match '^BLOOD_CLAUDE (.*)$') { $Matches[1] | ConvertFrom-Json -AsHashtable }
        }
    }
)
$names = @()
foreach ($record in $records) {
    foreach ($key in $record.Keys) {
        $m = $record[$key]
        $names += $m.canonicalModel
        if ($key -ne $id -or $m.canonicalModel -ne $id) { $valid = $false }
        foreach ($field in 'inputTokens','cacheReadInputTokens','cacheCreationInputTokens','outputTokens') {
            if ($null -eq $m[$field] -or $m[$field] -lt 0) { $valid = $false }
        }
        $usage.input_tokens += $m.inputTokens + $m.cacheReadInputTokens + $m.cacheCreationInputTokens
        $usage.cached_input_tokens += $m.cacheReadInputTokens
        $usage.cache_creation_input_tokens += $m.cacheCreationInputTokens
        $usage.output_tokens += $m.outputTokens
    }
}
$expected = if ($Arm -eq 'stock') { 1 } else { $attempts }
[ordered]@{
    model=$id; resolved_model=(($names | Sort-Object -Unique) -join ','); model_source='CLI modelUsage.canonicalModel'
    usage=if ($records.Count) { $usage } else { $null }
    usage_complete=($valid -and $records.Count -eq $expected -and $attempts -gt 0 -and $names.Count -eq $expected)
    usage_records=$records.Count; turns_started=$attempts; permission_denials=$denials
    tool_calls=if ($Arm -eq 'stock') { $calls } else { $null }
}
