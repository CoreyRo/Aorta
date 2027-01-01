#!/usr/bin/env bash
# Run as a regular user on Linux x64. Like release.sh, requires a fresh dist/v<version>.
set -euo pipefail
cd -P -- "$(dirname -- "$0")"
repo=$PWD
BLOOD_BIN=${BLOOD_BIN:-$(command -v blood)}
export BLOOD_BIN
export BLOOD_TOOLCHAIN=local BLOOD_TOOLCHAIN_AUTO=0 AORTA_NO_UPDATE_CHECK=1

scratch=$(mktemp -d /tmp/aorta-linux.XXXXXXXX)
trap 'rm -rf -- "$scratch"' EXIT
export HOME="$scratch/home"
mkdir -m 700 "$HOME"
export BLOOD_DB="$scratch/native-db"
sh ./build.sh
(
    cd native
    "$BLOOD_BIN" check
    "$BLOOD_BIN" lint
    "$BLOOD_BIN" test
)
bash ./test-install.sh
bash ./release.sh
(
    cd "dist/v$(bin/aorta version)"
    sha256sum --check --strict SHA256SUMS-linux.txt
    cmp aorta-linux-x64 "$repo/bin/aorta"
    tar -xzf Aorta-linux-x64.tar.gz -C "$scratch"
)

# Exercise only the deployed executable, outside the source checkout.
cd "$scratch"
export BLOOD_DB="$scratch/sample-db" BLOOD_NO_VERDICT_CACHE=1
bash Aorta/install.sh
cli=$HOME/.local/bin/aorta
cmp "$cli" "$repo/bin/aorta"
cp -R "$repo/fixtures/sample" sample
python3 -I - "$cli" "$repo/fixtures" <<'PY'
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

cli, fixtures = map(Path, sys.argv[1:])


def probe(*args, status=0, directory="sample"):
    run = subprocess.run([cli, *args], cwd=directory, stdout=subprocess.PIPE,
                         text=True, timeout=240)
    report = json.loads(run.stdout)
    if run.returncode != status or report["ok"] is not (status == 0):
        raise RuntimeError(f"{args} returned {run.returncode}: {report}")
    return report


doctor = probe("doctor", directory=".")
assert doctor["path"] == str(cli) and doctor["executable"] == os.environ["BLOOD_BIN"], doctor
assert doctor["version"].split()[:2] == ["blood", "0.0.30"] and doctor["topics"], doctor
assert probe("ask", "errdefer")["hits"]
assert "record" in probe("context", "sample.record")["signature"]
assert "sample.record" in probe("reuse", "record")["probes"][2]["output"]

shutil.copyfile(fixtures / "type-error.txt", "sample/lib.blood")
invalid = probe("verify", status=1)["stages"][0]
assert invalid["name"] == "check" and "type_mismatch" in " ".join(invalid["diagnostics"]), invalid
shutil.copyfile(fixtures / "wrong-result.txt", "sample/lib.blood")
failed = probe("verify", "record captures elapsed time", status=1)["stages"][-1]
assert failed["name"] == "test" and failed["counts"]["failed"] == 1, failed
shutil.copyfile(fixtures / "sample/lib.blood", "sample/lib.blood")
stages = probe("finish")["stages"]
assert [stage["name"] for stage in stages] == ["check", "lint", "test"], stages
assert stages[-1]["counts"]["executed"] == 2, stages
print("Installed Linux doctor, guides and sample package checks passed")
PY
python3 -I "$repo/test-providers.py" "$cli"
