#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
bash "$here/check_toolchain.sh"
cd "$here/../.."
sdk="${1:?Pass the SDK/bin/apple output directory from the matching Apple SDK branch}"
sdk="$(cd "$sdk" && pwd)"
out="$PWD/bin/apple"
mkdir -p "$out/ios-device" "$out/ios-simulator" "$out/macos"
min_ios="${IPHONEOS_DEPLOYMENT_TARGET:-15.0}"
for spec in "iphoneos arm64 ios-device" "iphonesimulator arm64 ios-simulator" "iphonesimulator x86_64 ios-simulator"; do
 read -r platform arch kind <<< "$spec"
 suffix=""; [[ "$platform" == iphonesimulator ]] && suffix="-simulator"
 xcrun --sdk "$platform" clang -target "$arch-apple-ios$min_ios$suffix" -isysroot "$(xcrun --sdk "$platform" --show-sdk-path)" -O2 -fPIC -fvisibility=hidden -c bridge/bridge.c -o "$out/$kind/$arch.o"
done
xcrun libtool -static -o "$out/ios-device/libdelirium_studio.a" "$out/ios-device/arm64.o" "$sdk/ios-device/libdelirium_physics.a"
for arch in arm64 x86_64; do
 lipo "$sdk/ios-simulator/libdelirium_physics.a" -thin "$arch" -output "$out/ios-simulator/physics-$arch.a"
 xcrun libtool -static -o "$out/ios-simulator/studio-$arch.a" "$out/ios-simulator/$arch.o" "$out/ios-simulator/physics-$arch.a"
done
lipo -create "$out/ios-simulator/studio-arm64.a" "$out/ios-simulator/studio-x86_64.a" -output "$out/ios-simulator/libdelirium_studio.a"
xcodebuild -create-xcframework -library "$out/ios-device/libdelirium_studio.a" -library "$out/ios-simulator/libdelirium_studio.a" -output "$out/DeliriumStudio.xcframework"
cp "$sdk/macos/libdelirium_room.dylib" "$out/macos/"
for arch in arm64 x86_64; do
 xcrun --sdk macosx clang -arch "$arch" -mmacosx-version-min="${MACOSX_DEPLOYMENT_TARGET:-12.0}" -O2 -fPIC -fvisibility=hidden -dynamiclib bridge/bridge.c -L"$out/macos" -ldelirium_room -Wl,-rpath,@loader_path -install_name @rpath/libdelirium_studio.dylib -o "$out/macos/studio-$arch.dylib"
done
lipo -create "$out/macos/studio-arm64.dylib" "$out/macos/studio-x86_64.dylib" -output "$out/macos/libdelirium_studio.dylib"
