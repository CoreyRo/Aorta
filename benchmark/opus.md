# Opus 5.6 on Blood 0.0.28

We ran these trials and published the results under the name Artery before the rename to Aorta. The measurements are unchanged.

| Host | Completed | Debounce (s) | Labels (s) | Total (s) | Tests passed | Tokens including cache | Cache reads | Cache writes |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Aorta | 2/2 | 20.476 | 23.246 | 43.722 | 11/11 | 15890 | 3434 | 8571 |
| Claude Code | 2/2 | 28.725 | 39.543 | 68.268 | 11/11 | 183741 | 146509 | 30651 |
| Pi | 2/2 | 26.757 | 32.308 | 59.065 | 11/11 | 142764 | 94964 | 42148 |
| OpenCode | 2/2 | 104.131 | 95.911 | 200.042 | 11/11 | 115220 | 78123 | 31319 |

Each task ran once per host. Seconds include model and tool use through candidate exit. Independent grading is outside the clock. Token totals include input, cache reads, cache writes and output. Usage comes from each host, with different telemetry. A dash means missing or incomplete data.

Claude Code and Aorta used the signed-in Claude CLI. Pi and OpenCode used direct Anthropic API access. All requested claude-opus-5-6 at low effort. Claude CLI reported the canonical model and Pi reported its model on assistant events. OpenCode recorded the request only. The transports and available shell commands differ. See [evaluation notes](README.md) before interpreting differences.
