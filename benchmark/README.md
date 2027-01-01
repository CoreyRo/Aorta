# Aorta benchmarks • Blood 0.0.28

[Home](../README.md) · [All 18 timed trials as CSV](trials.csv) · [Individual JSON results](evidence/) · [Opus cache breakdown](opus.md)

We ran these trials and published the results under the name Artery before the rename to Aorta. The measurements are unchanged.

**Question:** With the same model request and the same starting code, how long does each coding harness take to produce a working Blood implementation? Correctness comes first. Count a completion only when the agent exits successfully before the deadline and the independent judge passes. Compare seconds and tokens across jointly completed tasks.

## Opus 5.6 results

| Host | Debounce | Label expansion | Total | Input incl. cache | Output | Total tokens | Passed |
|---|---:|---:|---:|---:|---:|---:|---:|
| Aorta | 20.476 s | 23.246 s | 43.722 s | 12,009 | 3,881 | 15,890 | 11/11 |
| Pi | 26.757 s | 32.308 s | 59.065 s | 137,136 | 5,628 | 142,764 | 11/11 |
| Claude Code | 28.725 s | 39.543 s | 68.268 s | 177,182 | 6,559 | 183,741 | 11/11 |
| OpenCode | 104.131 s | 95.911 s | 200.042 s | 109,464 | 5,756 | 115,220 | 11/11 |

[Debounce task](confirmation/alarm-debounce/task.md) · [Debounce acceptance tests](confirmation/alarm-debounce/hidden/acceptance_tests.blood) · [Formatter task](confirmation/label-expansion/task.md) · [Formatter acceptance tests](confirmation/label-expansion/hidden/acceptance_tests.blood) · [All eight submissions](evidence/opus/)

The debounce task required state across batches, threshold changes, an offset API and handling the maximum unsigned integer. The formatter had to process escapes and substitutions in one pass without reinterpreting inserted text. Both exercised actual edits, compiler calls, lint and tests in synthetic packages. Two public tests per package plus three and four held-out cases made 11 independent checks per host.

### How the four hosts ran

- Windows x64, Blood 0.0.28, one trial per task and host, fresh checkout and compiler store, verdict caching disabled. Each candidate received the same task and starter code. The time limit was 360 seconds per trial. The stopwatch includes process startup, model calls and tools through candidate exit. Independent grading runs afterward.
- Each requested `claude-opus-5-6` at low effort. Claude Code 2.1.346 used file and shell tools. Aorta used the same signed-in CLI with tools disabled and executed its own Blood actions. The CLI warned about an unrecognized model name during preflight. All four result records subsequently reported the expected canonical model.
- Pi 1.12.0 and OpenCode 1.19.6 used isolated profiles and direct Anthropic API access. Pi identified the model on assistant events. OpenCode recorded the requested model only. The clients used different system prompts, permissions and transports. Pi used shell directory listings. OpenCode had selected Blood commands. Claude Code retried a denied compound command on debounce. No rejected command was excluded from the clock.
- Order on debounce was Claude Code then Aorta. Order on labels was Aorta then Claude Code. The second block ran Pi then OpenCode on debounce and reversed that order on labels. All candidates were asked to use the VM. [Trial runner](Trial.ps1) · [Host runner](NativeHosts.ps1)
- [The judge](Judge.ps1) checks protected inputs and required files, excludes extra candidate test files from scoring, adds the withheld tests in a clean copy, then runs check, lint and tests. Withheld cases stayed outside candidate projects during the timed trials. This was cooperative separation without OS-level read isolation. Tests use the package namespace and do not prove external API visibility.
- The combined public, submitted and acceptance tests subsequently passed **98/98 on the VM and 98/98 on the native engine** across eight submissions. Candidate-added test counts differ. Only the shared 11 checks rank correctness.

### Token accounting

Total = reported input including cache reads and writes + output. The [Claude parser](ClaudeMetrics.ps1) reads final model usage once per CLI invocation. The [host parser](HostMetrics.ps1) uses Pi assistant message ends and OpenCode step finishes, including separately reported reasoning. The input columns already include cache. Never add cache columns again. Host totals were checked against recorded events before publication. Raw session logs stay private.

