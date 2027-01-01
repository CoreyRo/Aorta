# Connect a model and write Blood

[Home](../README.md) · [Installation](INSTALL.md) · [Benchmarks](../benchmark/README.md)

Start in a trusted directory containing `package.blood` or `workspace.blood`. Pick one setup below. PowerShell environment changes apply to the current terminal. The model proposes actions. Aorta owns the file editor, Blood compiler calls and completion checks.

| I have… | Use |
|---|---|
| An existing ChatGPT or Codex login | [Codex CLI](#openai-codex) |
| Claude Code | [Claude CLI](#claude-code) |
| A metered OpenAI API account | [Chat Completions](#openai-api) |
| A local open-weight coding model | [Ollama](#ollama), [LM Studio](#lm-studio) or [llama.cpp](#llamacpp) |
| Another inference endpoint | [Other servers](#other-servers) |
| No model yet | `aorta doctor`, `aorta ask`, `aorta context` and `aorta finish` work locally |

## Linux shell

From your Blood project, use a signed-in Codex CLI with `aorta chat`, or use Claude Code with `BLOOD_PROVIDER=claude aorta chat`. Aorta checks `~/.local/bin`, `/usr/local/bin`, then `/usr/bin` for the selected CLI. To use another installation, set `BLOOD_CODEX_BIN` or `BLOOD_CLAUDE_BIN` to its absolute executable path. These child processes use your home directory and a fixed PATH of `/usr/local/bin:/usr/bin:/bin`. A launcher that needs Node must find it there.

For a running local Chat Completions server, use its loaded model name and full endpoint. For example, with this model already loaded in Ollama:

```sh
unset BLOOD_API_KEY
BLOOD_PROVIDER=http \
    BLOOD_ENDPOINT=http://127.0.0.1:11434/v1/chat/completions \
    BLOOD_MODEL=qwen2.5-coder:7b aorta chat
```

The Linux fixture suite exercises both CLI adapters with synthetic executables and tests the HTTP adapter against a loopback server.

## OpenAI Codex

Install and [sign in to Codex](https://developers.openai.com/codex/auth/). The default transport requests `gpt-6.2-sol` at low effort through a read-only, ephemeral CLI session. Your account must have access to that model. The tested CLI was 0.177.3.

```powershell
codex login status
$env:BLOOD_PROVIDER = 'codex'
$env:BLOOD_CODEX_BIN = (Get-Command codex.exe -CommandType Application | Select-Object -First 1).Source
aorta chat
```

The default Windows path is under `%USERPROFILE%\AppData\Local\Programs\OpenAI\Codex\bin`. If a package manager installed a shell wrapper, set `BLOOD_CODEX_BIN` to the actual native executable.

## Claude Code

Install and [authenticate Claude Code](https://code.claude.com/docs/en/authentication). This transport requests `claude-opus-5-6` at low effort. It uses the CLI in print mode with built-in tools disabled and checks for the expected canonical model in the returned usage. Claude Code 2.1.346 was tested.

```powershell
claude auth status
$env:BLOOD_PROVIDER = 'claude'
$env:BLOOD_CLAUDE_BIN = (Get-Command claude.exe -CommandType Application | Select-Object -First 1).Source
aorta chat
```

Check your billing route before starting. If you intend to use the signed-in account and have an API key configured, clear it **in this terminal only** with `Remove-Item Env:ANTHROPIC_API_KEY -ErrorAction SilentlyContinue` and recheck your CLI login. Aorta does not require you to copy Claude credentials. The HTTP provider below expects a different protocol from Anthropic Messages.

## OpenAI API

Use a model enabled on your account that supports [Chat Completions](https://platform.openai.com/docs/api-reference/chat/create) and JSON object mode. This uses API billing. Enter the model ID and key locally when prompted.

```powershell
$env:BLOOD_PROVIDER = 'http'
$env:BLOOD_ENDPOINT = 'https://api.openai.com/v1/chat/completions'
$env:BLOOD_MODEL = Read-Host 'Chat Completions model ID'
$env:BLOOD_API_KEY = Read-Host 'OpenAI API key' -MaskInput
try { aorta chat } finally { Remove-Item Env:BLOOD_API_KEY -ErrorAction SilentlyContinue }
```

A masked prompt hides typing. The key is still available to child processes while the command runs. Never put a real key in a prompt, source file or issue.

## Ollama

Install [Ollama](https://ollama.com/), start the application, and pull a model. [Qwen2.5-Coder 7B](https://ollama.com/library/qwen2.5-coder:7b) is a small example. Choose a larger instruction-following model if it struggles with exact JSON actions. The default HTTP endpoint matches [Ollama's OpenAI compatibility API](https://docs.ollama.com/api/openai-compatibility).

```powershell
ollama pull qwen2.5-coder:7b
ollama list
Remove-Item Env:BLOOD_API_KEY -ErrorAction SilentlyContinue
$env:BLOOD_PROVIDER = 'http'
$env:BLOOD_ENDPOINT = 'http://127.0.0.1:11434/v1/chat/completions'
$env:BLOOD_MODEL = 'qwen2.5-coder:7b'
aorta chat
```

If the service is stopped, run `ollama serve` in a second terminal. A model download can be several gigabytes. Allow enough context for the package outline, excerpts, tool history and reply.

## LM Studio

Download a coding model in [LM Studio](https://lmstudio.ai/docs/developer/openai-compat). In the Developer tab, load the model and start the local server on port 1234. Alternatively use the CLI to choose a downloaded model and give it an identifier.

```powershell
lms load --identifier aorta-local
lms server start --bind 127.0.0.1 --port 1234
```

List the served identifiers. Select the loaded chat model, using `aorta-local` if you followed the CLI example.

```powershell
(Invoke-RestMethod http://127.0.0.1:1234/v1/models).data.id
Remove-Item Env:BLOOD_API_KEY -ErrorAction SilentlyContinue
$env:BLOOD_PROVIDER = 'http'
$env:BLOOD_ENDPOINT = 'http://127.0.0.1:1234/v1/chat/completions'
$env:BLOOD_MODEL = Read-Host 'Loaded model identifier'
aorta chat
```

## llama.cpp

Start [llama-server](https://github.com/ggml-org/llama.cpp/blob/master/tools/server/README.md) in another terminal with a local instruction-tuned GGUF. Substitute the actual model path and choose a context length your machine and model support.

```powershell
llama-server -m 'C:\models\coder.gguf' --alias aorta-local --host 127.0.0.1 --port 8080 -c 16384
```

In your Blood project terminal run

```powershell
Remove-Item Env:BLOOD_API_KEY -ErrorAction SilentlyContinue
$env:BLOOD_PROVIDER = 'http'
$env:BLOOD_ENDPOINT = 'http://127.0.0.1:8080/v1/chat/completions'
$env:BLOOD_MODEL = 'aorta-local'
aorta chat
```

## Other servers

Set `BLOOD_PROVIDER=http`, `BLOOD_MODEL` and the **full** `BLOOD_ENDPOINT`, including `/v1/chat/completions`. Supply `BLOOD_API_KEY` only if the server needs bearer authentication. Clear an old key before switching servers. Remote endpoints require HTTPS. HTTP is limited to loopback. The system curl sends a non-streaming request with `response_format: {"type":"json_object"}`. The response must contain text in `choices[0].message.content`. Some compatibility servers only support JSON schema mode or reject this field. Those configurations are incompatible with this release.

The Windows CLI providers were exercised on live tasks. HTTP was tested against a loopback fixture. The individual server recipes are configuration examples, with no performance claims for those models.

## Working day to day

- Start with `aorta chat`. Use `/map` to inspect declarations and `/ask How do I borrow a slice?` to query local guides. Give the agent a concrete behavior and edge case. Type `y` to approve a replacement. Use `/check`, `/finish` and `/exit`.
- Use `aorta write 'Fix the overflow without changing the public signature. Add a boundary test.'` for a single supervised task.
- Use `aorta auto 'Implement the pending behavior and add regression tests.'` in a disposable checkout for unattended changes. Review modified and untracked files. Auto protects existing `*_tests.blood` files through the editor. Inline tests in ordinary source files can still change.
- Run `aorta verify "test substring"` for focused feedback and `aorta finish` for check, lint and the full test suite. For executable targets, also run `blood build`. Review behavior the tests do not cover.

## Safety and limits

Only natural-language tasks in chat, write and auto call a model. They send selected source, task history, documentation, diagnostics and tool results. Review what the chosen provider may receive. Use one writer and trusted, backed-up code. Tests run locally with your account's permissions. The editor rejects traversal, linked paths, manifests, ambiguous replacements and stale snapshots. It accepts project-relative ASCII paths, existing parent directories and UTF-8 source up to 1 MiB. There is no automatic commit or rollback.

| Symptom | First check |
|---|---|
| Doctor fails | Check `blood --version` and set `BLOOD_BIN` to an absolute Blood 0.0.30 executable. Keep its installed guides. |
| Store error | Set `BLOOD_DB` to a writable path **outside** the checkout, one per checkout. |
| CLI fails | Confirm the signed-in account, executable path, exact model access and CLI version. `BLOOD_MODEL` affects HTTP only. |
| HTTP 400 or malformed replies | Verify the server accepts JSON object mode and can fit the task in context. |
| Agent stops early | Inspect the last diagnostic and diff. Three identical replies stop the loop. `BLOOD_MAX_TURNS` defaults to 12 and accepts 1–60. |
| Slow tests | `BLOOD_WRITING_TIMEOUT` sets the per-process gate timeout in seconds, default 180. The HTTP model request has its own 120-second limit. |
