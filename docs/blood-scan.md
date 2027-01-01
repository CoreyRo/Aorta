# Aorta source scan

Blood Scanner 0.19.0 scored Aorta **97/100 (A)** with a clear gate and high confidence. The scan used the default profile and ruleset 2.9.0 on the source archive of [commit fdbc0dd0](https://github.com/CoreyRo/Aorta/commit/fdbc0dd09839d1e1da71530c90aa8986923d215f).

The scanner completed all required checks. It inspected 211 of 212 files and skipped the binary logo. All five findings were medium severity and concerned process execution. The scan found zero critical, high, low or informational issues. The credential-file check passed. See [Aorta’s security policy](../SECURITY.md) for details about the processes the harness starts.

## Repeat the scan

From an Aorta checkout on Linux x86-64 with GitHub CLI installed, run the following commands. The checksum comes from the [pinned scanner action](https://github.com/hashgraph-online/blood-scanner/blob/acb19c7117d923c457df0bb40585e21babcf24e8/scanner-release.json).

~~~bash
set -euo pipefail
work=$(mktemp -d)
mkdir "$work/source"
git archive fdbc0dd09839d1e1da71530c90aa8986923d215f | tar -xf - -C "$work/source"
cd "$work"
gh release download v0.19.0 --repo hashgraph-online/blood-scanner \
  --pattern blood-scanner-linux-x86_64 --output blood-scanner
echo 'd9bc2eb4d8fe52df0425fff0ac9dee65c7c9a5022612ac961c61a0935d8ef31e  blood-scanner' | sha256sum -c -
chmod +x blood-scanner
./blood-scanner scan ./source --profile default --min-score 90 --fail-on-severity high --format json > report.json
~~~

The measured tree digest was `sha256:aadd4686462becc2aad03be85458ed352a2c1aa434deaf5cc057406d4211f031`. The [GitHub Actions workflow](../.github/workflows/blood-scan.yml) also requests the signed known-problems feed. Its advisory results appear separately in the job summary.
