# Security policy

## Report a vulnerability

[Open a private security report on GitHub](https://github.com/CoreyRo/Aorta/security/advisories/new). Keep exploit details, credentials and private source out of public issues. Include your Aorta version, Blood version, operating system, provider, and a minimal reproduction using synthetic data. Describe the expected and observed behavior and the impact. Redact secrets from logs.

Use the latest stable release for fixes. If a problem occurs on nightly, include the full nightly version. Blood is pre-alpha. Run Aorta only in projects you trust and use a clean branch so you can review or revert changes.

## Interpreting the Blood scan

- **Process execution.** Aorta starts Blood for compiler queries and tests. The Claude Code and Codex adapters pass prompts on standard input with fixed CLI options. The HTTP adapter passes its request and authorization header to the system curl on standard input. Aorta starts these processes directly. Treat the configured binaries, their environment and the project as trusted. Tests have your account's permissions. Model requests can send source and diagnostics to the provider you choose.
- **Executable lookup.** Diagnostics and updates locate the running image through [`std.sys.Process.self_path()`](native/self_path.blood). This keeps platform-specific calls inside Blood's host service. Aorta no longer declares FFI or requests direct Libc access. The v0.3.0 release still uses the older lookup.
- **Updates.** On Windows, Aorta uses system curl and certutil to download and verify release files, then launches the replacement for health checks. Linux installers verify local package and backup digests using sha256sum and run doctor. A matching hash detects download corruption. It cannot protect against a compromised publisher. See [updates and recovery](docs/INSTALL.md#updates-and-recovery).
- **Compiler version.** [The workspace](workspace.blood) pins Blood 0.0.29 for Aorta. Standalone fixtures and comparisons carry their own pins. Benchmark trials and replay verify the compiler version before running, preserving the original manifests and checksums for the [published measurements](benchmark/README.md).

The [read-only scanner workflow](.github/workflows/blood-scan.yml) checks pull requests and pushes to main. High and critical findings fail the job. A passing scan does not establish that a project is safe to execute.
