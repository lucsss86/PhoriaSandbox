#!/usr/bin/env bash
# Runs real Godot import and script parsing; no substitute parser claims.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
  echo 'Godot 4.4 or newer is required; set GODOT_BIN to its executable.' >&2
  exit 127
fi
log=$(mktemp)
trap 'rm -f "$log"' EXIT
# Import scripts so Godot resolves class names and preload dependencies.
"$GODOT_BIN" --headless --editor --path . --import --quit 2>&1 | tee "$log"
if grep -E 'Parse Error:|SCRIPT ERROR:|Failed to load script' "$log"; then exit 1; fi
while IFS= read -r -d '' script; do
  "$GODOT_BIN" --headless --path . --check-only --script "$script" 2>&1 | tee "$log"
  if grep -E 'Parse Error:|SCRIPT ERROR:|Failed to load script' "$log"; then exit 1; fi
done < <(find scripts -name '*.gd' -print0)
"$GODOT_BIN" --headless --path . --script tests/creator_smoke.gd 2>&1 | tee "$log"
if grep -E 'Parse Error:|SCRIPT ERROR:|Failed to load script|Creator smoke FAILED' "$log"; then exit 1; fi
grep -q 'Creator smoke passed' "$log"
