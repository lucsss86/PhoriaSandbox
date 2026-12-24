#!/usr/bin/env bash
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
PROJECT=$(dirname "$HERE")
bash "$HERE/build_library.sh" "${1:?Path to complete Delirium Rust workspace}" "$HERE/out"
python3 "$HERE/install_library.py" "$HERE/out/arm64-v8a/libdelirium_skate.so" "$PROJECT"
