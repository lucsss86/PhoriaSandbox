# ALS V4 — mobile controls, camera and anatomical fit

Based on the complete ALS V3 Optimized project. No gameplay feature or source asset is removed; no native library is replaced. The ALS body now fits every authored joint, including the four spine segments and neck, using the existing native spawn-bound API. The previously corrected hips and leg geometry are preserved. All other characters keep their own native geometry.

## Camera and controls
- ALS first-person camera excludes the player's full-body skin using a dedicated camera layer, restored when leaving first person. A compact shared forearm/hand mesh uses the same skin and native transforms. The eye is positioned beyond the native head extent. No additional physical solver is introduced.
- Crouch toggle and gesture wheel are available in Sandbox Player Mode on touch layouts; crouch state is highlighted, and selecting a ground gesture from an armed state switches to fists. Touch layout customization remains available. Camera cycling still includes free camera.

## Runtime optimization and cleanup
- Preserve V3 mesh merge (15 to 2 surfaces), shared authored idle cache, deferred ALS player loading, and existing graphics.
- Compact first-person mesh to 4,244 vertices instead of duplicating the 10,269-vertex body.
- Reuse rendered pose snapshots in eye camera and first-person visuals; reuse ray query parameters for camera wall collision and prop/body/foot contact shadows.
- Share combat-emote data, defer gesture catalog construction, cache static reference pose rotations/scales, avoid unnecessary HUD layout rebuilds, throttle pause-label refresh.
- Do not package generated .godot caches or local editor temporary artifacts. Retain source assets, demo resources, tests, native libraries and existing export presets.

## Tests (Godot 4.7.2 Linux)
- ALS normal and custom player: 477 samples each, zero reported failures, no below-floor soles, 59 native shot reaction frames each.
- All seven ALS body presets and native skin tracking passed; measured average-preset pelvis/spine bind seam below 0.9 mm.
- First-person mask restoration and actual touch crouch/gesture selection passed in headless and graphical 898x404 window test; Creator Studio gizmo, mantle, gesture channel, moving punch, native animal/hazard and Hall of Meat compatibility tests passed.
- Existing exit resource-leak warnings remain. Actual Android device FPS, thermal behavior and all unrelated game modes have not been exhaustively tested. No GitHub push or SDK rebuild performed.
