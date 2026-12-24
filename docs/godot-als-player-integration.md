# Supplied Godot ALS player integration

Extract this update into the PhoriaSandbox project directory containing project.godot. Open with the supplied Godot 4.7.2 executable and allow resource imports. No installation script or native rebuild is required.

## Movement ownership
Player Sandbox Mode now runs the supplied godot-als 0.3.3 ALSCharacter motor, AnimationTree, animation libraries, overlays, foot solver and low/high mantle solver. Existing Phoria controls and first/third-person cameras feed this motor. Caps Lock is the rebindable walk modifier; partial analog input also walks. Source default speeds are walk 1.75, run 3.75, sprint 6.5 and crouch 2 m/s.

The hidden ALS capsule queries world collisions and supplies intentional motion. It is not a second visible avatar or a native NPC. PSAnimateStable continues applying targets to the original 21-part physical character. Native shot, impact, fall and recovery ownership gates suspend the ALS motor and capsule before pose writes. Native physics owns ragdolls and get-up; the supplied addon’s separate Godot ragdoll is not instantiated. Source automatic landing rolls defer to native landing reactions. Original Phoria traversal extensions, gestures, punches, physical guns and combat remain connected.

## Retargeting
The bridge reads the live evaluated 79-bone source skeleton, including AnimationTree blending and source IK. Semantic bone mappings and rest-frame calibration drive the original 21 parts. Four physical spine parts sample the source spine chain by normalized joint height. Original target joint anchors reconstruct connected body centers. Native leg proportions receive the source ankle paths through target leg IK; sole axes and floor clearance are calibrated per rig. Mantle hand contacts and weapon palms map into the physical rig. Native mesh bindings, body definitions and PSAnimateStable are preserved.

Homer, Fred, Wilma and a Creator Physical Binding fixture were exercised. This does not establish correctness for every possible distorted custom skeleton.

## Compatibility
Only the Player Sandbox controller selects ALS. NPC locomotion, Cortex, Skate and Creator retain their existing controllers. offboard_sandbox.set_als_enabled(false) selects the original movement fallback; true restores ALS. Existing project physics settings remain unchanged; Jolt is not globally enabled.

The supplied ragdoll_joint.gd uses a PhysicsServer3D angular-target method absent from the supplied executable. Its optional call is guarded for parsing compatibility. The old pose bank also received a typed-empty-array fix needed by existing gesture channels on Godot 4.7. Native libraries were not rebuilt or changed. No GitHub push was made.

## Verification
Included tests and logs cover real source movement, zero old-controller steps during ALS movement, Homer/Fred/Wilma joint continuity and sole clearance, 17 weapon alignment cases, native shot/recovery handoff, hard-fall damage, 0.8 m and 1.65 m mantles, gestures/moving punches, original-controller fallback, Creator Physical Binding and source gait speeds. Existing Creator and Cortex smoke tests passed; the Skate smoke check covers combo scoring, not a complete Skate playthrough. Final editor import completed without script parse errors.

The comparison video is actual Godot gameplay: Phoria's native physical rig is beside a test-only copy of the evaluated source skeleton, followed by a high mantle. The duplicate reference and test blocks exist only in the capture scene.

Tests ran on Linux with software rendering. No Android device benchmark or exhaustive long-session stress test was performed. Exit logs retain existing resource/ObjectDB cleanup warnings; gameplay assertions are recorded separately. Source accessory overlays ship with the addon, but this integration does not add new bow/torch inventory features or replace Phoria's camera UI.

## Provenance
Supplied archive: godot-als-0.3.3.zip
SHA-256: 785cfe338ace5071ca77ebc37bde187d51872a88febd92b94fbdb082ae0ffedf
Upstream ZIP revision comment: a17edabc49dc1b1d1a33a6c552a21e03c2c5f73f
The addon license is included. See godot-als-0.3.3-upstream.md for its supplied documentation.
