#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
NDK="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}"
test -d "$NDK"
TOOLCHAIN="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
CC="$TOOLCHAIN/armv7a-linux-androideabi26-clang"
"$CC" -fPIC -O2 -fno-stack-protector -fvisibility=hidden -ffreestanding -Wall -Wextra -Werror -shared -Wl,-soname,libdelirium_studio.so -Wl,--no-as-needed -Wl,--no-undefined -Lbin -o bin/libdelirium_studio.so bridge/bridge.c -l:libdelirium_room.so -ldl -lm
"$TOOLCHAIN/llvm-strip" --strip-debug bin/libdelirium_studio.so
