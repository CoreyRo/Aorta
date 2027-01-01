#!/usr/bin/env bash
# Install from a local build or a verified Linux release extracted by the user.
set -euo pipefail
umask 077

die() { echo "Aorta: $*" >&2; exit 1; }
regular() {
    [[ -f $1 && ! -L $1 && -O $1 && $(stat -c %h -- "$1") == 1 ]] ||
        die "Expected a private regular file at $1"
}
digest() {
    local line
    line=$(sha256sum < "$1")
    echo "${line%% *}"
}
probe() {
    local version
    version=$(timeout 15 "$1" version) || return 1
    [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-nightly\.[0-9]{8})?$ ]] || return 1
    timeout 60 "$1" doctor | python3 -I -c '
import json, re, sys
try:
    report = json.load(sys.stdin)
except ValueError:
    sys.exit(1)
if not isinstance(report, dict) or report.get("ok") is not True:
    sys.exit(1)
version = report.get("version")
if not isinstance(version, str) or not re.fullmatch(r"blood [0-9]+\.[0-9]+\.[0-9]+(?: [^\r\n]+)?", version):
    sys.exit(1)
# The digest-checked backup enforces its own compiler pin in doctor.
if sys.argv[1] != "rollback" and version.split()[1] != "0.0.30":
    sys.exit(1)
' "$mode"
}

case "${1:-}" in
    '') mode=install ;;
    --update) mode=update ;;
    --rollback) mode=rollback ;;
    *) die 'Use install.sh, update.sh or update.sh --rollback.' ;;
esac
(( $# <= 1 )) || die 'Unexpected arguments.'
(( EUID != 0 )) || die 'Run as your own user.'
[[ ${HOME:-} == /* && $HOME != / && -d $HOME && -O $HOME ]] || die 'Expected your absolute home directory.'
directory=$HOME/.local/bin
[[ $(realpath -m -- "$directory") == "$directory" ]] || die "Linked or noncanonical path: $directory"
mkdir -p -- "$directory"
for dir in "$HOME" "$HOME/.local" "$directory"; do
    [[ -O $dir && ! -L $dir && $(stat -c %a -- "$dir") != *[2367]? && $(stat -c %a -- "$dir") != *[2367] ]] ||
        die "Expected a user-owned directory without group or public write access: $dir"
done
exec 9<"$directory"
flock -n 9 || die 'Another installation is in progress.'
command -v python3 >/dev/null || die 'Install Python 3 to validate doctor output.'
target=$directory/aorta
backup=$target.previous
transaction=$directory/.aorta.transaction
for file in "$target" "$backup" "$backup.sha256"; do
    if [[ -e $file || -L $file ]]; then regular "$file"; fi
done

stage=$(mktemp -d -- "$directory/.aorta.XXXXXXXX")
# Keep a complete snapshot outside the disposable stage until both the new
# executable and its rollback pair have been checked and synced. Recovery is
# repeatable even if a second interruption occurs halfway through restoring.
recover() {
    local name
    [[ -d $transaction && ! -L $transaction && -O $transaction ]] ||
        die "Unsafe recovery directory: $transaction"
    regular "$transaction/SHA256SUMS"
    (cd "$transaction" && sha256sum --check --status SHA256SUMS) ||
        die "Corrupt recovery snapshot: $transaction"
    for name in aorta aorta.previous aorta.previous.sha256; do
        if [[ -e $transaction/$name ]]; then
            regular "$transaction/$name"
            cp -p -- "$transaction/$name" "$stage/restore"
            mv -T -- "$stage/restore" "$directory/$name"
        else
            regular "$transaction/$name.absent"
            rm -f -- "$directory/$name"
        fi
    done
    sync -f "$directory"
    mv -T -- "$transaction" "$stage/recovered"
    sync -f "$directory"
}
cleanup() {
    trap - EXIT
    if [[ -d $transaction ]]; then recover; fi
    rm -rf -- "$stage"
}
trap 'rm -rf -- "$stage"' EXIT
if [[ -e $transaction || -L $transaction ]]; then
    recover
    echo 'Recovered the installation interrupted during the previous operation.'
fi
if [[ $mode == rollback ]]; then
    regular "$backup"
    regular "$backup.sha256"
    source_file=$backup
    expected=$(<"$backup.sha256")
else
    root=$(cd -P -- "$(dirname -- "$0")" && pwd)
    [[ ! -L $root/bin ]] || die 'Linked bin directory.'
    source_file=$root/bin/aorta
    regular "$source_file"
    if [[ -e $source_file.sha256 || -L $source_file.sha256 ]]; then
        regular "$source_file.sha256"
        expected=$(<"$source_file.sha256")
    elif [[ $mode == install && -f $root/native/update.blood ]]; then
        # A source build has no published digest.
        expected=$(digest "$source_file")
    else
        die 'Expected bin/aorta.sha256 in the extracted Linux release.'
    fi
fi
install -m 700 -- "$source_file" "$stage/aorta"
[[ $expected =~ ^[[:xdigit:]]{64}$ && $(digest "$stage/aorta") == "${expected,,}" ]] ||
    die 'SHA-256 verification failed.'
if [[ $mode == install ]]; then
    if [[ -e $target ]]; then
        [[ $(digest "$target") == "${expected,,}" ]] || die "Use update.sh to replace $target."
        probe "$target" || die 'Existing installation failed its health check.'
        echo "Already installed at $target"
        exit 0
    fi
else
    regular "$target"
    if [[ $(digest "$target") == "${expected,,}" ]]; then
        probe "$target" || die 'Existing installation failed its health check.'
        echo "Already current at $target"
        exit 0
    fi
fi
probe "$stage/aorta" || die 'Candidate health check failed. Set BLOOD_BIN to the compiler required by the candidate.'
mkdir "$stage/snapshot"
for file in "$target" "$backup" "$backup.sha256"; do
    if [[ -e $file ]]; then
        cp -p -- "$file" "$stage/snapshot/"
    else
        touch "$stage/snapshot/${file##*/}.absent"
    fi
done
(cd "$stage/snapshot" && sha256sum -- * > SHA256SUMS)
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
mv -T -- "$stage/snapshot" "$transaction"
sync -f "$directory"
mv -T -- "$stage/aorta" "$target"
probe "$target" || die 'Installed health check failed. Restoring the previous state.'
if [[ $mode != install ]]; then
    install -m 700 -- "$transaction/aorta" "$stage/old"
    digest "$stage/old" > "$stage/old.sha256"
    mv -T -- "$stage/old" "$backup"
    mv -T -- "$stage/old.sha256" "$backup.sha256"
fi
sync -f "$directory"
mv -T -- "$transaction" "$stage/committed"
sync -f "$directory"
echo "Installed $target"
