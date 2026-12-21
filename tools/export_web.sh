#!/usr/bin/env bash
# Builds the web version and zips it for itch.io. Usage: tools/export_web.sh
# Writes build/web/ and build/gelemon-web.zip (index.html at the zip root).
# Needs the Godot 4.8 web export template (Editor, Manage Export Templates).
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GODOT_BIN:?Set GODOT_BIN to your Godot 4.8 executable}"
rm -rf build/web build/gelemon-web.zip
mkdir -p build/web
"$GODOT_BIN" --headless --import >/dev/null 2>&1 || true
if ! "$GODOT_BIN" --headless --path . --export-release "Web" build/web/index.html; then
	echo "Export failed. Are the Godot 4.8 web export templates installed?" >&2
	exit 1
fi
if [ ! -f build/web/index.html ]; then
	echo "Export failed: build/web/index.html is missing." >&2
	exit 1
fi
if command -v zip >/dev/null 2>&1; then
	(cd build/web && zip -q -r ../gelemon-web.zip .)
else
	PY="$(command -v python3 || command -v python)" || { echo "Need zip or python to make the zip." >&2; exit 1; }
	"$PY" -I -c '
import os, sys, zipfile
src, out = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
	for name in sorted(os.listdir(src)):
		z.write(os.path.join(src, name), name)
' build/web build/gelemon-web.zip
fi
echo "Done: build/gelemon-web.zip"
