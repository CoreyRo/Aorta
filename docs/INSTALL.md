# Install Aorta

[Home](../README.md) · [Model setup](MODELS.md) · [Latest release](https://github.com/CoreyRo/Aorta/releases/latest)

**Blood 0.0.30 on Windows x64 or Linux x86_64.** The Windows scripts use PowerShell 7. The Linux installer uses Bash. For a portable setup, run the built executable directly. Aorta is independent of the Blood project.

## Linux x86_64

Use the full `blood-0.0.30-linux-x86_64.tar.gz` distribution from [Blood 0.0.30](https://github.com/anomalyco/blood/releases/tag/v0.0.30). Keep its libraries and guides together. Put its `blood` executable on PATH or export `BLOOD_BIN` with the absolute path. Check `"$BLOOD_BIN" --version` if using an override, or `blood --version` for PATH discovery.

Linux CI targets Ubuntu 24.04 with Clang 19 and LLD 19. Install Bash, GNU coreutils, GNU tar, gzip, grep, util-linux (`flock`) and Python 3 for packaging and installation. The CLI uses `/usr/bin/test` to check executable access. The HTTP provider also uses `/usr/bin/curl`.

From a checkout containing the Linux scripts, build and install as your regular user. Set `BLOOD_CC=clang-19` if needed to select your installed compiler.

```sh
./build.sh
./install.sh
export PATH="$HOME/.local/bin:$PATH"
aorta doctor
aorta ask 'How do I propagate a typed failure?'
```

The installer puts the executable at `$HOME/.local/bin/aorta`. Add the PATH setting to your shell profile to keep it. To use the portable build, invoke the absolute path to `bin/aorta` instead. Run `aorta verify` or `aorta finish` from a directory containing `package.blood` or `workspace.blood`.

### Linux archives and updates

`./release.sh` packages the built executable into a new `dist/v<version>/` directory. For a full build, test and package run, use `bash test-linux.sh` from a fresh checkout. Both commands require the versioned output directory to be absent. The Linux workflow also produces these files as a CI artifact.

To install a local package, obtain the archive, standalone binary and checksum file together from a trusted build. In an empty directory containing the three files, run

```sh
sha256sum --check --strict SHA256SUMS-linux.txt &&
    tar -xzf Aorta-linux-x64.tar.gz &&
    ./Aorta/install.sh
"$HOME/.local/bin/aorta" doctor
```

To replace an existing installation, verify and extract the new archive, then run `./Aorta/update.sh`. The update checks the package digest and runs doctor before and after installation. To restore the previous binary, set `BLOOD_BIN` to its matching compiler (Blood 0.0.29 for Aorta 0.3.1), then run `./Aorta/update.sh --rollback`. The script verifies the saved checksum and runs the compiler check from the backup before and after replacement. The installer stores the backup and its digest beside the executable as `aorta.previous` and `aorta.previous.sha256`. If an installation is interrupted, rerun the same command. It recovers the previous state before retrying. To uninstall, remove the backup and digest if present and `$HOME/.local/bin/aorta`.

## Windows agent install

Give your coding agent the [install prompt](../README.md#install-with-your-agent). The agent should check the prerequisites below, download the official ZIP and checksums, verify the ZIP, then install in the current user's profile. Keep existing files intact. The two local checks below complete setup without sending source to a model.

## Prerequisites

This source tree builds Aorta 0.3.2 with Blood 0.0.30. Keep Blood 0.0.29 for Aorta 0.3.1 and Blood 0.0.28 for Aorta 0.3.0. For Aorta 0.3.2, point `BLOOD_BIN` at Blood 0.0.30 and check its version from outside any pinned project. Run `blood guide upgrading` there for instructions on migrating older projects.

1. Get [Blood](https://blood-lang.org/) from the [official 0.0.30 release](https://github.com/anomalyco/blood/releases/tag/v0.0.30). Pick `blood-0.0.30-windows-x86_64.zip`, extract the full distribution and add the directory containing `blood.exe` to PATH. Keep the included guides and standard library.
2. Check `blood --version`. Aorta 0.3.2 expects exactly 0.0.30. If the latest ZIP still contains 0.3.1, use its matching compiler or [build from source](#build-from-source) for 0.0.30. For a side-by-side install, set `$env:BLOOD_BIN` to the absolute path of the pinned executable in this shell.
3. Use [PowerShell 7](https://github.com/PowerShell/PowerShell/releases) for the commands below. A provider is only needed for chat and code writing.

## Portable ZIP

Download [Aorta-windows-x64.zip](https://github.com/CoreyRo/Aorta/releases/latest/download/Aorta-windows-x64.zip) and [SHA256SUMS.txt](https://github.com/CoreyRo/Aorta/releases/latest/download/SHA256SUMS.txt) into an empty directory. Use the verification block below. To skip installation, run `./Aorta/bin/aorta.exe doctor` after extraction and use the absolute executable path from a project. The executable is unsigned.

## GitHub CLI

From an empty directory with [GitHub CLI](https://cli.github.com/) available, download both files.

```powershell
gh release download --repo CoreyRo/Aorta --pattern Aorta-windows-x64.zip --pattern SHA256SUMS.txt
```

Continue with [verification](#verify-and-install).

## PowerShell

From an empty directory, download directly from GitHub Releases.

```powershell
$base = 'https://github.com/CoreyRo/Aorta/releases/latest/download'
foreach ($file in 'Aorta-windows-x64.zip','SHA256SUMS.txt') {
    Invoke-WebRequest "$base/$file" -OutFile $file
}
```

## Verify and install

```powershell
$zip = 'Aorta-windows-x64.zip'
$hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
if ((Get-Content ./SHA256SUMS.txt) -notcontains "$hash  $zip") { throw 'Checksum mismatch' }
if (Test-Path ./Aorta) { throw 'Use an empty destination' }
Expand-Archive -LiteralPath $zip -DestinationPath .
./Aorta/Install-User.ps1 -AddToPath
```

This copies `aorta.exe` to `%LOCALAPPDATA%\Programs\Aorta` and appends the directory to your user PATH. No administrator privileges are required. Open a **new terminal** and run the two local checks.

```powershell
aorta doctor
aorta ask 'How do I propagate a typed failure?'
```

Expect `"ok":true` and guide topics from the first command and ranked passages from the second. Now open a trusted Blood project and [choose a model](MODELS.md).

## Build from source

```powershell
git clone https://github.com/CoreyRo/Aorta.git
Set-Location Aorta
./Build.ps1
./bin/aorta.exe doctor
./Install-User.ps1 -AddToPath
```

For local validation run `./Test.ps1` from the repository. It rebuilds, checks and lints the Blood sources, runs native tests, exercises package fixtures and uses a local simulated model to test recovery. It makes no paid model calls. The separate live benchmark runner consumes usage.

## Project skill

For a coding agent that reads project skills, run the following from a source build or the extracted Aorta directory. Replace the path with your project directory.

```powershell
./Install.ps1 -Project 'C:\work\my-blood-project'
```

This adds `.agents/skills/aorta/SKILL.md` and the local executable. Existing skill directories are preserved. Ask your host to read that file and use the local inspection commands. If your host uses another discovery location, point it at the file explicitly. For standalone chat, skip the skill.

## Migrate from Artery

For official Artery **v0.1.0**, **v0.2.0** and **v0.2.1-nightly.20261230**, close Artery and [download the Aorta ZIP and checksums](#portable-zip). Follow [Verify and install](#verify-and-install) through `Expand-Archive`, then use the migration script in place of `Install-User.ps1`. It checks the old executable's SHA-256 and installs Aorta alongside it. Keep Artery as a fallback.

For the standard user installation at `%LOCALAPPDATA%\Programs\Artery\artery.exe`, run these commands from the directory where you extracted the ZIP.

```powershell
./Aorta/Upgrade.ps1
& "$env:LOCALAPPDATA\Programs\Artery\aorta.exe" version
& "$env:LOCALAPPDATA\Programs\Artery\aorta.exe" doctor
```

For a custom or portable installation, pass the absolute local path to the old `artery.exe`. Replace the example directory in all three commands.

```powershell
./Aorta/Upgrade.ps1 -Target 'C:\Tools\Artery\artery.exe'
& 'C:\Tools\Artery\aorta.exe' version
& 'C:\Tools\Artery\aorta.exe' doctor
```

Use `aorta` in scripts and shortcuts once doctor reports `"ok":true`. If the directory is already on PATH, both commands are available. For an unrecognized build or a conflicting `aorta.exe`, use the [user installer](#verify-and-install) in a clean directory.

For an old project skill, [install the Aorta skill](#project-skill) from the extracted Aorta directory. It creates `.agents/skills/aorta` alongside `.agents/skills/artery`. Point your agent at the new `SKILL.md` and retire the old skill after verification.

Rename `ARTERY_CHANNEL` to `AORTA_CHANNEL` and `ARTERY_NO_UPDATE_CHECK` to `AORTA_NO_UPDATE_CHECK` if you set them. Aorta reads each old name only when its new name is unset. Existing `BLOOD_*` settings still apply.

## Updates and recovery

The updater targets the Aorta executable you launched. Use `Get-Command aorta.exe -All` to check for multiple installations. Run the update separately on each copy. It leaves project files, provider settings and login state alone. To refresh documentation or a skill file, use the latest ZIP.

```powershell
aorta update --check
aorta update
aorta doctor
```

Chat and write check the public GitHub manifest at most once per UTC day per version and channel when the local cache is available. The notice sends no project files, model requests or API keys. Startup checks are best effort. Set `$env:AORTA_NO_UPDATE_CHECK = '1'` for offline work. Explicit checks still run. Auto, version, doctor and local inspection commands skip the startup check.

### Stable and nightly

Stable releases use [GitHub Latest](https://github.com/CoreyRo/Aorta/releases/latest). [Nightly](https://github.com/CoreyRo/Aorta/releases/tag/nightly) is an opt-in prerelease channel. Preview builds are published as available. The installed version selects its channel unless you override it with `AORTA_CHANNEL` or an explicit flag. An explicit channel switch can select an older version.

```powershell
aorta update --check --channel nightly
aorta update --channel nightly
aorta update --channel stable
```

Aorta downloads the release manifest and Windows executable over HTTPS with Windows system curl, then checks SHA-256 using System32 certutil. Both assets come from the same GitHub repository. This detects corruption and mismatches. It does not protect against a compromised publisher. Releases are unsigned. The latest version on the selected channel must support your installed Blood compiler. Set `BLOOD_BIN` if you keep multiple compilers. An unavailable manifest, incompatible compiler or failed checksum stops installation.

### Rollback

Use `aorta update --rollback` to exchange the current and previous Aorta builds. It checks the saved digest before restoring the previous file and runs doctor afterward. Set `BLOOD_BIN` for the previous version if its compiler requirement differs. To return to Artery after migration, run the original `artery.exe`.

The updater needs a writable local directory without linked parents. It uses adjacent files for locking, staging and a single backup. A failed post-install probe triggers automatic restoration. An abrupt process kill or power loss between renames may require manual recovery.

1. Close all Aorta sessions. Preserve a copy of the entire installation directory. Leave the lock file alone.
2. If `aorta.exe.swapping.exe` remains, it is the pre-swap image. Verify its hash against a trusted copy of the prior release before restoring it to `aorta.exe`. Move any existing executable aside first. Never run a leftover `.pending.exe`.
3. If the backup digest is missing or inconsistent, move the backup and sidecar aside together. If you cannot verify the old build, install the [verified ZIP](#verify-and-install) into a clean directory. Run `aorta doctor` before resuming work.

## Remove

On Windows, exit Aorta, remove its dedicated installation directory and remove that directory from your user PATH. Remove any optional project skill separately. Your Blood packages and provider logins are independent of this installation.
