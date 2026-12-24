#!/usr/bin/env bash
# Build the real Skate Session C ABI for the Linux x86-64 Godot export.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$(cd "${1:?Path to complete matching Delirium Rust workspace}" && pwd)
DEST=$(realpath -m "${2:-$HERE/out/linux-x86_64}")
if [[ $(uname -s) != Linux || $(uname -m) != x86_64 ]]; then
  echo 'This script requires a Linux x86-64 build host.' >&2; exit 1
fi
for crate in skate-core skate-host skate-data; do test -f "$SRC/crates/$crate/Cargo.toml"; done
mkdir -p "$SRC/crates/godot-skate/src" "$DEST"
cp "$HERE/Cargo.toml" "$SRC/crates/godot-skate/"
cp "$HERE/src/lib.rs" "$SRC/crates/godot-skate/src/"
cp "$SRC/crates/delirium-room/src/skate_rails.rs" "$SRC/crates/godot-skate/src/skate_rails.rs"
python3 - "$SRC/Cargo.toml" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text();member='"crates/godot-skate"'
if member not in s:
 at=s.index('[',s.index('members ='));s=s[:at+1]+member+', '+s[at+1:];p.write_text(s)
PY
cd "$SRC"
cargo build --release --package godot-skate --target x86_64-unknown-linux-gnu
TARGET=${CARGO_TARGET_DIR:-$SRC/target}
LIB="$TARGET/x86_64-unknown-linux-gnu/release/libdelirium_skate.so"
readelf -h "$LIB" | grep -q 'Advanced Micro Devices X86-64'
for symbol in skate_abi skate_open skate_poll skate_step skate_mount skate_info skate_close skate_net_tick; do
  nm -D --defined-only "$LIB" | grep -w "$symbol" >/dev/null
done
install -m755 "$LIB" "$DEST/libdelirium_skate.so"
printf 'Built %s\n' "$DEST/libdelirium_skate.so"
