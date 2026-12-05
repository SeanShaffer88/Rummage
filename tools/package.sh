#!/bin/sh
# Builds dist/Rummage-<version>-forever.zip, dist/release.json and dist/SHA256SUMS.txt.
# The -forever suffix and release.json let addon managers (Addons-Forever,
# instawow, LemonUp, ...) pick the WoW Forever build from GitHub Releases.
# Usage: sh tools/package.sh
set -e
cd "$(dirname "$0")/.."
VER="$(sed -n 's/^## Version:[[:space:]]*//p' Rummage/Rummage.toc | head -1 | tr -d '\r')"
[ -n "$VER" ] || { echo "No '## Version:' in Rummage/Rummage.toc" >&2; exit 1; }
IFACE="$(sed -n 's/^## Interface:[[:space:]]*//p' Rummage/Rummage.toc | head -1 | tr -d '\r')"
[ -n "$IFACE" ] || { echo "No '## Interface:' in Rummage/Rummage.toc" >&2; exit 1; }
mkdir -p dist
ZIP="dist/Rummage-$VER-forever.zip"
rm -f "$ZIP"
python3 -I - "$ZIP" "$VER" "$IFACE" <<'PY'
import json, os, sys, zipfile
zip_name, version, interface = sys.argv[1], sys.argv[2], int(sys.argv[3])
with zipfile.ZipFile(zip_name, "w", zipfile.ZIP_DEFLATED) as z:
    for root, dirs, files in os.walk("Rummage"):
        dirs.sort()
        z.write(root)
        for f in sorted(files):
            z.write(os.path.join(root, f))
manifest = {
    "name": "Rummage",
    "version": version,
    "filename": os.path.basename(zip_name),
    "nolib": False,
    "metadata": [{
        "name": "Rummage",
        "version": version,
        "filename": os.path.basename(zip_name),
        "nolib": False,
        "interface": interface,
        "flavor": "forever",
    }],
}
with open("dist/release.json", "w", encoding="utf-8") as f:
    json.dump(manifest, f, indent=2)
    f.write("\n")
PY
( cd dist && sha256sum "Rummage-$VER-forever.zip" > SHA256SUMS.txt && cat SHA256SUMS.txt )
