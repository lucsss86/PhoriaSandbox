# Experimental iOS + macOS port
The Apple branch is a source/build preparation branch. The matching
Open-Delirium-PlusPlus apple-ios-macos branch builds the Rust physics SDK for
device, simulator and universal macOS with Xcode.

For iOS, compile the C GDExtension bridge for the device/simulator, statically
link the matching Rust archives, package the resulting .xcframework, and use
Godot's iOS export template. For macOS, link the universal dynamic library
and package the Godot .app. Skate native and the optional Euphoria runtime
require separate Apple builds before claiming full feature parity. An IPA
requires an Apple development team and valid provisioning/signing credentials.

This branch is not a tested Apple release; Android/Windows/Linux builds remain
separate. No fake or unsigned IPA is provided.
