#!/usr/bin/env bash
# Exercise the public Linux scripts without a compiler, network, or real profile.
set -euo pipefail
cd -P -- "$(dirname -- "$0")"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/test user"
mkdir -p "$HOME" "$work/source/bin" "$work/source/native"
echo 'keep me' > "$HOME/.profile"
cp install.sh update.sh release.sh LICENSE README.md "$work/source/"
cd "$work/source"

reject() {
    if "$@" > "$work/output" 2>&1; then
        echo "Unexpected success: $*" >&2
        exit 1
    fi
}
package() {
    local release=dist/v$1
    echo "priv const AORTA_VERSION: str = \"$1\"" > native/update.blood
    cat > bin/aorta <<'SCRIPT'
#!/usr/bin/env bash
case "$1" in
    version) echo VERSION ;;
    doctor)
        if [[ ${FAIL_INSTALLED:-} == yes && $0 == "$HOME/.local/bin/aorta" ]]; then exit 1; fi
        if [[ ${INTERRUPT_PROBE:-} == yes && $0 == "$HOME/.local/bin/aorta" ]]; then
            kill -TERM "$INSTALLER_PID"
        fi
        if [[ -n ${DOCTOR_OUTPUT:-} ]]; then echo "$DOCTOR_OUTPUT"; exit 0; fi
        if [[ VERSION == 0.3.1 ]]; then
            [[ ${BLOOD_BIN:-} == "$HOME/blood-0.0.29" ]] || exit 1
            echo '{"ok":true,"version":"blood 0.0.29 (previous compiler)"}'
        else
            echo '{"ok":true,"version":"blood 0.0.30"}'
        fi ;;
    *) exit 1 ;;
esac
SCRIPT
    sed -i "s/VERSION/$1/" bin/aorta
    chmod +x bin/aorta
    bash release.sh
    (cd "$release" && sha256sum -c SHA256SUMS-linux.txt)
    tar -xzf "$release/Aorta-linux-x64.tar.gz" -C "$release"
    cmp bin/aorta "$release/Aorta/bin/aorta"
}

target=$HOME/.local/bin/aorta
package 1.0.0
reject bash release.sh
mkdir "$work/other"
ln -s "$work/other" "$HOME/.local"
reject bash install.sh
[[ ! -e $work/other/bin ]]
unlink "$HOME/.local"
mv dist/v1.0.0/Aorta/bin/aorta.sha256 "$work/digest"
reject bash dist/v1.0.0/Aorta/install.sh
mv "$work/digest" dist/v1.0.0/Aorta/bin/aorta.sha256
bash install.sh
cmp bin/aorta "$target"
bash dist/v1.0.0/Aorta/install.sh
package 1.0.1
next=dist/v1.0.1/Aorta
reject bash "$next/install.sh"
reject bash update.sh
reject bash "$next/update.sh" --rollback
echo '# corrupt' >> "$next/bin/aorta"
reject bash "$next/update.sh"
cp bin/aorta "$next/bin/aorta"
ln -s "$HOME/.profile" "$target.previous"
reject bash "$next/update.sh"
unlink "$target.previous"
for report in '{"ok":true,' '{"ok":true}' '{"ok":false,"version":"blood 0.0.30"}' '{"ok":true,"version":"blood 0.0.29"}' \
              '{"ok":true,"version":"blood 0.0.300"}' '{"ok":true,"version":"blood 0.0.30"} extra'; do
    reject env DOCTOR_OUTPUT="$report" bash "$next/update.sh"
    cmp "$target" dist/v1.0.0/aorta-linux-x64
done
reject env INTERRUPT_PROBE=yes bash -c 'export INSTALLER_PID=$$; exec bash "$1" --update' _ "$next/install.sh"
cmp "$target" dist/v1.0.0/aorta-linux-x64
[[ ! -e $target.previous && ! -e $HOME/.local/bin/.aorta.transaction ]]
reject env FAIL_INSTALLED=yes bash "$next/update.sh"
cmp "$target" dist/v1.0.0/aorta-linux-x64
[[ ! -e $target.previous ]]
bash "$next/update.sh"
bash "$next/update.sh"
cmp "$target" bin/aorta
cmp "$target.previous" dist/v1.0.0/aorta-linux-x64
# Simulate a hard kill between publishing the backup and its digest. The next
# invocation must recover the entire old state before comparing target hashes.
mkdir "$work/tools"
cat > "$work/tools/mv" <<'SCRIPT'
#!/usr/bin/env bash
/usr/bin/mv "$@" || exit 1
if [[ ${!#} == "$HOME/.local/bin/aorta.previous" ]]; then kill -KILL "$PPID"; fi
SCRIPT
chmod +x "$work/tools/mv"
reject env PATH="$work/tools:$PATH" bash "$next/update.sh" --rollback
[[ -d $HOME/.local/bin/.aorta.transaction ]]
bash "$next/update.sh"
cmp "$target" bin/aorta
cmp "$target.previous" dist/v1.0.0/aorta-linux-x64
digest_value=$(sha256sum < "$target.previous")
[[ ${digest_value%% *} == "$(<"$target.previous.sha256")" ]]
[[ ! -e $HOME/.local/bin/.aorta.transaction ]]
echo '# corrupt' >> "$target.previous"
reject bash "$next/update.sh" --rollback
cmp "$target" bin/aorta
cp dist/v1.0.0/aorta-linux-x64 "$target.previous"
bash "$next/update.sh" --rollback
cmp "$target" dist/v1.0.0/aorta-linux-x64
cmp "$target.previous" bin/aorta
# Older backups need the compiler they were built against. The new installer
# must still reject an old compiler on an ordinary install or update.
package 0.3.1
legacy=dist/v0.3.1/Aorta
reject env BLOOD_BIN="$HOME/blood-0.0.29" bash "$legacy/update.sh"
install -m 700 "$legacy/bin/aorta" "$target"
package 0.3.2
current=dist/v0.3.2/Aorta
bash "$current/update.sh"
reject env BLOOD_BIN="$HOME/blood-0.0.30" bash "$current/update.sh" --rollback
reject env DOCTOR_OUTPUT='{"ok":true,"version":"blood 0.0.29"' bash "$current/update.sh" --rollback
cmp "$target" bin/aorta
BLOOD_BIN="$HOME/blood-0.0.29" bash "$current/update.sh" --rollback
cmp "$target" "$legacy/bin/aorta"
cmp "$target.previous" bin/aorta
[[ $(<"$HOME/.profile") == 'keep me' && ! -e $HOME/.bashrc ]]
echo 'Linux package, install, update and rollback tests passed.'
