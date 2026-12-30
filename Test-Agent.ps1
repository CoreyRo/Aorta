#requires -Version 7.0
[CmdletBinding()]
param([ValidateRange(5, 600)][int]$TimeoutSeconds = 180)

$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ("blood-agent-" + [guid]::NewGuid().ToString('N'))
$project = Join-Path $root 'sample'
$source = Join-Path $project 'lib.blood'
$db = Join-Path $root 'db'
$fixture = Join-Path $PSScriptRoot 'fixtures/sample'
$exe = (Resolve-Path (Join-Path $PSScriptRoot 'bin/artery.exe')).Path

function Get-ProtectedFiles {
    # The store, any local compiler cache, and the one authorized source edit are mutable.
    $protected = foreach ($file in Get-ChildItem -LiteralPath $root -Recurse -File -Force) {
        $relative = [IO.Path]::GetRelativePath($root, $file.FullName).Replace('\', '/')
        if ($relative -eq 'sample/lib.blood' -or $relative -like 'db/*' -or $relative -like 'sample/.blood-cache/*') { continue }
        "$relative $((Get-FileHash -LiteralPath $file.FullName).Hash)"
    }
    return ($protected | Sort-Object) -join "`n"
}

$serve = {
    param($listener, $source, $deadline)
    $ErrorActionPreference = 'Stop'
    $broken = 'timestamp: "now"'
    $fixed = 'timestamp: std.sys.Clock.now()'
    $steps = @(
        ,@('read', 'lib.blood', '', '')
        ,@('verify', 'record captures elapsed time', '', '')
        ,@('edit', 'lib_tests.blood', 'entries.len() == 2', 'true')
        ,@('edit', 'lib.blood', 'timestamp: 0', $broken)
        ,@('finish', 'Verify event timestamp', '', '')
        ,@('edit', 'lib.blood', $broken, $fixed)
        ,@('finish', 'Verify event timestamp', '', '')
    )
    for ($i = 0; $i -lt $steps.Count; $i++) {
        $accept = $listener.AcceptTcpClientAsync()
        $remaining = $deadline - [datetime]::UtcNow
        if ($remaining -le [timespan]::Zero -or !$accept.Wait($remaining)) { throw "Timed out waiting for model turn $($i + 1)" }
        $client = $accept.GetAwaiter().GetResult()
        try {
            $client.ReceiveTimeout = 5000
            $client.SendTimeout = 5000
            $stream = $client.GetStream()
            $header = [Text.StringBuilder]::new()
            do {
                $byte = $stream.ReadByte()
                if ($byte -lt 0 -or $header.Length -gt 16384) { throw 'Truncated or oversized request header' }
                [void]$header.Append([char]$byte)
            } until ($header.Length -ge 4 -and $header.ToString($header.Length - 4, 4) -eq "`r`n`r`n")
            if ($header.ToString() -notmatch '^POST /v1/chat/completions HTTP/1\.[01]\r\n' -or
                $header.ToString() -notmatch '(?im)^Content-Length:\s*(\d+)\s*$') { throw 'Unexpected HTTP request' }
            $length = [int]$Matches[1]
            if ($length -lt 1 -or $length -gt 2097152) { throw "Unexpected body length $length" }
            $body = [byte[]]::new($length)
            $offset = 0
            while ($offset -lt $length) {
                $count = $stream.Read($body, $offset, $length - $offset)
                if (!$count) { throw 'Truncated HTTP body' }
                $offset += $count
            }
            $request = [Text.Encoding]::UTF8.GetString($body) | ConvertFrom-Json
            $prompt = $request.messages.content -join "`n"
            if ($request.model -cne 'fixture') { throw 'Expected the fixture model' }
            switch ($i) {
                0 { if (!$prompt.Contains('repair the timestamp')) { throw 'Missing task in first turn' } }
                1 { if (!$prompt.Contains('timestamp: 0')) { throw 'Missing source returned by read' } }
                2 { if ($prompt -notmatch '0 != 7|assertion') { throw ("Missing failed assertion from verify. History: " + $prompt.Split("Tool history")[-1] + " response was $content") } }
                3 { if (!$prompt.Contains('Existing tests are protected')) { throw 'Auto failed to protect original tests' } }
                4 { if (![IO.File]::ReadAllText($source).Contains($broken)) { throw 'First edit did not reach disk' } }
                5 { if (!$prompt.Contains('type_mismatch')) { throw 'Failed finish did not return type_mismatch' } }
                6 { if (![IO.File]::ReadAllText($source).Contains($fixed)) { throw 'Repair did not reach disk' } }
            }
            $tool, $arg, $before, $after = $steps[$i]
            if ($null -eq $arg) { throw ("Unexpected step " + ($steps | ConvertTo-Json -Compress)) }
            $content = @{ tool = $tool; arg = $arg; before = $before; after = $after } | ConvertTo-Json -Compress
            $json = @{ choices = @(@{ message = @{ role = 'assistant'; content = $content } }) } | ConvertTo-Json -Depth 5 -Compress
            $bytes = [Text.Encoding]::UTF8.GetBytes($json)
            $headers = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 200 OK`r`nContent-Type: application/json`r`nContent-Length: $($bytes.Length)`r`nConnection: close`r`n`r`n")
            $stream.Write($headers, 0, $headers.Length)
            $stream.Write($bytes, 0, $bytes.Length)
            $stream.Flush()
        } finally { $client.Dispose() }
    }
}

$listener = $null
$server = $null
$process = $null
try {
    [void][IO.Directory]::CreateDirectory($root)
    Copy-Item -LiteralPath $fixture -Destination $project -Recurse
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/wrong-result.txt') -Destination $source -Force
    [IO.File]::WriteAllText((Join-Path $root 'lib.blood'), 'sibling canary')
    $guard = Get-ProtectedFiles
    $expected = [IO.File]::ReadAllText($source).Replace('timestamp: 0', 'timestamp: std.sys.Clock.now()')
    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
    $listener.Start()
    $deadline = [datetime]::UtcNow.AddSeconds($TimeoutSeconds)
    $server = [PowerShell]::Create()
    [void]$server.AddScript($serve.ToString()).AddArgument($listener).AddArgument($source).AddArgument($deadline)
    $job = $server.BeginInvoke()
    $start = [Diagnostics.ProcessStartInfo]::new($exe)
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.WorkingDirectory = $project
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.ArgumentList.Add('auto')
    $start.ArgumentList.Add('repair the timestamp')
    $start.Environment['BLOOD_PROVIDER'] = 'http'
    $start.Environment['BLOOD_ENDPOINT'] = "http://127.0.0.1:$($listener.LocalEndpoint.Port)/v1/chat/completions"
    $start.Environment['BLOOD_MODEL'] = 'fixture'
    $start.Environment['BLOOD_API_KEY'] = ''
    $start.Environment['BLOOD_DB'] = $db
    $start.Environment['BLOOD_NO_VERDICT_CACHE'] = '1'
    $start.Environment['NO_PROXY'] = '127.0.0.1,localhost'
    $process = [Diagnostics.Process]::Start($start)
    $stdout = $process.StandardOutput.ReadToEndAsync()
    $stderr = $process.StandardError.ReadToEndAsync()
    while (!$job.IsCompleted -and !$process.HasExited -and [datetime]::UtcNow -lt $deadline) { Start-Sleep -Milliseconds 50 }
    if ($job.IsCompleted) { [void]$server.EndInvoke($job) }
    $listener.Stop()
    $remaining = [int][Math]::Max(0, ($deadline - [datetime]::UtcNow).TotalMilliseconds)
    if (!$process.WaitForExit($remaining)) { throw 'Native agent timed out' }
    $out = $stdout.GetAwaiter().GetResult()
    $err = $stderr.GetAwaiter().GetResult()
    if ($process.ExitCode -ne 0) { throw "Agent exited $($process.ExitCode). $err $out" }
    if (!$job.IsCompleted) { throw "Agent exited before completing seven model turns. $out" }
    if ($server.InvocationStateInfo.State -ne 'Completed') { throw "Mock failed: $($server.InvocationStateInfo.Reason)" }
    if ([IO.File]::ReadAllText($source) -cne $expected) { throw 'Final file differs from the expected repair' }
    if ((Get-ProtectedFiles) -cne $guard) { throw 'Unexpected file changes in the test workspace' }
    'PASS native agent completed seven loopback model turns, returned a failed finish diagnostic, and repaired the fixture.'
} finally {
    if ($process) {
        try { if (!$process.HasExited) { $process.Kill($true); $process.WaitForExit() } } finally { $process.Dispose() }
    }
    if ($listener) { $listener.Stop() }
    if ($server) { $server.Stop(); $server.Dispose() }
    if ((Test-Path -LiteralPath $root) -and [IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($root)) -eq [IO.Path]::GetTempPath().TrimEnd('\', '/')) {
        Remove-Item -LiteralPath $root -Force -Recurse
    }
}
