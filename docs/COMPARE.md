# Compare two installed Blood compilers

Run the command in the root containing the package or workspace to compare. Supply absolute paths to two trusted local compiler executables. Aorta verifies each version with `-V` before running its check.

```powershell
$env:AORTA_COMPARE_FROM_BIN = 'C:\Blood\0.0.29\bin\blood.exe'
$env:AORTA_COMPARE_TO_BIN = 'C:\Blood\0.0.30\bin\blood.exe'
aorta compare --from 0.0.29 --to 0.0.30
```

```sh
aorta compare --from 0.0.29 --to 0.0.30 \
  --from-bin /opt/blood/0.0.29/bin/blood \
  --to-bin /opt/blood/0.0.30/bin/blood
```

Each path flag overrides its corresponding environment variable. Both sides use the explicitly selected compiler with toolchain auto-install disabled. Aorta reads each project file once and writes its bytes to two independent temporary trees. Each side runs `blood check --offline --frozen --all-errors --json` in its own tree with a separate database, home and cache. Aorta removes both trees on return.

The JSON report includes each version, compiler exit status, check result and diagnostics. The `added` and `removed` arrays compare messages after normalizing scratch project paths. Reordered messages are equivalent and repeated messages count separately. A wording change appears in both arrays.

| Exit | Meaning |
|---|---|
| 0 | Both checks completed with matching results, including matching source errors. |
| 1 | Both checks completed and their results or diagnostics differ. |
| 2 | The comparison could not complete. Inspect the top-level error or each side’s error field. |

## Inputs

Run from the workspace root when packages depend on siblings. The copy includes regular files and directories under that root and skips `.git` and `.blood`. Links and special files stop the comparison. Snapshot limits are 16,384 entries, 64 directory levels, 32 MiB per file and 256 MiB total. The system temporary directory must be outside the project. File bytes are preserved without copying file modes or ownership.

For a locked package that needs external dependencies, set `AORTA_COMPARE_PKG_CACHE` to an absolute local Blood package cache directory containing the locked packages. Aorta seeds both temporary package caches with independent copies subject to the same snapshot limits. Missing offline dependencies produce a failed comparison. The comparison covers self-contained source trees and the supplied offline packages. External filesystem inputs and absolute paths in project configuration fall outside the snapshot.
