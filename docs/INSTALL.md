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

## Upgrade or remove

Exit Artery. Move the old executable aside before installing a different build. To uninstall, remove the executable and its directory if empty, then remove that directory from your user PATH. Remove any optional project skill separately. Your Blood packages and provider logins are independent of this installation.