Aorta used 12,456 tokens excluding cache reads against 37,232 for Claude Code. That comparison still includes writes and output. Token ratios are not billing ratios. Time saved = 1 − Aorta seconds / comparison seconds. All hosts tied on observed correctness. The small sample, order and environment differences make this an observation about these trials, not a general ranking.

## OpenAI Codex results

Both arms requested `gpt-6.2-sol` at low effort using Codex CLI 0.177.3. The resolved backend revision was unavailable. Codex used the local installation including ambient skills. Aorta used its own compiler context, editor and verification loop.

| Task | Aorta seconds | Codex seconds | Aorta tokens | Codex tokens | Each passed |
|---|---:|---:|---:|---:|---:|
| [Debounce](confirmation/alarm-debounce/task.md) | 27.334 | 64.261 | 16,833 | 284,446 | 5/5 |
| [Label expansion](confirmation/label-expansion/task.md) | 26.136 | 171.989 | 32,318 | 354,747 | 6/6 |
| **[VM confirmation](evidence/confirmation/)** | **53.470** | **236.250** | **49,151** | **639,193** | **11/11** |
| [Scanner](cases/scanner-runs/task.md) | 23.036 | 153.708 | 32,040 | 252,969 | 6/6 |
| [Pagination](cases/manifest-pages/task.md) | 23.293 | 69.304 | 16,198 | 311,757 | 7/7 |
| [Quota](cases/dispatch-quota/task.md) | 31.365 | 93.491 | 33,036 | 441,528 | 7/7 |
| **[Earlier three pairs](evidence/paired/)** | **77.694** | **316.503** | **81,274** | **1,006,254** | **20/20** |

An initial preflight was invalid. Codex could not launch shell tools and Aorta appended to a protected test file. We corrected the environment, clarified the rule for both hosts and repeated the scanner case. Codex then encountered a native compiler restriction. Excluding scanner, pagination and quota took 54.658 s and 49,234 tokens for Aorta against 162.795 s and 753,285 tokens for Codex. The VM confirmation used two fresh tasks with matched engine instructions. The three-pair and confirmation runs used different builds.

## Verify the evidence

From the repo root in PowerShell 7, regenerate the tables and rerun trusted Opus submissions without calling a model.

Current replay and trial scripts require Blood 0.0.29. To replay with the original compiler, use the scripts and fixtures from [v0.3.0](https://github.com/CoreyRo/Aorta/tree/v0.3.0/benchmark) with Blood 0.0.28. Set `BLOOD_BIN` to the absolute path of the pinned `blood.exe` or put it on `PATH`. The judge checks the compiler again before grading.

```powershell
./benchmark/Export.ps1
./benchmark/OpusTable.ps1
./benchmark/Replay.ps1 -Run opus -Published
./benchmark/Replay.ps1 -Run opus -Published -ApiHosts
```

The JSON arm `blood` identifies Aorta. The arm `stock` identifies Claude Code in Opus and Codex elsewhere. Each evidence directory contains the SHA-256 of the pre-branding executable used for that series. Those hashes identify historical builds. The release has a different executable name, command text and checksum. JSON and code let readers verify arithmetic and behavior. They cannot reproduce historical model latency or prove the provider's internal execution.

## Run new trials

**These commands send synthetic tasks to providers and consume usage.** Run only the desired series. Build first. Use a new output name for each run. For the API pair, use a clean checkout where the local results directory does not yet exist.

```powershell
./Build.ps1
./benchmark/Run.ps1 -Run codex-vm -Confirmation
./benchmark/Run.ps1 -Run codex-earlier
./benchmark/Run.ps1 -Run opus -Confirmation -Claude
./benchmark/NativeHosts.ps1 -Budget 5
```

The last command requires Node, Pi, OpenCode and `ANTHROPIC_API_KEY`. Set `BW_PI_CLI` to the absolute Pi CLI JavaScript entry point. Optionally set `BW_PI_NODE` and `BW_OPENCODE_BIN`. The budget stops new starts at the estimated threshold. An in-flight trial can exceed it. Review current rates in [Anthropic's model guide](https://platform.claude.com/docs/en/models/opus-5-6/overview) before using the estimator. Keep raw logs and keys private. Since the tasks are now public, use new cases and multiple randomized repeats to measure generalization.
