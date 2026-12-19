#!/usr/bin/env bash
# Runs every GdUnit4 test headless. Usage: tools/run_tests.sh [-a res://tests/test_x.gd]
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GODOT_BIN:?Set GODOT_BIN to your Godot 4.8 executable}"
"$GODOT_BIN" --headless --import >/dev/null 2>&1 || true
if [ $# -eq 0 ]; then set -- -a res://tests; fi
exec bash addons/gdUnit4/runtest.sh --godot_binary "$GODOT_BIN" --headless --ignoreHeadlessMode "$@"
