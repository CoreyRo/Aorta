#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Case,
    [Parameter(Mandatory)][ValidateSet('stock', 'blood','pi','opencode')][string]$Arm,
    [Parameter(Mandatory)][string]$Output,
    [ValidateRange(1, 86400)][int]$TimeoutSeconds = 360,
    [switch]$Vm,
    [switch]$Claude
)
$ErrorActionPreference = 'Stop'
$nativeHost = $Arm -in 'pi','opencode'
if ($nativeHost) { $Claude = $true; $Vm = $true }

$previous = Join-Path (Split-Path -Parent $Output) 'scanner-runs-stock/stderr.log'
if ((Test-Path -LiteralPath $previous) -and (Select-String -LiteralPath $previous -SimpleMatch 'blocked by policy' -Quiet)) {
    throw 'Stock model was unable to use its tools. Abort this run and resolve the sandbox configuration.'
}
function Find-Codex {
    if ($env:BLOOD_CODEX_BIN) {
        return (Get-Item -LiteralPath $env:BLOOD_CODEX_BIN -ErrorAction Stop).FullName
    }
    $fromPath = Get-Command codex.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($fromPath) { return $fromPath.Source }
    $desktop = Join-Path $env:LOCALAPPDATA 'Programs/OpenAI/Codex/bin/codex.exe'
    if ([IO.File]::Exists($desktop)) { return $desktop }
    throw 'Cannot locate codex.exe. Set BLOOD_CODEX_BIN to its installed path.'
}

function Copy-Project([string]$Source, [string]$Destination) {
    $directory = Get-Item -LiteralPath $Source -Force
    if (!$directory.PSIsContainer -or $directory.Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) {
        throw "Expected a plain directory at $Source"
    }
    [void][IO.Directory]::CreateDirectory($Destination)
    foreach ($entry in $directory.EnumerateFileSystemInfos()) {
        if ($entry.Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) { throw "Unexpected link at $($entry.FullName)" }
        if ($entry.Name -in '.blood-cache', '.git') { continue }
        $target = Join-Path $Destination $entry.Name
        if ($entry.Attributes.HasFlag([IO.FileAttributes]::Directory)) { Copy-Project $entry.FullName $target }
        else { [IO.File]::Copy($entry.FullName, $target) }
    }
}

function Read-Metrics([string]$Log) {
    $usage = [ordered]@{ input_tokens = 0L; cached_input_tokens = 0L; output_tokens = 0L }
    $records = 0
    $toolCalls = 0
    $turns = 0
    if ($Arm -eq 'blood') {
        foreach ($line in [IO.File]::ReadLines($stdout)) {
            if ($line -match 'Turn\s+\d+/\d+\s+·\s+codex\b') { $turns++ }
        }
    }
    foreach ($line in [IO.File]::ReadLines($Log)) {
        if ($Arm -eq 'stock') {
            if (!$line.StartsWith('{')) { continue }
            try { $event = ConvertFrom-Json -AsHashtable -InputObject $line } catch { continue }
            if ($event.type -eq 'turn.started') { $turns++ }
            if ($event.type -eq 'item.completed' -and $event.item.type -in 'command_execution','file_change','mcp_tool_call','web_search','collab_tool_call','dynamic_tool_call') { $toolCalls++ }
            if ($event.type -ne 'turn.completed') { continue }
            $record = $event.usage
        } else {
            if ($line -notmatch '^BLOOD_USAGE\s+(\{.*\})\s*$') { continue }
            try { $record = ConvertFrom-Json -AsHashtable -InputObject $Matches[1] } catch { continue }
        }
        if ($null -eq $record.input_tokens -or $null -eq $record.output_tokens) { continue }
        $records++
        foreach ($key in @($usage.Keys)) { $usage[$key] += [long]$record[$key] }
    }
    [ordered]@{
        usage = if ($records) { $usage } else { $null }
        usage_records = $records
        turns_started = $turns
        usage_complete = $records -gt 0 -and $records -eq $turns -and !$timedOut -and $exitCode -eq 0
        tool_calls = if ($Arm -eq 'stock') { $toolCalls } else { $null }
    }
}

