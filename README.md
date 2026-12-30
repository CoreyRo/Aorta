<p align="center">
  <img src="assets/Artery.png" width="520" alt="Artery">
</p>

<h1 align="center">The AI coding harness for Blood</h1>

<p align="center">
  <strong>Written in Blood. Grounded in your compiler. Built to ship passing code.</strong>
</p>

<p align="center">
  <a href="https://blood-lang.org/"><img alt="Blood 0.0.28" src="https://img.shields.io/badge/Blood-0.0.28-ff6156?style=flat-square"></a>
  <a href="https://github.com/CoreyRo/Artery/releases/latest"><img alt="Download for Windows x64" src="https://img.shields.io/badge/Windows-x64-22252c?style=flat-square"></a>
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/License-MIT-22252c?style=flat-square"></a>
  <a href="benchmark/README.md"><img alt="Opus benchmark 11 of 11 tests" src="https://img.shields.io/badge/Opus_benchmark-11%2F11-238264?style=flat-square"></a>
</p>

<p align="center">
  <a href="#install-with-your-agent">Install</a> ·
  <a href="#update-artery">Update</a> ·
  <a href="#pick-your-model">Models</a> ·
  <a href="#your-first-session">Walkthrough</a> ·
  <a href="benchmark/README.md">Benchmarks</a> ·
  <a href="https://blood-lang.org/">Blood language</a>
</p>

