# PC-NoAVX compatibility branch

Originally made by R_4d.

This branch rebuilds the same Delirium 0.9.3 physics and native Skate sources for
baseline x86-64 (SSE2). AVX, AVX2, FMA and BMI are not mandatory. Graphics, assets,
solver behavior, reactions and editor tools are retained. Removing mandatory SIMD
optimizations can reduce CPU throughput; this is not a graphics downgrade or a
promise of bit-for-bit identical floating-point trajectories.

The SDK revision and compiler flags are pinned in `native_pc_baseline.json`.
`tools/prepare_pc_baseline.py` replaces the SDK's former x86-64-v3 target for both
Windows and Linux and stages the current Skate wrapper. Every native dependency
is rebuilt. Third-party runtime libraries can retain CPU-dispatched fast paths.

The branch workflow compiles Windows/Linux physics and Skate, rebuilds both Godot
bridges, checks their ABI, exports full game ZIPs and uploads them to Actions.
Linux native tests also run under QEMU's Nehalem CPU model, without AVX support.
Windows runs real native DLL tests on a Windows runner. Native tests do not certify
every GPU/driver combination or fix unrelated graphics/OS incompatibilities.

## Local Linux build

    python3 tools/prepare_pc_baseline.py /path/to/pinned-sdk
    cd /path/to/pinned-sdk
    RUSTFLAGS='-C target-cpu=x86-64' cargo build --release --target x86_64-unknown-linux-gnu -p delirium-sdk -p godot-skate --features delirium-sdk/hybrid

Use a fresh target directory or allow Cargo to rebuild crates for the new flags.
Do not copy the old x86-64-v3 binaries into the compatibility packages.

Verification also starts the complete Windows export on a Windows runner with a
fresh user profile (`tools/verify_pc_package.py`). The Linux packages still require
glibc 2.39 or newer. Godot's existing operating-system and GPU requirements remain.
The compiled portable PC libraries are included directly on this branch; the
standard main branch's optimized libraries are not changed.