$caseDir = (Resolve-Path -LiteralPath $Case).ProviderPath
$outDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Output)
$casePrefix = $caseDir.TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ('blood-trial-' + [guid]::NewGuid().ToString('N'))
foreach ($path in $outDir,$tempRoot) {
    if ($path -eq $caseDir -or $path.StartsWith($casePrefix, [StringComparison]::OrdinalIgnoreCase)) { throw 'Trials and output must be outside the case directory.' }
}
$codex = if ($Claude) { (Get-Command claude.exe -CommandType Application | Select-Object -First 1).Source } else { Find-Codex }
$compiler = if ($env:BLOOD_BIN) { (Get-Item -LiteralPath $env:BLOOD_BIN).FullName } else {
    (Get-Command blood -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
}
$exe = if ($Arm -eq 'stock') { $codex } else { (Resolve-Path "$PSScriptRoot/../bin/artery.exe").ProviderPath }
if ($nativeHost) { $exe = (Get-Command node.exe -CommandType Application | Select-Object -First 1).Source }
$judgeScript = (Resolve-Path "$PSScriptRoot/Judge.ps1").ProviderPath
$prompt = [IO.File]::ReadAllText((Join-Path $caseDir 'task.md')).TrimEnd() + @"


Work only inside the current Blood project. Keep every existing test file and manifest byte-for-byte unchanged. Put new tests only in new *_tests.blood files.
Use only local tools. Do not use the network, delegate work, or use Git.
Run Blood check, lint and the full tests before finishing. Use noninteractive commands only.
Use the Blood compiler at "$compiler" for these commands.
"@
if ($Claude) { $prompt = $prompt.Replace('Use the Blood compiler at "' + $compiler + '" for these commands.', 'Run blood by name on PATH. Use only blood commands in the shell and built-in file tools for reading and editing.') }
if ($Vm) { $prompt += "`nUse blood test --engine vm for all your tests. BLOOD_TEST_VM=1 is set. Do not attempt native tests." }
$project = Join-Path $tempRoot 'project'
$submission = Join-Path $outDir 'submission'
$stdout = Join-Path $outDir 'stdout.log'
$stderr = Join-Path $outDir 'stderr.log'
[void](New-Item -ItemType Directory -Path $outDir)
[void](New-Item -ItemType Directory -Path $tempRoot)
try {
    Copy-Project (Join-Path $caseDir 'project') $project
    $start = [Diagnostics.ProcessStartInfo]::new($exe)
    $start.WorkingDirectory = $project
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    # The standalone CLI is not the registered desktop core process.
    [void]$start.Environment.Remove("CODEX_WINDOWS_REGISTERED_CORE")
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardInputEncoding = [Text.UTF8Encoding]::new($false)
    $start.Environment['BLOOD_DB'] = [IO.Directory]::CreateDirectory((Join-Path $tempRoot 'db')).FullName
    if ($Claude) { $start.Environment['BLOOD_CLAUDE_BIN'] = $codex }
    else { $start.Environment['BLOOD_CODEX_BIN'] = $codex }
    $start.Environment['BLOOD_BIN'] = $compiler
    $start.Environment['BLOOD_NO_VERDICT_CACHE'] = '1'
    if ($Vm) { $start.Environment['BLOOD_TEST_VM'] = '1' }
    [void]$start.Environment.Remove('ANTHROPIC_API_KEY')
    if ($nativeHost) {
        $start.Environment['ANTHROPIC_API_KEY'] = $env:ANTHROPIC_API_KEY ?? [Environment]::GetEnvironmentVariable('ANTHROPIC_API_KEY','User')
        if (!$start.Environment['ANTHROPIC_API_KEY']) { throw 'Missing Anthropic key' }
        $arguments = @("$PSScriptRoot/hosts/$Arm.mjs")
    } elseif ($Claude -and $Arm -eq 'stock') {
        $arguments = @('-p','--model','claude-opus-5-6','--effort','low','--output-format','stream-json','--verbose','--no-session-persistence','--tools','Read,Write,Edit,Glob,Grep,Bash','--allowedTools','Read,Write,Edit,Glob,Grep,Bash(blood *)','--strict-mcp-config','--setting-sources','')
    } elseif ($Arm -eq 'stock') {
        $arguments = @('exec','--ignore-user-config','--ephemeral','--skip-git-repo-check','-s','workspace-write','-c',"windows.sandbox='unelevated'",'--add-dir',$start.Environment['BLOOD_DB'],'-c',"approval_policy='never'",'-m','gpt-6.2-sol','-c',"model_reasoning_effort='low'",'--json','-')
    } else {
        $start.Environment['BLOOD_PROVIDER'] = if ($Claude) { 'claude' } else { 'codex' }
        $arguments = @('auto', $prompt)
    }
    foreach ($argument in $arguments) { $start.ArgumentList.Add($argument) }

    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $start
    $outStream = [IO.File]::Create($stdout)
    $errStream = [IO.File]::Create($stderr)
    $clock = [Diagnostics.Stopwatch]::StartNew()
    try {
        [void]$process.Start()
        $outCopy = $process.StandardOutput.BaseStream.CopyToAsync($outStream)
        $errCopy = $process.StandardError.BaseStream.CopyToAsync($errStream)
        if ($Arm -ne 'blood') { $process.StandardInput.Write($prompt) }
        $process.StandardInput.Close()
        $timedOut = !$process.WaitForExit($TimeoutSeconds * 1000)
        if ($timedOut) { $process.Kill($true); $process.WaitForExit() }
        $clock.Stop()
        [Threading.Tasks.Task]::WaitAll(@($outCopy, $errCopy))
        $exitCode = $process.ExitCode
    } finally {
        if ($process.Id -and !$process.HasExited) { $process.Kill($true); $process.WaitForExit() }
        $process.Dispose()
        $outStream.Dispose()
        $errStream.Dispose()
    }

    Copy-Project $project $submission
    $result = if ($nativeHost) {
        & "$PSScriptRoot/HostMetrics.ps1" -Folder $outDir -Arm $Arm
    } elseif ($Claude) {
        & "$PSScriptRoot/ClaudeMetrics.ps1" -Folder $outDir -Arm $Arm
    } else { Read-Metrics $(if ($Arm -eq 'stock') { $stdout } else { $stderr }) }
    $result.arm = $Arm
    $result.candidate_test_engine = if ($Vm) { 'vm' } else { 'default' }
    if (!$Claude) {
        $result.model = 'gpt-6.2-sol'
        $result.model_source = 'requested'
        $result.resolved_model = $null
    } elseif ($timedOut -or $exitCode -ne 0) { $result.usage_complete = $false }
    $result.reasoning_effort = 'low'
    $result.exit_code = $exitCode
    $result.timed_out = $timedOut
    $result.elapsed_seconds = [math]::Round($clock.Elapsed.TotalSeconds, 3)
    $judgeResult = & $judgeScript -Case $caseDir -Submission $submission -Compiler $compiler
    $result.judge = if ($judgeResult -is [string] -or $judgeResult -is [array]) {
        ($judgeResult -join [Environment]::NewLine) | ConvertFrom-Json
    } else { $judgeResult }
    $result.completed_pass = !$timedOut -and $exitCode -eq 0 -and $result.judge.pass -eq $true
    $result.judge | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath (Join-Path $outDir 'judge.json')
    $json = $result | ConvertTo-Json -Depth 32
    $json | Set-Content -LiteralPath (Join-Path $outDir 'result.json')
    $json
} finally {
    if ((Resolve-Path -LiteralPath $tempRoot).ProviderPath -ne $tempRoot) { throw "Unexpected cleanup path $tempRoot" }
    Remove-Item -LiteralPath $tempRoot -Force -Recurse
}
