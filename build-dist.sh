#!/usr/bin/env bash
# Build the portable NeuroTop tarball (Linux/macOS) and zip (Windows) + checksum manifest.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

VERSION="$(sed -n 's/^VERSION: str = "\(.*\)"/\1/p' neurotop.py | head -1)"
if [ -z "$VERSION" ]; then
	echo "ERROR: could not read VERSION from neurotop.py" >&2
	exit 1
fi

SHIPPED=(neurotop.py install.sh README.md build-dist.sh)
WHEELS=(wheels/*.whl)
WIN_SHIPPED=(neurotop.py install.ps1 README.md build-dist.sh)
WIN_WHEELS=(wheels-win/*.whl)

echo "==> NeuroTop version $VERSION"

rm -rf dist
mkdir -p dist

# Manifest covers every shipped file (not the manifest itself, not dist/).
md5sum "${SHIPPED[@]}" "${WHEELS[@]}" > MANIFEST.md5
echo "==> Wrote MANIFEST.md5 ($(wc -l < MANIFEST.md5) files)"

TARBALL="dist/neurotop-portable-$VERSION.tar.gz"
tar -czf "$TARBALL" "${SHIPPED[@]}" "${WHEELS[@]}" MANIFEST.md5
echo "==> Wrote $TARBALL ($(du -h "$TARBALL" | cut -f1))"

WINZIP="dist/neurotop-windows-$VERSION.zip"
# zip needs the Windows line endings for the PowerShell script to read cleanly
rm -rf dist/_win && mkdir -p dist/_win/wheels-win
cp "${WIN_SHIPPED[@]}" dist/_win/
cp "${WIN_WHEELS[@]}" dist/_win/wheels-win/
sed -i 's/$/\r/' dist/_win/install.ps1
( cd dist/_win && zip -q -r "../${WINZIP##*/}" . )
echo "==> Wrote $WINZIP ($(du -h "$WINZIP" | cut -f1))"

cat <<EOF

Linux / macOS: copy $TARBALL, unpack, then
    md5sum -c MANIFEST.md5
    ./install.sh            # or: ./install.sh --offline

Windows: copy $WINZIP, unpack, then in PowerShell
    powershell -ExecutionPolicy Bypass -File install.ps1
EOF
