# Security policy

## Report a vulnerability

[Open a private security report on GitHub](https://github.com/CoreyRo/Aorta/security/advisories/new). Keep exploit details, credentials and private source out of public issues. Include your Aorta version, Blood version, operating system, provider, and a minimal reproduction using synthetic data. Describe the expected and observed behavior and the impact. Redact secrets from logs.

Use the latest stable release for fixes. If a problem occurs on nightly, include the full nightly version. Blood is pre-alpha. Run Aorta only in projects you trust and use a clean branch so you can review or revert changes.

## Interpreting the Blood scan

- **Process execution.** Aorta starts Blood for compiler queries and tests. The Claude Code and Codex adapters pass prompts on standard input with fixed CLI options. The HTTP adapter passes its request and authorization header to Windows system curl on standard input. Aorta starts these processes directly. Treat the configured binaries, their environment and the project as trusted. Tests have your account's permissions. Model requests can send source and diagnostics to the provider you choose.
- **Native access.** Blood 0.0.28 requires the FFI declaration and `std.os.Libc` for [`std.os.self_path()`](native/self_path.blood). Aorta uses this to locate the running image for diagnostics and updates. Guessing from the current directory or PATH could select a different installation.
- **Updates.** Aorta uses Windows system curl and certutil to download and verify release files, then launches the replacement for health checks. A matching hash detects download corruption. It cannot protect against a compromised publisher. See [updates and recovery](docs/INSTALL.md#updates-and-recovery).
- **Benchmarks.** The frozen task packages and historical submissions preserve their original manifests for checksum verification and replay. Those manifests predate explicit compiler pins. Use Blood 0.0.28 when reproducing the [published measurements](benchmark/README.md).

The [read-only scanner workflow](.github/workflows/blood-scan.yml) checks pull requests and pushes to main. High and critical findings fail the job. A passing scan does not establish that a project is safe to execute.
