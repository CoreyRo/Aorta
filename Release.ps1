[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$exe = Join-Path $PSScriptRoot 'bin/aorta.exe'
if (![IO.File]::Exists($exe)) {
    throw 'Run Build.ps1 before packaging Aorta.'
}

$changes = git -C $PSScriptRoot status --porcelain
if ($LASTEXITCODE -ne 0 -or $changes) { throw 'Commit the release inputs before packaging.' }
$version = & $exe version
if ($LASTEXITCODE -ne 0 -or $version -isnot [string] -or
    $version -cnotmatch '^[0-9]+\.[0-9]+\.[0-9]+(-nightly\.[0-9]{8})?$') {
    throw 'Expected aorta version to return a stable or nightly version.'
}
$channel = if ($version.Contains('-nightly.')) { 'nightly' } else { 'stable' }
if (!(Select-String -LiteralPath "$PSScriptRoot/native/update.blood" -SimpleMatch ('priv const AORTA_VERSION: str = "' + $version + '"') -Quiet)) {
    throw 'Rebuild for the version in the committed sources.'
}

$dist = Join-Path $PSScriptRoot 'dist'
$destination = Join-Path $dist "v$version"
if (Test-Path -LiteralPath $destination) {
    throw "Release v$version already exists."
}

# Stage on the same volume so the entire release can be moved into place at once.
$stage = Join-Path $dist ([guid]::NewGuid().ToString())
$release = Join-Path $stage 'release'
$source = Join-Path $stage 'source.zip'
$tree = Join-Path $stage 'tree'
[void][IO.Directory]::CreateDirectory($release)
try {
    git -C $PSScriptRoot archive --format=zip --prefix=Aorta/ --output=$source HEAD
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not archive HEAD.'
    }
    Expand-Archive -LiteralPath $source -DestinationPath $tree
    foreach ($name in 'Upgrade.ps1','Install-User.ps1','native/update.blood','LICENSE','README.md') {
        if (!(Test-Path -LiteralPath "$tree/Aorta/$name")) { throw "Missing release input $name" }
    }
    $bin = Join-Path $tree 'Aorta/bin'
    [void][IO.Directory]::CreateDirectory($bin)
    $binary = Join-Path $release 'aorta-windows-x64.exe'
    [IO.File]::Copy($exe, $binary)
    [IO.File]::Copy($binary, (Join-Path $bin 'aorta.exe'))

    $zip = Join-Path $release 'Aorta-windows-x64.zip'
    [IO.Compression.ZipFile]::CreateFromDirectory($tree, $zip)
    $manifest = Join-Path $release 'aorta-update.json'
    $binaryHash = (Get-FileHash -LiteralPath $binary -Algorithm SHA256).Hash
    [ordered]@{
        version = $version
        blood = '0.0.29'
        sha256 = $binaryHash.ToLowerInvariant()
        channel = $channel
    } | ConvertTo-Json | Set-Content -LiteralPath $manifest -Encoding ascii

    # Existing Artery installations request these two asset names during updates.
    $legacyBinary = Join-Path $release 'artery-windows-x64.exe'
    $legacyManifest = Join-Path $release 'artery-update.json'
    [IO.File]::Copy($binary, $legacyBinary)
    [IO.File]::Copy($manifest, $legacyManifest)

    # The published v0.1 bootstrap instructions extract Artery/Upgrade.ps1.
    $legacyZip = Join-Path $release 'Artery-windows-x64.zip'
    [IO.Directory]::Move((Join-Path $tree 'Aorta'), (Join-Path $tree 'Artery'))
    [IO.Compression.ZipFile]::CreateFromDirectory($tree, $legacyZip)
    $artifacts = @($zip, $binary, $manifest, $legacyBinary, $legacyManifest, $legacyZip)
    foreach ($name in 'Aorta-Logo.zip', 'Aorta-Icon.zip') {
        $archive = Join-Path $dist $name
        if (Test-Path -LiteralPath $archive -PathType Leaf) {
            $target = Join-Path $release $name
            [IO.File]::Copy($archive, $target)
            $artifacts += $target
        }
    }

    $checksums = foreach ($file in $artifacts) {
        $hash = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
        "$($hash.ToUpperInvariant())  $([IO.Path]::GetFileName($file))"
    }
    $checksums | Set-Content -LiteralPath (Join-Path $release 'SHA256SUMS.txt') -Encoding ascii
    [IO.Directory]::Move($release, $destination)
    Write-Output "Packaged dist/v$version"
} finally {
    Remove-Item -LiteralPath $stage -Recurse -Force
}
