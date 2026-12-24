#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
clang -fPIC -O2 -fno-stack-protector -fvisibility=hidden -Wall -Wextra -Werror -shared -Wl,-rpath,'$ORIGIN' -Lbin/linux -o bin/linux/libdelirium_studio.so bridge/bridge.c -l:libdelirium_room.so -ldl
