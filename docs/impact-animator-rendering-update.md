# Impact, Animator and rendering update — v3.1 / Android code 50

Based on main 4fe7ddb7915df200fb0c5b9a8b946c6879dcceba and ARM32 1aab5309795883a8858872dd0b94462042d31f8d. Keeps the existing maps, models, resolution, shadows, simulation, OST selections and native binaries.

## Changes

- Normal soft grey contact-smoke puffs, recorded body/object thumps, recorded firearm sounds and a shared spatial reverb bus. Audio credits and original notices are in assets/sfx and accessible in Settings → sound effect credits.
- Fall damage starts at 4 m = 4% of maximum health; 6 m = 6%, 8 m = 8%, capped at 100%. One charge per landing, rather than a charge for every contacting limb. The player invulnerability switch is respected.
- Animator's small arrow opens Drag / Push / Walk buttons beside the existing rail. Tap to select a tool; hold its icon to open compact tuning. Select a character part or object, drag the target/arrow tip, then release to record the positioned key at the playhead. Dragging the target again edits the selected key at that time. The menu also places the target at the current camera position and updates a selected key. Moving/rotating the push arrow tip changes direction/length/impulse; moving its origin changes the application point. Drag force, response, damping, duration and walk speed are tunable. World-space target positions are serialized into keys. Actor and object push/drag are supported; walk keys require a character. Legacy directed keys keep their existing event types and playback behavior.
- Guides are drawn only in the editor canvas, outside the capture viewport, and suppressed during playback, preview and recording. Rigid props simulate during actual playback; scrubbing is still subject to the existing Animator limitation that only native actors can be simulated forward synchronously inside a seek.
- Humanoid monsters (Mutated Homer / Distorted Homer) use the existing get-up clips retargeted through measured native dimensions and joint anchors. Health, shot, wound, obstruction and recovery locks remain. The eight-legged spider retains its separate controller.
- Experimental Updates → Optimized rendering is OFF by default. Enabling it uses view-frustum spatial batches and exact, slightly inset box occluders for opaque static geometry. Godot's live viewport projection handles camera/FOV/aspect changes and flying cameras. Physics, AI, collisions, and shadow-casting stay active. Editor geometry is restored when editing. Transparent/custom-shader surfaces are excluded from opaque batching.
- Further CPU/allocation reductions: pre-recorded/preloaded sounds replace per-first-shot waveform generation; audio voices are reused without dropping simultaneous sounds; muzzle meshes/materials and flash nodes are reused; get-up clearance shapes/query objects are cached at their exact original radii; static batch rebuilds are keyed only by relevant geometry/graphics changes.

## Verification

- Dedicated native feature tests cover the damage curve, actual falls, no repeated resting damage, pooled effects, culling default/toggle, preserved colliders, scaled monster anchors and actual get-up handoff, body/object push/drag/walk physics, tuning and serialized positioned keys.
- Existing 36-map v3.1 regression, Animator behavior checks, and blood performance tests were run. Native engine shutdown leak warnings predate this patch; they are not parser/startup failures.
- Software-OpenGL render comparison at the same camera position was visually equivalent: mean absolute RGB difference below 0.002 on the 0–255 channel scale. The sampled view changed from 8,118 to 6,282 submitted primitives; draw calls changed from 38 to 50. The feature is experimental: performance depends on viewpoint and scene density, and this is not a Redmi 13C FPS measurement.

## Reverting

Disable Optimized rendering in Experimental Updates to restore the prior rendering batches. Other changes are isolated in the changed source files; revert the update commit to remove them. No save-format version bump or native-library rebuild is required.
