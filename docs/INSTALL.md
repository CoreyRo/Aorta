# Install Artery

[Home](../README.md) · [Model setup](MODELS.md) · [Latest release](https://github.com/CoreyRo/Artery/releases/latest)

**Windows x64 · Blood 0.0.28 · PowerShell 7 for scripts.** For a portable setup, use the executable directly. Artery is independent of the Blood project.

## Agent install

Give your coding agent the [install prompt](../README.md#install-with-your-agent). The agent should check the prerequisites below, download the official ZIP and checksums, verify the ZIP, then install in the current user's profile. Keep existing files intact. The two local checks below complete setup without sending source to a model.

## Prerequisites

1. Get [Blood](https://blood-lang.org/) from the [official 0.0.28 release](https://github.com/anomalyco/blood/releases/tag/v0.0.28). Pick `blood-0.0.28-windows-x86_64.zip`, extract the full distribution and add the directory containing `blood.exe` to PATH. Keep the included guides and standard library.
2. Check `blood --version`. Artery expects exactly 0.0.28. For a side-by-side install, set `$env:BLOOD_BIN` to the absolute path of the pinned executable in this shell.
3. Use [PowerShell 7](https://github.com/PowerShell/PowerShell/releases) for the commands below. A provider is only needed for chat and code writing.

## Portable ZIP

Download [Artery-windows-x64.zip](https://github.com/CoreyRo/Artery/releases/latest/download/Artery-windows-x64.zip) and [SHA256SUMS.txt](https://github.com/CoreyRo/Artery/releases/latest/download/SHA256SUMS.txt) into an empty directory. Use the verification block below. To skip installation, run `./Artery/bin/artery.exe doctor` after extraction and use the absolute executable path from a project. The executable is unsigned.

## GitHub CLI

From an empty directory with [GitHub CLI](https://cli.github.com/) available, download both files.

```powershell
gh release download --repo CoreyRo/Artery --pattern Artery-windows-x64.zip --pattern SHA256SUMS.txt
```

Continue with [verification](#verify-and-install).

## PowerShell

From an empty directory, download directly from GitHub Releases.

```powershell
$base = 'https://github.com/CoreyRo/Artery/releases/latest/download'
foreach ($file in 'Artery-windows-x64.zip','SHA256SUMS.txt') {
    Invoke-WebRequest "$base/$file" -OutFile $file
}
```

## Verify and install

```powershell
$zip = 'Artery-windows-x64.zip'
$hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
if ((Get-Content ./SHA256SUMS.txt) -notcontains "$hash  $zip") { throw 'Checksum mismatch' }
if (Test-Path ./Artery) { throw 'Use an empty destination' }
Expand-Archive -LiteralPath $zip -DestinationPath .
./Artery/Install-User.ps1 -AddToPath
```

This copies `artery.exe` to `%LOCALAPPDATA%\Programs\Artery` and appends the directory to your user PATH. No administrator privileges are required. Open a **new terminal** and run the two local checks.

```powershell
artery doctor
artery ask 'How do I propagate a typed failure?'
```

Expect `"ok":true` and guide topics from the first command and ranked passages from the second. Now open a trusted Blood project and [choose a model](MODELS.md).

## Build from source

```powershell
git clone https://github.com/CoreyRo/Artery.git
Set-Location Artery
./Build.ps1
./bin/artery.exe doctor
./Install-User.ps1 -AddToPath
```

For local validation run `./Test.ps1` from the repository. It rebuilds, checks and lints the Blood sources, runs native tests, exercises package fixtures and uses a local simulated model to test recovery. It makes no paid model calls. The separate live benchmark runner consumes usage.

## Project skill

For a coding agent that reads project skills, run the following from a source build or the extracted Artery directory. Replace the path with your project directory.

```powershell
./Install.ps1 -Project 'C:\work\my-blood-project'
```

This adds `.agents/skills/artery/SKILL.md` and the local executable. Existing skill directories are preserved. Ask your host to read that file and use the local inspection commands. If your host uses another discovery location, point it at the file explicitly. For standalone chat, skip the skill.

## Upgrade from v0.1.0

The first release predates self-update. Close existing sessions. In **an empty directory**, run this one-time upgrade in PowerShell 7. It downloads and verifies the new Windows ZIP and uses its bundled Blood updater to replace the original official v0.1.0 binary.

```powershell
$ErrorActionPreference = 'Stop'
$base = 'https://github.com/CoreyRo/Artery/releases/latest/download'
$zip = 'Artery-windows-x64.zip'
if (Test-Path ./Artery) { throw 'Start in an empty directory' }
Invoke-WebRequest "$base/$zip" -OutFile $zip
Invoke-WebRequest "$base/SHA256SUMS.txt" -OutFile SHA256SUMS.txt
$sums = Get-Content ./SHA256SUMS.txt
$hash = (Get-FileHash $zip -Algorithm SHA256).Hash
if ($sums -notcontains "$hash  $zip") { throw 'Checksum mismatch' }
Expand-Archive $zip -DestinationPath .
./Artery/Upgrade.ps1
```

For a portable executable, another installation directory, or a project skill, replace the last line with the appropriate command. Supply the absolute path of the **old** executable.

```powershell
./Artery/Upgrade.ps1 -Target 'C:\Tools\Artery\artery.exe'
./Artery/Upgrade.ps1 -Target 'C:\work\my-project\.agents\skills\artery\artery.exe'
```

The default location is `%LOCALAPPDATA%\Programs\Artery\artery.exe`. Locally compiled builds may have a different checksum. For those, keep the old file as a backup and use the normal [installation instructions](#verify-and-install). You can also run the new portable executable directly. Finish with `artery version` and `artery doctor`.

## Updates and recovery

From v0.2.0 onward, the updater targets the executable you launched. Use `Get-Command artery.exe -All` to check for multiple installations. Run the update separately on each copy. It leaves project files, provider settings and login state alone. To refresh documentation or a skill file, use the latest ZIP.

```powershell
artery update --check
artery update
artery doctor
```

Chat and write check the public GitHub manifest at most once per UTC day per version and channel when the local cache is available. The notice sends no project files, model requests or API keys. Startup checks are best effort. Set `$env:ARTERY_NO_UPDATE_CHECK = '1'` for offline work. Explicit checks still run. Auto, version, doctor and local inspection commands skip the startup check.

### Stable and nightly

Stable releases use [GitHub Latest](https://github.com/CoreyRo/Artery/releases/latest). [Nightly](https://github.com/CoreyRo/Artery/releases/tag/nightly) is an opt-in prerelease channel. Preview builds are published as available. The installed version selects its channel unless you override it with `ARTERY_CHANNEL` or an explicit flag. An explicit channel switch can select an older version.

```powershell
artery update --check --channel nightly
artery update --channel nightly
artery update --channel stable
```

Artery downloads the release manifest and Windows executable over HTTPS with Windows system curl, then checks SHA-256 using System32 certutil. Both assets come from the same GitHub repository. This detects corruption and mismatches. It does not protect against a compromised publisher. Releases are unsigned. The latest version on the selected channel must support your installed Blood compiler. Set `BLOOD_BIN` if you keep multiple compilers. An unavailable manifest, incompatible compiler or failed checksum stops installation.

### Rollback

Use `artery update --rollback` to exchange the current and previous builds. It checks the saved digest before restoring the previous file and runs doctor afterward. Set `BLOOD_BIN` for the previous version if its compiler requirement differs. Returning to v0.1.0 removes the update command, so keep the ZIP for the next upgrade.

The updater needs a writable local directory without linked parents. It uses adjacent files for locking, staging and a single backup. A failed post-install probe triggers automatic restoration. An abrupt process kill or power loss between renames may require manual recovery.

1. Close all Artery sessions. Preserve a copy of the entire installation directory. Leave the lock file alone.
2. If `artery.exe.swapping.exe` remains, it is the pre-swap image. Verify its hash against a trusted copy of the prior release before restoring it to `artery.exe`. Move any existing executable aside first. Never run a leftover `.pending.exe`.
3. If the backup digest is missing or inconsistent, move the backup and sidecar aside together. If you cannot verify the old build, install the [verified ZIP](#verify-and-install) into a clean directory. Run `artery doctor` before resuming work.

## Remove

Exit Artery, remove its dedicated installation directory and remove that directory from your user PATH. Remove any optional project skill separately. Your Blood packages and provider logins are independent of this installation.
