#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
clang --target=aarch64-linux-android26 -fPIC -O2 -fno-stack-protector -fvisibility=hidden -ffreestanding -Wall -Wextra -Werror -shared -nostdlib -fuse-ld=lld -Wl,-soname,libdelirium_studio.so -Wl,-rpath,'$ORIGIN' -Wl,--no-as-needed -Wl,--allow-shlib-undefined -Lbin -o bin/libdelirium_studio.so bridge/bridge.c -l:libdelirium_room.so
