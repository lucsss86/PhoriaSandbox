# ALS mannequin idle and rig correction

The existing godot-als 0.3.3 player replacement, all model choices, and the native physical animation SDK remain intact. This is a host/skin correction; no native binary or SDK rebuild is needed.

- The NPC idle uses the imported `idle` clip (`/ALS/ALS/Animations/Base/A_Als_Idle.A_Als_Idle`), sampled at 30 Hz and interpolated as a connected 21-part target. A hidden, shared source skeleton actually evaluates its animation tracks. The low-priority native soft-idle muscle drive yields to movement, physical tasks, player locomotion, injuries, grabbing, and awareness. Native balance still determines exact standing contacts and may differ from the animation.
- Sized actors reconstruct their animation joint frames from native spawn centers and scaled anchors. Thigh/shin and arm dimensions follow joint distances; twist bones map to their intended limb. The original ALS mesh, UVs, normals, tangents and materials are shared. Per-body skin binds and scales replace the old double-blended per-body vertex baking. Skin tracks the native parts, including active ragdolls. The mesh and culling bounds follow the pelvis.
- Cache only body geometry and authored idle packets (up to 24 distinct definitions), not a unique mesh for every body. Skip Homer facial update for ALS. Editor-generated `.godot` data is excluded from release packages. No gameplay source or assets deleted.

## Tests (Godot 4.7.2 Linux)

`godot --headless --path . res://tests/als_model.tscn` — seven body definitions; varying source animation, connected idle targets, native muscle target accepted, 21 visual bones follow native fall. `godot --headless --path . res://tests/als_port_player.tscn -- --als` — 476 samples, zero assertions, sole y >= 0 in test. `--als-custom` — 472 samples, zero assertions, sole y >= 0 in test. Original shutdown resource leak warnings remain; Android and exhaustive body slider combinations not tested. The generated model card was rendered with the authored target; the graphical test's live floor support was not confirmed (headless tests did confirm support).

Apply the incremental fix over the previous two ALS ZIP updates, or use the combined ALS update ZIP over the original PhoriaSandbox project. Keep the original native libraries and project assets.
