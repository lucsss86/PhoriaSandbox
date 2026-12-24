# Redmi 13C quality-preserving optimization pass

Target: Helio G85 / Mali-G52 MC2, 720p-class Android device.
This is a source-only pass. No new rendering quality settings, limits, LOD
distances, simulation tick rates, effects lifetimes, textures, audio or meshes
were changed. Existing mobile defaults are left as-is.

## Implemented
- Cache the static native collision packet prefix, with exact geometry/transform
  validation every sync. Continue assembling all dynamic colliders and sending
  changed packets in their original order.
- Ignore exactly zero resultant rigid-body impulses, preserving every nonzero
  impulse and preventing no-op wakeups.
- Sample packed animation clips directly at frame offsets, retaining the exact
  interpolation and quaternion normalization. Reuse the pre-sized output and
  avoid unnecessary LRU mutations on repeated hits.
- Avoid redundant Endorphin skin updates for identical native frame packets.
  Still evaluate detached-part masks on every visual update.
- Snapshot moving-prop broad-phase data per pre-step and cache detached-part
  queries per actor within that same step. Preserve thresholds and contact order.
- Reuse immutable fire quad/cube data, avoid an unnecessary particle array copy
  and cache camera distances for the same back-to-front sort. Preserve all
  particle geometry, ordering, lifetimes and budgets.
- Eliminate unused poly-splat math and identical scale assignments.
- Attribute pre-step perception cost to host time rather than native solver time.

## Remaining measurement and optimization targets
Use the in-game SDK/host timing inspector and Godot profiler on real hardware.
Record cold launch, warm launch, frame-time p50/p95/p99, peak resident RAM,
GPU time, thermal throttling, and identical scenes with 1/10/25 actors,
moving props, fire and wounds, Animator and Skate. Compare ARM64 and ARM32
separately. Do not infer speedups from source changes alone.

Potential further work: profile native broad-phase/contact solver and GDExtension
calls before changing native internals; improve mesh batching and dirty GPU
buffer updates without altering geometry or materials; audit startup-only asset
retention and mode-specific lazy initialization; profile transparency/overdraw
and shader passes. Do not reduce solver iterations, update rate, rendering
scale, AI decision quality, effect counts or shadow quality for this pass.
