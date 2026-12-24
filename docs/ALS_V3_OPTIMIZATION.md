# PhoriaSandbox ALS V3 — preservation-first optimization

Base: PhoriaSandbox-ALS-V3-Full.zip. No base files were deleted. No source models, animations, maps, native binaries, features, demo assets, or historical tests were removed. All original ALS anatomy fitting remains in place. Existing renderer/physics configuration unchanged.

## Runtime changes
- Combine compatible material surfaces in the remapped ALS skin: 15 -> 2 surfaces. Preserve vertex attributes, skin weights and indexed triangles. Original GLB unchanged.
- Cache authored idle quaternion samples, headings and anatomical anchor vectors per calibrated geometry. Reuse the same current native frame snapshot for support check and idle targeting. No reduction of idle sampling rate or native reaction frequency.
- Load and cache the ALS player PackedScene on demand rather than preloading the whole scene from the player-controller script. Some shared ALS script resources still preload; first use can incur a load delay.
- Avoid unused global translations in the physical pose mapper and reuse inverse axis constant.
- Reuse movement ray query parameters and space state, avoid redundant dictionary copy and distance calculation. Keep all rays and collision masks. Replace repeated ancestor walks with a parent-first subtree mask, with fallback for other topologies.
- Ignore generated local OS/editor clutter; do not include regenerated .godot import cache in the distributable ZIP. Existing historical logs remain in source.

## Verification (Godot 4.7.2 Linux, headless)
- 15 -> 2 render surfaces; 10,269 vertices and 49,632 indices (16,544 triangles) retained. Tested positions, normals, UVs, remapped joint indices, weights and adjusted triangle indices. No polygon decimation.
- 700 pose comparisons over seven presets: identical packed idle pose components for tested samples. Median of five 1,000-sample batches: old 51.856 us/sample, new 28.919 us/sample (~44% lower idle computation time). This is a microbenchmark, not whole-game FPS.
- Seven preset native hip, knee and ankle seams verified; average hip spacing 0.180116 m matches the source; all 21 bones track ragdoll.
- Normal and custom ALS player tests: 477 samples each, zero failures, zero measured sole penetration, native shot ownership retained. Full-player CPU timings vary; overall FPS improvement has not been established.
- Low mantle completed; native mass/contact and animal smoke passed; Creator Studio gizmo zero failures.
- Simulated touch joystick input drove actual ALS player locomotion, released correctly and allowed entry/exit from HUD layout editing. This is not a physical Android test.
- Legacy standalone Drawn UI layout script printed PASS but also failed to resolve the GlassUI autoload in standalone script mode, so not counted as a clean pass. Separate touch integration test passed.
- Existing exit-time resource leak warnings remain. Android performance/export, complete gameplay coverage and actual GPU frame rate not measured. Native SDK binaries unchanged; no recompilation needed.

Raw logs: tests/als_optimization_results/.
