[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$exe = Join-Path $PSScriptRoot 'bin/artery.exe'
if (![IO.File]::Exists($exe)) {
    throw 'Run Build.ps1 before packaging Artery.'
}

$changes = git -C $PSScriptRoot status --porcelain
if ($LASTEXITCODE -ne 0 -or $changes) { throw 'Commit the release inputs before packaging.' }
$version = & $exe version
if ($LASTEXITCODE -ne 0 -or $version -isnot [string] -or
    $version -cnotmatch '^[0-9]+\.[0-9]+\.[0-9]+(-nightly\.[0-9]{8})?$') {
    throw 'Expected artery version to return a stable or nightly version.'
}
$channel = if ($version.Contains('-nightly.')) { 'nightly' } else { 'stable' }
if (!(Select-String -LiteralPath "$PSScriptRoot/native/update.blood" -SimpleMatch ('priv const ARTERY_VERSION: str = "' + $version + '"') -Quiet)) {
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
    git -C $PSScriptRoot archive --format=zip --prefix=Artery/ --output=$source HEAD
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not archive HEAD.'
    }
    Expand-Archive -LiteralPath $source -DestinationPath $tree
    foreach ($name in 'Upgrade.ps1','Install-User.ps1','native/update.blood','LICENSE','README.md') {
        if (!(Test-Path -LiteralPath "$tree/Artery/$name")) { throw "Missing release input $name" }
    }
    $bin = Join-Path $tree 'Artery/bin'
    [void][IO.Directory]::CreateDirectory($bin)
    $binary = Join-Path $release 'artery-windows-x64.exe'
    [IO.File]::Copy($exe, $binary)
    [IO.File]::Copy($binary, (Join-Path $bin 'artery.exe'))

    $zip = Join-Path $release 'Artery-windows-x64.zip'
    [IO.Compression.ZipFile]::CreateFromDirectory($tree, $zip)
    $manifest = Join-Path $release 'artery-update.json'
    $binaryHash = (Get-FileHash -LiteralPath $binary -Algorithm SHA256).Hash
    [ordered]@{
        version = $version
        blood = '0.0.28'
        sha256 = $binaryHash.ToLowerInvariant()
        channel = $channel
    } | ConvertTo-Json | Set-Content -LiteralPath $manifest -Encoding ascii

    $checksums = foreach ($file in $zip, $binary, $manifest) {
        $hash = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
        "$($hash.ToUpperInvariant())  $([IO.Path]::GetFileName($file))"
    }
    $checksums | Set-Content -LiteralPath (Join-Path $release 'SHA256SUMS.txt') -Encoding ascii
    [IO.Directory]::Move($release, $destination)
    Write-Output "Packaged dist/v$version"
} finally {
    Remove-Item -LiteralPath $stage -Recurse -Force
}
