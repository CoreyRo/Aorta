# Aorta source scan

Blood Scanner 0.20.2 scored Aorta **95/100 (A)** with a clear gate and high confidence. The scan used the default profile and ruleset 2.9.0 on the source archive of [commit 9d713706](https://github.com/CoreyRo/Aorta/commit/9d71370671eb05fa92eab231b96f094dba368245).

The scanner completed all required checks. It inspected 229 of 230 files and skipped the binary logo. All seven findings were medium severity. Six concern process execution. The seventh flags the BLAKE3 fingerprints used to compare project copies of the Blood skill with the files bundled with the selected compiler. The scan found zero critical, high, low or informational issues. The credential-file check passed. See [Aorta’s security policy](../SECURITY.md) for details about the processes the harness starts.

## Repeat the scan

From an Aorta checkout on Linux x86-64 with GitHub CLI installed, run the following commands. The checksum comes from the [pinned scanner action](https://github.com/hashgraph-online/blood-scanner/blob/a2c68f07bcdee331dccb0f0f775c4a44af667569/scanner-release.json).

~~~bash
set -euo pipefail
work=$(mktemp -d)
mkdir "$work/source"
git archive 9d71370671eb05fa92eab231b96f094dba368245 | tar -xf - -C "$work/source"
cd "$work"
gh release download v0.20.2 --repo hashgraph-online/blood-scanner \
  --pattern blood-scanner-linux-x86_64 --output blood-scanner
echo '4ed9dc6b03c88496964c24e12078ae9400be73bc483f4da3c7c0b6dd24a9aa89  blood-scanner' | sha256sum -c -
chmod +x blood-scanner
./blood-scanner scan ./source --profile default --min-score 90 --fail-on-severity high --format json > report.json
~~~

The measured tree digest was `sha256:ce0da0e792038e424a943cf0744f15b97301252ba21edfe8bd4406baf4f5465f`. The [GitHub Actions workflow](../.github/workflows/blood-scan.yml) also requests the signed known-problems feed. Its advisory results appear separately in the job summary.
