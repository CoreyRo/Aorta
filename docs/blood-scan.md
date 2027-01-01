# Aorta source scan

Blood Scanner 0.20.2 scored Aorta **97/100 (A)** with a clear gate and high confidence. The scan used the default profile and ruleset 2.9.0 on the source archive of [commit 0f842b2f](https://github.com/CoreyRo/Aorta/commit/0f842b2f074a58f7c35d4e01cb8fe2b11602a3a3).

The scanner completed all required checks. It inspected 224 of 225 files and skipped the binary logo. All six findings were medium severity and concerned process execution. The scan found zero critical, high, low or informational issues. The credential-file check passed. See [Aorta’s security policy](../SECURITY.md) for details about the processes the harness starts.

## Repeat the scan

From an Aorta checkout on Linux x86-64 with GitHub CLI installed, run the following commands. The checksum comes from the [pinned scanner action](https://github.com/hashgraph-online/blood-scanner/blob/a2c68f07bcdee331dccb0f0f775c4a44af667569/scanner-release.json).

~~~bash
set -euo pipefail
work=$(mktemp -d)
mkdir "$work/source"
git archive 0f842b2f074a58f7c35d4e01cb8fe2b11602a3a3 | tar -xf - -C "$work/source"
cd "$work"
gh release download v0.20.2 --repo hashgraph-online/blood-scanner \
  --pattern blood-scanner-linux-x86_64 --output blood-scanner
echo '4ed9dc6b03c88496964c24e12078ae9400be73bc483f4da3c7c0b6dd24a9aa89  blood-scanner' | sha256sum -c -
chmod +x blood-scanner
./blood-scanner scan ./source --profile default --min-score 90 --fail-on-severity high --format json > report.json
~~~

The measured tree digest was `sha256:736ceb2426f363e807e27bc48b9ae846cbe0c97f725b9e6bdc10741f20cb1f63`. The [GitHub Actions workflow](../.github/workflows/blood-scan.yml) also requests the signed known-problems feed. Its advisory results appear separately in the job summary.
