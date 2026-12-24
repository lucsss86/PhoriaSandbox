# Linux x86-64

The real Rust Skate Session can be built for Linux with:

```sh
bash skate_native/build_linux.sh /path/to/matching/Open-Delirium-PlusPlus bin/linux
```

Use matching workspace revision `9fad786` (full commit in `linux-build.json`).
Tested with Rust 1.100.1. Install matching Godot 4.7.2 export templates, then
export the `Linux x86_64` preset. The GDExtension dependency list includes the
new `bin/linux/libdelirium_skate.so`; no gameplay code or other SDK library was
replaced. Build provenance and checksums are in `linux-build.json`.
The current complete package requires glibc 2.39+, due to its existing physics
SDK (the new skate library itself requires glibc 2.35+).

Editor/native check:
`godot --headless --path . --script tests/linux_skate_runtime.gd`

Exported-package check:
`./DeliriumSandbox.x86_64 --headless -- --verify-linux-skate`

The check creates a real Session, validates a 206-float pose, advances simulation
ticks with input, verifies finite output, remounts and closes. Packaged resources
are extracted through the same asset preparation path as the game. This is not
a replacement skate implementation.

---

> **Packaged build:** The Android ARM64 native library compiled successfully on GitHub Actions and is already installed in this project. No additional library installation is required for the included Android target. Runtime gameplay remains untested. Earlier source-build instructions below are for rebuilding.

# Native Skate Session build (required for gameplay)

This source kit wraps `skate_host::bridge::Session`, not a simulated skateboard. It uses the repository's actual `skate-core`, `skate-data`, `skate-host`, and original `delirium-room/src/skate_rails.rs`. It does not link to private Rust symbols in the existing Bevy .so. Build against the complete matching Delirium workspace, with the crates and their dependencies present. The current environment lacks Rust, Cargo, Android NDK, and Godot, so the library and gameplay have **not** been compiled or tested here.

Local build (Linux, Rust toolchain, Android NDK, cargo-ndk):

```
rustup target add aarch64-linux-android
cargo install cargo-ndk --locked
bash skate_native/build.sh /path/to/delirium/source
```

GitHub Actions alternative: copy just the `skate_native` folder into your Delirium Rust repository. Copy `skate_native/github-build.yml` to `.github/workflows/godot-skate.yml`; run **Build Godot Skate runtime** using Actions. Download the generated `libdelirium_skate.so` artifact. Do not upload the converted Skate 3 game assets to a public repository. Keep them in your personal Godot project.

Install into the local Godot project after a successful CI build:

```
python skate_native/install_library.py /path/to/libdelirium_skate.so
```

The installer checks ARM64 ELF and exported symbol names, copies it into `bin/`, and registers it as an Android GDExtension dependency. Export the Android project using Godot 4.4+ with ARM64 enabled. The existing room and Morpheme binaries remain unchanged. Open + -> Skate 3 to start. If the new library is missing, the mode reports the blocker instead of replacing physics with a fake skateboard.

Controls: W push, S brake, A/D steer; Space ollie, Q/E kickflip/heelflip (actual stick flick sequences), middle mouse drag for right-stick gestures, Shift/Ctrl triggers, F/X, Z/X shoulder buttons, arrows D-pad; R step off/on, J exit. In Biped mode WASD walk, Shift run, Space jump, F throw the board, Ctrl drop it (through stock inputs). Original controller input supported, mobile dedicated multitouch buttons. Native wipeouts or Euphoria bail configurable. The native runtime returns root/bone points, board positions, velocity, spin, state, trick and camera. Godot retargets the native animation to Average Homer and hands pose/momentum to the native Delirium ragdoll on bails.

Limitations: source integration is uncompiled on the Rust side and untested in Godot. Hall of Meat frontend and Animator skate-track playback are not implemented; dynamic objects use a Godot-side bailout check, not native Skate collision-world rebuilding. The rail detector is copied from the original repository at build time. No Windows SDK DLL is included. Original game assets were supplied by the user and are for their local project.
