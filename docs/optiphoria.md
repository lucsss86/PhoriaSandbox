# OptiPhoria preview 1

Originally made by R_4d. Separate Android optimization experiment based on Delirium Sandbox v3.1.

| Branch | APK ABI | Application ID |
| --- | --- | --- |
| OptiPhoria-ARM64 | arm64-v8a only | org.r4d.optiphoria.arm64 |
| OptiPhoria-ARM32 | armeabi-v7a only | org.r4d.optiphoria.arm32 |

Android 8.0 (API 26) minimum matches the native compiler target. Each variant has its own app ID and saves; it can coexist with regular Delirium and the other variant. The usual PC/mobile branches are unaffected.

## CPU and packaging changes

- Cache Godot copy-on-write frame packets and native center-of-mass results until the next mutating bridge call. Reads do not rebuild the same packet repeatedly. Simulation, edits, impulses, cuts and actor creation/removal invalidate the cache.
- Intact actors stream native transforms directly without collecting a temporary vector. Detached body parts retain the existing transform path.
- Small normal contacts use bounded stack scratch arrays, retaining the general path for larger rigs and self contacts.
- The single-worker contact solve directly constructs its sparse rows. Parallel row order, solve iteration counts, thresholds and precision are preserved.
- Hoist structural index tuning reads within solver calls; avoid querying OS parallelism when the caller supplies a worker count.
- ThinLTO native release compilation, one codegen unit, and stripped native debug information. Each APK includes exactly one ABI and newly compiled Skate, physics and C bridge libraries.

No reduced solver rate, iterations, AI frequency, contact budget, effect count or model quality. Existing graphics preferences and mobile defaults are retained. Settings > Experimental Updates > **OptiPhoria: keep full graphics** is enabled by default. Disabling it allows only a 90% maximum 3D resolution scale; a manually lower scale remains lower. Turning it on restores the selected resolution scale. Shadows, textures, blood and simulation are untouched by this switch.

The optional **OptiPhoria performance overlay** shows FPS, native simulation milliseconds, host milliseconds and character count. It does no per-frame work while disabled. Native timing now excludes surrounding GDScript impact handling, which is accounted for in host time.

## Reproducible builds

`.github/workflows/optiphoria.yml` runs independently on either branch. Native source is pinned to `lucsss86/Open-Delirium-PlusPlus@4b0531414fc78ea247cae9c626b3dde32a8f75d0`; `tools/prepare_optiphoria.py` applies exact, checked snippets from `native093/optiphoria-patches.json`. Source mismatches stop the build. Rust 1.100.1, NDK 28.1.13356709, native API 26, target Android 36, Godot 4.7.2. No native CPU-specific fast-math settings are introduced. ARM32 uses the compiler's standard ARMv7 Android target, without requiring desktop AVX.

The workflow checks native ELF class/machine, imports scripts, exports a release-template APK, finalizes API 26, signs and checks 16 KB ZIP alignment, confirms the single packaged ABI, and uploads APKs/checksums/logs. Only after APK validation does it commit the correct ABI-specific native libraries back to its own branch. Development signing is cached per architecture; if CI cache expires, signing continuity requires restoring the original key or reinstalling this separate preview app.

## Validation and limits

Desktop native core/network and recovery regressions pass. `tests/opti_cache_contract.gd` checks packet copy-on-write, immediate handoff invalidation, COM/velocity consistency across physics steps, and reused actor IDs. The CPU probe exercises Empty/Playroom with two actors and Playroom with eight.

On a desktop surrogate, repeated packed reads were approximately 0.42 to 0.22 microseconds. A two-character native benchmark with matched release flags reduced allocation count from about 2532 to 2378 per step (6.1%) and allocated bytes from about 1.56 MB to 1.48 MB (5.0%); wall time was essentially unchanged (~0.80 ms). These are desktop diagnostics, not Android FPS claims. Actual Redmi 13C and other phone performance, thermal behavior and stability need device testing. Enable the overlay, use the same map/characters/settings, and compare after warm-up.
