<p align="center">
  <img src="assets/Aorta.png" width="520" alt="Aorta">
</p>

<h1 align="center">Aorta — A lightweight harness for Blood</h1>

<p align="center">
  <strong>Written in Blood. Grounded in your compiler. Built to ship passing code.</strong>
</p>

<p align="center">
  <a href="https://blood-lang.org/"><img alt="Blood 0.0.30" src="https://img.shields.io/badge/Blood-0.0.30-ff6156?style=flat-square"></a>
  <a href="https://github.com/anomalyco/blood"><img src="https://img.shields.io/badge/Canonical-anomalyco%2Fblood-dc1f3a" alt="Canonical Blood repository"></a>
  <a href="https://github.com/CoreyRo/Aorta/releases/latest"><img alt="Download for Windows x64" src="https://img.shields.io/badge/Windows-x64-22252c?style=flat-square"></a>
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/License-MIT-22252c?style=flat-square"></a>
  <a href="docs/blood-scan.md"><img alt="Blood Scanner 0.20.2 · 97/100 (A) · local source scan" src="https://img.shields.io/badge/Blood%20Scanner%200.20.2-97%2F100%20(A)-238636?style=flat-square"></a>
  <a href="https://github.com/CoreyRo/Aorta/actions/workflows/blood-scan.yml"><img alt="Blood scan" src="https://github.com/CoreyRo/Aorta/actions/workflows/blood-scan.yml/badge.svg?branch=main"></a>
  <a href="benchmark/README.md"><img alt="Opus benchmark 11 of 11 tests" src="https://img.shields.io/badge/Opus_benchmark-11%2F11-238264?style=flat-square"></a>
</p>

<p align="center">
  <a href="#install-with-your-agent">Install</a> ·
  <a href="#update-aorta">Update</a> ·
  <a href="#pick-your-model">Models</a> ·
  <a href="#your-first-session">Walkthrough</a> ·
  <a href="benchmark/README.md">Benchmarks</a> ·
  <a href="https://blood-lang.org/">Blood language</a>
</p>

