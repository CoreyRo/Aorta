# Aorta changelog

## Unreleased

- Linux x86_64 builds run with Blood 0.0.29. The CLI finds executable compiler symlinks, reads installed guides, and supports Codex, Claude and HTTP providers.
- Added a user-local installer, verified offline updates and rollback, and a Linux CI workflow that builds and tests the packaged CLI. See [Linux setup](docs/INSTALL.md#linux-x86_64).

## 0.3.1

- Aorta now requires Blood 0.0.29. The Windows guide search reads the documentation bundled with this compiler release.
- Diagnostics and updates use Blood’s `std.sys.Process.self_path()` to locate the running executable.
- To upgrade from Aorta 0.3.0, [install Blood 0.0.29](docs/INSTALL.md#prerequisites) and verify the new installation with `aorta doctor`. Keep Blood 0.0.28 available if you plan to roll back.