Give Artery a task in plain English. It reads your [Blood](https://blood-lang.org/) package, looks up the APIs your compiler actually ships, proposes edits, and feeds failures back to the model until the code passes or the task stops. **You get to review each edit before it lands.**

Artery finished both Blood tasks faster than **Pi, Claude Code, and OpenCode** with Opus 5.6, taking **43.72 seconds** and **15,890 tokens** in total. All four passed 11/11 tests. In a separate GPT comparison on the same tasks, Artery took **53.47 seconds** versus **236.25 seconds for OpenAI Codex**. [See the results ↓](#same-model-four-harnesses)

## Install with your agent

Copy this into the coding agent you already use. It can set up Artery without seeing your API keys.

```text
Install Artery from https://github.com/CoreyRo/Artery on this Windows x64
machine. Follow docs/INSTALL.md. Check for Blood 0.0.28 and PowerShell 7.
Use the latest official ZIP, verify its SHA-256, and install for my user.
Run artery doctor and a local guide lookup. Show me how to start artery
chat in my project with my existing model provider. Don't send project
files, change my model defaults, or make paid calls during installation.
```

**Prefer to install it yourself?** [Download the Windows ZIP](https://github.com/CoreyRo/Artery/releases/latest/download/Artery-windows-x64.zip) · [GitHub CLI](docs/INSTALL.md#github-cli) · [PowerShell](docs/INSTALL.md#powershell) · [Build from source](docs/INSTALL.md#build-from-source) · [Install as a project skill](docs/INSTALL.md#project-skill)

Artery requires **Windows x64 and Blood 0.0.28**. Start with [the official Blood site](https://blood-lang.org/) and check `blood --version`. The portable executable needs no separate Node, Python, MCP server, or vector database.

## Update Artery

**Coming from v0.1.0?** [Copy the one-time upgrade commands](docs/INSTALL.md#upgrade-from-v010) or give your agent this prompt.

```text
Upgrade my existing Artery v0.1.0 install using the verified latest ZIP
from https://github.com/CoreyRo/Artery/releases/latest. Follow the
v0.1.0 steps in docs/INSTALL.md. Run Upgrade.ps1 against my installed
artery.exe, keep the rollback copy and verify artery version and doctor.
```

**Already on v0.2.0 or newer?** Run `artery update` from any directory. Artery checks Blood compatibility and the download’s SHA-256, installs the executable, runs a health check and restores the previous build if the check fails.

| Command | Purpose |
|---|---|
| `artery version` | Print the installed version |
| `artery update --check` | Look for a release without installing |
| `artery update` | Install the latest compatible update on your channel |
| `artery update --rollback` | Restore the previous verified executable |
| `artery doctor` | Inspect Artery, the active channel, Blood and its guides |

Stable is the default. Try `artery update --channel nightly` for preview builds or `artery update --channel stable` to switch back. Chat and supervised writes check GitHub once per UTC day and only show a notice. Set `$env:ARTERY_NO_UPDATE_CHECK = '1'` to turn off startup checks. [Channels, offline use and recovery](docs/INSTALL.md#updates-and-recovery)

## Pick your model

From the directory containing `package.blood` or `workspace.blood`, choose **one** of these PowerShell setups.

**OpenAI Codex** · default, uses a signed-in Codex CLI

```powershell
artery doctor
artery chat
```

**Claude Code** · uses a signed-in Claude CLI with Opus 5.6

```powershell
$env:BLOOD_PROVIDER = 'claude'
artery chat
```

**Ollama** · run a local coding model with the Ollama server running

```powershell
ollama pull qwen2.5-coder:7b
Remove-Item Env:BLOOD_API_KEY -ErrorAction SilentlyContinue
$env:BLOOD_PROVIDER = 'http'
$env:BLOOD_ENDPOINT = 'http://127.0.0.1:11434/v1/chat/completions'
$env:BLOOD_MODEL = 'qwen2.5-coder:7b'
artery chat
```

[OpenAI API](docs/MODELS.md#openai-api) · [LM Studio](docs/MODELS.md#lm-studio) · [llama.cpp](docs/MODELS.md#llamacpp) · [Other compatible servers](docs/MODELS.md#other-servers) · [Model setup and troubleshooting](docs/MODELS.md)

## Your first session

Try a change with a clear failure case. In `artery chat`, type each line separately.

```text
/map
/ask How do I propagate a typed failure?
Add a batch operation that rejects insufficient quota without changing the balance. Report the failing index. Add a regression test.
/finish
/exit
```

Artery shows the file, line, and proposed replacement. Type lowercase **y** to apply it. Declining stops the task. If a check fails, the agent sees the diagnostic and can try another edit. Review the diff before committing.

**Want one task instead of a chat?** Use `write` for approval on every edit.

```powershell
artery write 'Find the first failing test, fix its cause and add a regression case in a new test file.'
git diff
git status --short
```

For unattended work in a trusted disposable checkout, use `artery auto 'your task'`. It writes without prompting. Earlier changes remain on disk if a later step fails.

> [!IMPORTANT]
> Model tasks send the request, selected source, compiler context and diagnostics to your chosen provider. Tests run with your permissions. Use trusted projects and a clean branch. Check your CLI billing account before starting. [Safety and limits](docs/MODELS.md#safety-and-limits)

## Why a Blood-specific harness?

A Blood function can require a service, propagate a typed failure, borrow an input, or consume a value. A plausible-looking change can break a caller several files away. Artery asks the installed toolchain for the contract before asking the model to change it.

| When you need to… | Artery can… | Try locally |
|---|---|---|
| Understand a package | Read compiler declarations and callers | `artery context` |
| Find an existing implementation | Search project symbols, tests and library signatures | `artery prepare quota` |
| Check ownership or effects | Rank passages from the installed Blood guides | `artery ask "When do I need move?"` |
| Fix a regression | Run a focused check and surface a repair suggestion | `artery verify "quota"` |
| Decide whether to ship | Run check, lint and the full test suite | `artery finish` |

These commands use the local toolchain without calling a model. The agent also checks for stale files and ambiguous edits. A full revert cannot count as a successful change. [Explore the Blood implementation](native/agent.blood) · [Read the action protocol](native/protocol.blood)

## Same model, four harnesses

Two real programming exercises on synthetic Blood packages. One required overflow-safe sensor debounce across batches. The other required single-pass Unicode template expansion without reinterpreting inserted text. Each host requested **Claude Opus 5.6 at low effort**.

| Coding harness | Debounce | Templates | Total time | Total tokens | Tests |
|:--|--:|--:|--:|--:|--:|
| **Artery** | **20.476 s** | **23.246 s** | **43.722 s** | **15,890** | **11/11** |
| Pi | 26.757 s | 32.308 s | 59.065 s | 142,764 | 11/11 |
| Claude Code | 28.725 s | 39.543 s | 68.268 s | 183,741 | 11/11 |
| OpenCode | 104.131 s | 95.911 s | 200.042 s | 115,220 | 11/11 |

**26% less time than Pi, 36% less than Claude Code, 78% less than OpenCode** across these two tasks. One run per task. Tokens include cache reads and writes. Access routes and tool permissions differed. OpenCode recorded the requested model only. These figures measure the pre-branding build on one Windows machine.

### Artery vs OpenAI Codex

Both sides requested `gpt-6.2-sol` at low effort through the same Codex CLI. On the two tasks above, Artery used **77% less time and 92% fewer total tokens**.

| Blood development tasks | Harness | Time | Total tokens | Tests |
|:--|:--|--:|--:|--:|
| Debounce + templates | **Artery** | **53.470 s** | **49,151** | **11/11** |
| Debounce + templates | Codex | 236.250 s | 639,193 | 11/11 |
| Scanner + pagination + quota | **Artery** | **77.694 s** | **81,274** | **20/20** |
| Scanner + pagination + quota | Codex | 316.503 s | 1,006,254 | 20/20 |

These rounds used different pre-release builds. The earlier scanner task had been seen during preflight, and Codex hit a native compiler restriction. Both sides used the VM for the later two-task comparison. The Codex CLI did not report the resolved model revision.

**[Methodology, limitations and hard data →](benchmark/README.md)** · [CSV](benchmark/trials.csv) · [Per-trial JSON](benchmark/evidence) · [Submitted Blood code](benchmark/evidence/opus)

## Built in Blood

Explore [the source](native), [run the tests](docs/INSTALL.md#build-from-source), or [report a reproducible issue](https://github.com/CoreyRo/Artery/issues). Include your Blood version, the smallest failing example and a redacted diagnostic. Leave secrets and private source out of public issues.

Artery is free to use. If it’s saved you some time and you’d like to [buy me a coffee on Ko-fi](https://ko-fi.com/coreyro), I’d appreciate it. No pressure. A bug report or a note about what you’re building in Blood is always welcome, too.

Created by **[Corey Rodems](https://github.com/CoreyRo)** · [MIT](LICENSE) · Independent project for the [Blood programming language](https://blood-lang.org/).
