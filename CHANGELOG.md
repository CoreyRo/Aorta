# Aorta changelog

## 0.3.1

- Aorta now requires Blood 0.0.29. The Windows guide search reads the documentation bundled with this compiler release.
- Diagnostics and updates use Blood’s `std.sys.Process.self_path()` to locate the running executable.
- To upgrade from Aorta 0.3.0, [install Blood 0.0.29](docs/INSTALL.md#prerequisites) and verify the new installation with `aorta doctor`. Keep Blood 0.0.28 available if you plan to roll back.
