#!/usr/bin/env bash
# Place skate_native inside your Delirium source repo, or supply its path.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$(cd "${1:?Path to complete Delirium Rust workspace}" && pwd)
DEST=$(realpath -m "${2:-$HERE/out}")
for f in skate-core skate-host skate-data; do test -f "$SRC/crates/$f/Cargo.toml"; done
mkdir -p "$SRC/crates/godot-skate/src" "$DEST"
cp "$HERE/Cargo.toml" "$SRC/crates/godot-skate/"
cp "$HERE/src/lib.rs" "$SRC/crates/godot-skate/src/"
cp "$SRC/crates/delirium-room/src/skate_rails.rs" "$SRC/crates/godot-skate/src/skate_rails.rs"
python3 - "$SRC/Cargo.toml" <<'PY'
import sys,pathlib
p=pathlib.Path(sys.argv[1]);s=p.read_text();a='"crates/godot-skate"'
if a not in s:
 i=s.index('[',s.index('members ='));s=s[:i+1]+a+', '+s[i+1:];p.write_text(s)
PY
cd "$SRC"
cargo ndk -t arm64-v8a -p 26 -o "$DEST" build --release -p godot-skate
test -f "$DEST/arm64-v8a/libdelirium_skate.so"
printf '\nNative library: %s\n' "$DEST/arm64-v8a/libdelirium_skate.so"
