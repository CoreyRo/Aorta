#!/bin/sh
set -eu

fail() {
    echo "aorta build: $*" >&2
    exit 1
}

[ "$(uname -s)/$(uname -m)" = Linux/x86_64 ] || fail "expected Linux x86_64"
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
compiler=${BLOOD_BIN-$(command -v blood || true)}
case "$compiler" in
    /*) ;;
    *) fail "set BLOOD_BIN to an absolute path to Blood 0.0.29, or put it on PATH" ;;
esac
[ -f "$compiler" ] && [ -x "$compiler" ] || fail "cannot execute $compiler"
version=$("$compiler" --version)
case "$version" in
    "blood 0.0.29"|"blood 0.0.29 "*) ;;
    *) fail "expected Blood 0.0.29, got $version" ;;
esac

bin=$root/bin
[ ! -L "$bin" ] || fail "refusing linked output directory $bin"
mkdir -p -- "$bin"
[ ! -d "$bin/aorta" ] || fail "$bin/aorta is a directory"
stage=$(mktemp -d -- "$bin/.build-XXXXXXXX")
trap 'rm -f -- "$stage/aorta"; rmdir -- "$stage"' EXIT
trap 'exit 1' HUP INT TERM
cd -- "$root/native"
"$compiler" build -o "$stage/aorta"
[ -f "$stage/aorta" ] && [ -x "$stage/aorta" ] || fail "compiler produced no executable"
mv -fT -- "$stage/aorta" "$bin/aorta"
printf 'Built %s\n' "$bin/aorta"
