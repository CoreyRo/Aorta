#!/usr/bin/env bash
# Package an already built Linux executable. Publish only the completed directory.
set -euo pipefail
cd -P -- "$(dirname -- "$0")"
die() { echo "Aorta: $*" >&2; exit 1; }
[[ -f bin/aorta && -x bin/aorta && ! -L bin && ! -L bin/aorta ]] || die 'Run ./build.sh first.'
[[ ! -L dist ]] || die 'Linked dist directory.'
version=$(bin/aorta version)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-nightly\.[0-9]{8})?$ ]] || die 'Invalid release version.'
grep -Fxq "priv const AORTA_VERSION: str = \"$version\"" native/update.blood ||
    die 'Rebuild for the version in native/update.blood.'
destination=dist/v$version
[[ ! -e $destination && ! -L $destination ]] || die "$destination already exists."
mkdir -p dist
stage=$(mktemp -d dist/.linux.XXXXXXXX)
trap 'rm -rf -- "$stage"' EXIT
mkdir -p "$stage/Aorta/bin" "$stage/release"
install -m 755 bin/aorta "$stage/Aorta/bin/aorta"
install -m 755 install.sh update.sh "$stage/Aorta/"
install -m 644 README.md LICENSE "$stage/Aorta/"
(
    cd "$stage"
    cp Aorta/bin/aorta release/aorta-linux-x64
    sha256sum < Aorta/bin/aorta | cut -d ' ' -f 1 > Aorta/bin/aorta.sha256
    tar -czf release/Aorta-linux-x64.tar.gz Aorta
    cd release
    sha256sum Aorta-linux-x64.tar.gz aorta-linux-x64 > SHA256SUMS-linux.txt
)
mv -T -- "$stage/release" "$destination"
echo "Packaged $destination"
