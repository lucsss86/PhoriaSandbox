# ALS V3 native lower-body refit

V2 widened the skin to match Homer. V3 instead uses the existing `spawn_bound` API to fit the native lower body to the ALS authored hip, knee, and ankle positions. The default skin pelvis bind is rigid (unit scale), while resized bodies retain their intentionally scaled joint geometry. The base fitted native actor is sampled and removed once to cache the reference frames, dimensions and anchors. Homer, Fred, Wilma and creator models keep their original spawn paths. No SDK or bridge binary changes.

Linux Godot 4.7.2 checks: default reconstructed hip span 0.180116 m equals authored span; seven presets pass skin seam, idle target and ragdoll tracking tests. Default and custom player cases: 477 samples each, zero failures, no negative physical sole clearance, 59 native shot-ownership frames each. Visual preview is a render of the authored idle target, not a live gameplay capture. Standalone native API probe could not initialize the SDK correctly and was not used for validation. Live game behavior was exercised using its initialized bridge. Android/Windows not tested. Existing shutdown resource leak warnings remain.

Apply the V3 correction over the complete V2 ALS integration, or use the combined V3 archive on the original base. No files are deleted.
