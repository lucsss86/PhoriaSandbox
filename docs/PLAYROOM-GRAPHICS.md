# Optional original 0.9.3 Playroom graphics

Enable **Original 0.9.3 Playroom graphics** in Settings > Graphics or the in-game Graphics / Camera tab. Off by default; the toggle is persistent and overrides only the active visual settings. Turning it off restores saved sandbox preferences. No gray studio preset.

Reference: [Delirium 0.9.3 Playroom source](https://github.com/lucsss86/Open-Delirium-PlusPlus/blob/48cbcf171a62ee4583982f68aa5dcff2ad3a824e/crates/delirium-room/src/main.rs), LOOKS, SUN_DIR, apply_look, sky, grid_line and default Sim construction.

- Original default atmospheric mode (sky=2), not gray studio or HDRI mode.
- Sun direction -33.7° azimuth, 59° elevation, converted from native Z-up to Godot Y-up.
- White directional key, no separate fill directional light; atmospheric ambient approximated with a cool low-energy ambient.
- Real directional shadow maps at full opacity; no SSAO or contact blobs in this mode.
- Neutral floor (.58,.59,.61), generic block material (.68,.68,.70), half-metre grid, grid color (.35,.36,.40) at .35 alpha; character/team colors remain unchanged.
- Single shadow projection, bias and normalized energy calibrated for Godot Compatibility. Bevy's atmospheric scattering LUT, exposure, BRDF and cascade filter are not literally portable; this is a renderer-specific visual approximation, not a pixel-exact renderer port. Mobile preserves the existing resolution scale and avoids forcing MSAA.
- No native engine, bridge, physics, map geometry or character geometry changes.

Local Godot 4.7.2 / OpenGL Compatibility smoke test passed: native core 903, Fred skin loaded, OFF → ON → OFF, shadow opacity 1.0, correct sun angle and floor color, no AO overlays, saved settings unchanged. Existing shutdown resource warnings remained. Mobile device performance and pixel-level comparison with a fresh upstream 0.9.3 render remain unverified.

To reproduce, launch tests/playroom_graphics.tscn with Godot and --studio-direct, optionally set GRAPHICS_CAPTURE_DIR to a writable directory. The test captures three real viewport PNGs.
