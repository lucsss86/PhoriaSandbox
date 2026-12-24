# OffBoard & Parkour — standalone development snapshot 01

This is a **separate C++20 source module**, not an update to Delirium-HazardCombat and not a standalone game. It requires no Rust, Bevy, Godot or board physics to compile. It exposes fixed 60 Hz locomotion intentions, world-space velocity, animation selection, local skeletal transforms, and ledge/root/hand targets to a future host. The host owns collision resolution, rendering, and physical character actuation. Coordinates are metres, +Y up, forward +Z at yaw zero. Input direction is a world-space horizontal vector with magnitude 0–1. The host must provide actual grounded state, support velocity, obstacles and sweep queries.

## Stock data and implementation
- 129 unique animations plus `RIG_TPOSE`, 6,764 frames, 25 channels (trajectory + 24 human bones), decoded from the locally supplied Part 26 OffBoard bank. No board, truck, wheel or board-parented channels or board simulation included. `G_BODYTWEAK_NB_*` are raw additive overlays, not standalone whole-body clips. Other selected poses compose with the named rig pose; this path has not been compared against rendered retail output.
- `bake.py` regenerates the extracted data and C++ tables from the user's existing Part26 archive; requires Python 3 and a C compiler for the existing VBR decoder. It keeps raw tuning bits and source bank hash. Binary frame data is little-endian float32; original axes and skeletal naming are retained. The included decoded data is for the user's local development, not a license to redistribute commercial game assets.
- Curve tables retain exact archived IEEE float32 values. Movement intent, acceleration, turn, obstacle steering, sliding, jump launch and cadence selection use source-derived mathematics. The host-facing adapter uses standard C++ trig/sqrt, not the original console reciprocal/trig implementation; it is not bit-exact. Ground support and air behavior are simplified host interfaces, not the complete reconstructed contact toolkit.
- Stand/walk/run/sprint, slope and stair clip selection, thin-surface clips, start/stop and air/landing clip selection, and moving-support velocity. Timing and clip selection are independent approximations where the full MotionGraph would ordinarily govern selection. Stock graph state names are retained for audit only; no claim of complete graph execution.
- Climbing: source-derived forward/top/palm probes, clearance checks, smoothed approach, catch/hang/mantle/settle/release and a two-bone arm IK helper. Root target is a procedural custom curve. Host must sweep/resolve its movement and use the IK targets; not a physically simulated pull-up. The reference Rust implementation requires missing `private/custom/climbing.json` reach/mantle clips. Those are not retail Skate 3 clips and have not been recovered.

## Build and test
```
cmake -S . -B build
cmake --build build
ctest --test-dir build --output-on-failure
```
Or, from the extracted directory: `g++ -std=c++20 -O2 offboard.cpp test.cpp -o offboard_test && ./offboard_test`.

## Integration example
```
offboard::Core core;
offboard::Input input;
input.direction = {0,0,1};
input.grounded = true;
auto result = core.step(input); // call at 60 Hz; supply host sweep for parkour
```
`AnimationBank::load("data/human_poses.f32")`, then `sample(result.clip, result.animation_time, loop)` returns local transforms; channel 0 is trajectory metadata, not a world transform. Use only body channels 1..24 for skinning. `Output::attached`, `root_target`, `hand_targets` and `hand_weight` are climbing instructions for host, not automatic force or joint application. Empty clip during climbing means host must supply its climbing pose provider. `solve_arm` provides geometric targets only.

## Provenance and remaining work
Reference revision: `lucsss86/deliorium-sandbox` commit `38e834e27d28f57033dd55a8f4134200fdc8fdcf`. Source paths inspected: `crates/skate-core/src/player/offboard/{ground_input,movement_intent,movement_velocity,cadence,slide,air_launch/jump}.rs`, `crates/skate-core/src/point_graph.rs`, `crates/skate-host/src/physics/offboard/settings{,/curves}.rs`, `crates/skate-host/src/physics/climbing/{mod,approach,ledge,clip}.rs`. Source-derived code follows the existing project license included here. No native Skate game binary used by this module.

Not complete: original OffBoard ActionGraph/MotionGraph operation dispatch and pose-selection spaces; precise collision queries/contact corrections/feet IK; ground lifecycle and air selection; authored body-tweak blends; custom reach/mantle clip file; full skeletal collision/physical actuation and integration into Homer. No Godot/Android run performed. Existing Delirium project is unchanged. Tests are standalone C++ fixtures, not in-game parity validation.
