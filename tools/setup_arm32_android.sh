#!/usr/bin/env bash
set -euo pipefail
sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/android-sdk}}"
mkdir -p "$sdk"
manager="$sdk/cmdline-tools/latest/bin/sdkmanager"
if [[ ! -x "$manager" ]]; then
  tmp=$(mktemp -d)
  curl -fL --retry 4 --retry-all-errors https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip -o "$tmp/tools.zip"
  unzip -q "$tmp/tools.zip" -d "$tmp"
  mkdir -p "$sdk/cmdline-tools"
  rm -rf "$sdk/cmdline-tools/latest"
  mv "$tmp/cmdline-tools" "$sdk/cmdline-tools/latest"
  rm -rf "$tmp"
fi
export ANDROID_HOME="$sdk" ANDROID_SDK_ROOT="$sdk"
# yes can receive SIGPIPE when sdkmanager exits; check sdkmanager's status.
set +o pipefail
yes | "$manager" --sdk_root="$sdk" --licenses >/dev/null
set -o pipefail
"$manager" --sdk_root="$sdk" "$@"
printf 'ANDROID_HOME=%s\nANDROID_SDK_ROOT=%s\n' "$sdk" "$sdk" >> "$GITHUB_ENV"
printf '%s\n' "$sdk/cmdline-tools/latest/bin" "$sdk/platform-tools" >> "$GITHUB_PATH"
if [[ -d "$sdk/ndk/28.1.13356709" ]]; then
  ndk="$sdk/ndk/28.1.13356709"
  tc="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin"
  test -x "$tc/armv7a-linux-androideabi26-clang"
  printf 'ANDROID_NDK_HOME=%s\nCARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_LINKER=%s\nCC_armv7_linux_androideabi=%s\nAR_armv7_linux_androideabi=%s\n' "$ndk" "$tc/armv7a-linux-androideabi26-clang" "$tc/armv7a-linux-androideabi26-clang" "$tc/llvm-ar" >> "$GITHUB_ENV"
  echo "$tc" >> "$GITHUB_PATH"
fi
