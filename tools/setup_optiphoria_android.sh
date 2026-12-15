#!/usr/bin/env bash
set -euo pipefail
sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/android-sdk}}"
manager="$sdk/cmdline-tools/latest/bin/sdkmanager"
if [[ ! -x "$manager" ]]; then
  temp=$(mktemp -d)
  curl -fL --retry 4 https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip -o "$temp/tools.zip"
  unzip -q "$temp/tools.zip" -d "$temp"
  mkdir -p "$sdk/cmdline-tools"
  mv "$temp/cmdline-tools" "$sdk/cmdline-tools/latest"
  rm -rf "$temp"
fi
set +o pipefail
yes | "$manager" --sdk_root="$sdk" --licenses >/dev/null
set -o pipefail
"$manager" --sdk_root="$sdk" 'platform-tools' 'build-tools;36.0.0' 'platforms;android-36' 'ndk;28.1.13356709'
ndk="$sdk/ndk/28.1.13356709"
tc="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin"
printf 'ANDROID_HOME=%s\nANDROID_SDK_ROOT=%s\nANDROID_NDK_HOME=%s\n' "$sdk" "$sdk" "$ndk" >> "$GITHUB_ENV"
for spec in 'AARCH64_LINUX_ANDROID aarch64_linux_android aarch64-linux-android26' 'ARMV7_LINUX_ANDROIDEABI armv7_linux_androideabi armv7a-linux-androideabi26'; do
 read -r upper lower target <<< "$spec"
 printf 'CARGO_TARGET_%s_LINKER=%s/%s-clang\nCC_%s=%s/%s-clang\nAR_%s=%s/llvm-ar\n' "$upper" "$tc" "$target" "$lower" "$tc" "$target" "$lower" "$tc" >> "$GITHUB_ENV"
done
printf '%s\n' "$tc" "$sdk/platform-tools" >> "$GITHUB_PATH"