Give Aorta a task in plain English. It reads your [Blood](https://blood-lang.org/) package, looks up the APIs your compiler actually ships, proposes edits, and feeds failures back to the model until the code passes or the task stops. **You get to review each edit before it lands.**

We ran and published these benchmarks under Aorta’s original name, **Artery**. With Opus 5.6, Aorta finished both Blood tasks faster than **Pi, Claude Code, and OpenCode**, taking **43.72 seconds** and **15,890 tokens** in total. All four passed 11/11 tests. In a separate GPT comparison on the same tasks, Aorta took **53.47 seconds** versus **236.25 seconds for OpenAI Codex**. [See the results ↓](#same-model-four-harnesses)

## Install with your agent

Copy this into the coding agent you already use. It can set up Aorta without seeing your API keys.

```text
Install Aorta from https://github.com/CoreyRo/Aorta on this Windows x64
machine. Follow docs/INSTALL.md. Check for PowerShell 7 and the Blood version required by the release. Build from source for Blood 0.0.30 if needed.
Use the latest official ZIP, verify its SHA-256, and install for my user.
Run aorta doctor and a local guide lookup. Show me how to start aorta
chat in my project with my existing model provider. Don't send project
files, change my model defaults, or make paid calls during installation.
```

**Prefer to install it yourself?** [Download the Windows ZIP](https://github.com/CoreyRo/Aorta/releases/latest/download/Aorta-windows-x64.zip) · [GitHub CLI](docs/INSTALL.md#github-cli) · [PowerShell](docs/INSTALL.md#powershell) · [Build from source](docs/INSTALL.md#build-from-source) · [Install as a project skill](docs/INSTALL.md#project-skill)

This source tree builds **Aorta 0.3.2 with Blood 0.0.30**. The Windows x64 ZIP for Aorta 0.3.1 requires Blood 0.0.29. Linux x86_64 support is available in this source tree. With the Linux Blood distribution and its compiler dependencies installed, run the following from the repository root as your regular user.

```sh
./build.sh
./install.sh
"$HOME/.local/bin/aorta" doctor
"$HOME/.local/bin/aorta" ask 'How do I propagate a typed failure?'
```

Add `$HOME/.local/bin` to your PATH to use `aorta` from a project. [Linux prerequisites, verified archives and updates](docs/INSTALL.md#linux-x86_64) · [Linux provider setup](docs/MODELS.md#linux-shell)

## Update Aorta

**Already using Artery?** [Migrate from Artery](docs/INSTALL.md#migrate-from-artery) or give your agent this prompt.

```text
Migrate my Artery installation to Aorta. Follow “Migrate from Artery”
in docs/INSTALL.md at https://github.com/CoreyRo/Aorta.
Verify the latest Windows ZIP and run its Upgrade.ps1 against my installed
artery.exe. Check that aorta version and aorta doctor work.
```

The migration installs `aorta.exe` alongside `artery.exe`. Use `aorta` for future sessions.

**Already using Aorta on Windows?** Run `aorta update` from any directory. Aorta checks Blood compatibility and the download’s SHA-256, installs the executable, runs a health check and restores the previous build if the check fails. On Linux, run `./update.sh` from an extracted, verified Linux package.

| Command | Purpose |
|---|---|
| [`aorta compare --from VERSION --to VERSION`](docs/COMPARE.md) | Compare diagnostics from two installed Blood compilers offline |
| `aorta version` | Print the installed version |
| `aorta update --check` | Look for a release without installing |
| `aorta update` | Install the latest compatible update on your channel |
| `aorta update --rollback` | Restore the previous verified executable |
| `aorta doctor [--check-skills]` | Inspect Aorta, Blood, its guides and local Blood skill copies. Use `--check-skills` to require a verifiable compiler skill and matching project copies. [Doctor results](SKILL.md#reading-the-doctor-skill-check) |

Stable is the default. Try `aorta update --channel nightly` for preview builds or `aorta update --channel stable` to switch back. Chat and supervised writes check GitHub once per UTC day and only show a notice. Set `$env:AORTA_NO_UPDATE_CHECK = '1'` to turn off startup checks. [Channels, offline use and recovery](docs/INSTALL.md#updates-and-recovery)

## Pick your model

From the directory containing `package.blood` or `workspace.blood`, choose one of these PowerShell setups or follow the [Linux shell examples](docs/MODELS.md#linux-shell).

**OpenAI Codex** · default, uses a signed-in Codex CLI

```powershell
aorta doctor
aorta chat
```

**Claude Code** · uses a signed-in Claude CLI with Opus 5.6

```powershell
$env:BLOOD_PROVIDER = 'claude'
aorta chat
```

**Ollama** · run a local coding model with the Ollama server running

```powershell
ollama pull qwen2.5-coder:7b
Remove-Item Env:BLOOD_API_KEY -ErrorAction SilentlyContinue
$env:BLOOD_PROVIDER = 'http'
$env:BLOOD_ENDPOINT = 'http://127.0.0.1:11434/v1/chat/completions'
$env:BLOOD_MODEL = 'qwen2.5-coder:7b'
aorta chat
```

[OpenAI API](docs/MODELS.md#openai-api) · [LM Studio](docs/MODELS.md#lm-studio) · [llama.cpp](docs/MODELS.md#llamacpp) · [Other compatible servers](docs/MODELS.md#other-servers) · [Model setup and troubleshooting](docs/MODELS.md)

## Your first session

Try a change with a clear failure case. In `aorta chat`, type each line separately.

```text
/map
/ask How do I propagate a typed failure?
Add a batch operation that rejects insufficient quota without changing the balance. Report the failing index. Add a regression test.
/finish
/exit
```

Aorta shows the file, line, and proposed replacement. Type lowercase **y** to apply it. Declining stops the task. If a check fails, the agent sees the diagnostic and can try another edit. Review the diff before committing.

**Want one task instead of a chat?** Use `write` for approval on every edit.

```powershell
aorta write 'Find the first failing test, fix its cause and add a regression case in a new test file.'
git diff
git status --short
```

For unattended work in a trusted disposable checkout, use `aorta auto 'your task'`. It writes without prompting. Earlier changes remain on disk if a later step fails.

> [!IMPORTANT]
> Model tasks send the request, selected source, compiler context and diagnostics to your chosen provider. Tests run with your permissions. Use trusted projects and a clean branch. Check your CLI billing account before starting. [Safety and limits](docs/MODELS.md#safety-and-limits)

## Why a Blood-specific harness?

A Blood function can require a service, propagate a typed failure, borrow an input, or consume a value. A plausible-looking change can break a caller several files away. Aorta asks the installed toolchain for the contract before asking the model to change it.

| When you need to… | Aorta can… | Try locally |
|---|---|---|
| Understand a package | Read compiler declarations and callers | `aorta context` |
| Find an existing implementation | Search project symbols, tests and library signatures | `aorta prepare quota` |
| Check ownership or effects | Rank passages from the installed Blood guides | `aorta ask "When do I need move?"` |
| Fix a regression | Run a focused check and surface a repair suggestion | `aorta verify "quota"` |
| Decide whether to ship | Run check, lint and the full test suite | `aorta finish` |

These commands use the local toolchain without calling a model. The agent also checks for stale files and ambiguous edits. A full revert cannot count as a successful change. [Explore the Blood implementation](native/agent.blood) · [Read the action protocol](native/protocol.blood)

## Same model, four harnesses

Two real programming exercises on synthetic Blood packages. One required overflow-safe sensor debounce across batches. The other required single-pass Unicode template expansion without reinterpreting inserted text. Each host requested **Claude Opus 5.6 at low effort**.

| Coding harness | Debounce | Templates | Total time | Total tokens | Tests |
|:--|--:|--:|--:|--:|--:|
| **Aorta** | **20.476 s** | **23.246 s** | **43.722 s** | **15,890** | **11/11** |
| Pi | 26.757 s | 32.308 s | 59.065 s | 142,764 | 11/11 |
| Claude Code | 28.725 s | 39.543 s | 68.268 s | 183,741 | 11/11 |
| OpenCode | 104.131 s | 95.911 s | 200.042 s | 115,220 | 11/11 |

**26% less time than Pi, 36% less than Claude Code, 78% less than OpenCode** across these two tasks. One run per task on one Windows machine. Tokens include cache reads and writes. Access routes and tool permissions differed. OpenCode recorded the requested model only.

### Aorta vs OpenAI Codex

Both sides requested `gpt-6.2-sol` at low effort through the same Codex CLI. On the two tasks above, Aorta used **77% less time and 92% fewer total tokens**.

| Blood development tasks | Harness | Time | Total tokens | Tests |
|:--|:--|--:|--:|--:|
| Debounce + templates | **Aorta** | **53.470 s** | **49,151** | **11/11** |
| Debounce + templates | OpenAI Codex | 236.250 s | 639,193 | 11/11 |
| Scanner + pagination + quota | **Aorta** | **77.694 s** | **81,274** | **20/20** |
| Scanner + pagination + quota | OpenAI Codex | 316.503 s | 1,006,254 | 20/20 |

The two rounds used different builds of Artery before its rename to Aorta. The earlier scanner task had been seen during preflight, and Codex hit a native compiler restriction. Both sides used the VM for the later two-task comparison. The Codex CLI did not report the resolved model revision.

**[Methodology, limitations and hard data →](benchmark/README.md)** · [CSV](benchmark/trials.csv) · [Per-trial JSON](benchmark/evidence) · [Submitted Blood code](benchmark/evidence/opus)

## Built in Blood

### What runs on your machine

Aorta runs the Blood compiler and your project's tests with your permissions. Depending on your provider, it starts Claude Code, Codex or the system curl. Windows updates use curl and certutil. Linux updates use a local archive and sha256sum. Both installers run health checks. Use trusted projects and review edits before running tests.

The [Blood scan](https://github.com/CoreyRo/Aorta/actions/workflows/blood-scan.yml) runs on pull requests and pushes to `main`. See [what the scanner flags and how to report a vulnerability privately](SECURITY.md).

### Contribute

Explore [the source](native), [run the tests](docs/INSTALL.md#build-from-source), or [report a reproducible issue](https://github.com/CoreyRo/Aorta/issues). Include your Blood version, the smallest failing example and a redacted diagnostic. Leave secrets and private source out of public issues.

Download the [Aorta logo (ZIP)](https://github.com/CoreyRo/Aorta/releases/download/v0.3.0/Aorta-Logo.zip) · [Aorta icon (ZIP)](https://github.com/CoreyRo/Aorta/releases/download/v0.3.0/Aorta-Icon.zip)

Aorta is free to use. If it’s saved you some time and you’d like to [buy me a coffee on Ko-fi](https://ko-fi.com/coreyro), I’d appreciate it. No pressure. A bug report or a note about what you’re building in Blood is always welcome, too.

Created by **[Corey Rodems](https://github.com/CoreyRo)** · [MIT](LICENSE) · Independent project for the [Blood programming language](https://blood-lang.org/).
