# Advanced physics animator / V4 source update

The V4 native binaries are intentionally unchanged. This is a Godot-source update; no native SDK or bridge was rebuilt.

- New actor tracks use automatic pose recording and individual POSE/PHYS joint ownership. The joint mask pins authored bodies through the existing native part-state API while the remaining bodies simulate. Legacy tracks retain their original evaluator. Physics trajectories use bounded impulses along a movable spline; duration is editable on the timeline, hold the range to tune sections, speed and force.
- FBX animation import currently supports the Mixamo humanoid naming convention. It retargets rotations onto the existing 21-part rig, retaining source duration.
- Fighter physical clips are compact limb channels derived from the five supplied FBXs, not raw FBX/model redistribution. MMA Kick uses the source clip duration and native motor/swept-contact controller.
- Get-up uses source clip durations (Standing Up/front: 4.633333 s; Stand Up/back: 11.466667 s). Physical muscle alignment precedes the old playback route. A bounded alignment attempt falls back to the existing smooth offset blend if local joints cannot fully converge; this prevents indefinite recovery stalls.
- Modern Fred uses static fit edits and avoids per-tick native collider relocation. The mesh and native body transforms now share a stable bind. Exact geometric matching is not guaranteed for all body presets.
- Original banana peel, open traffic cone mesh and wearable cone; slip uses contact and moving native foot impulse, not just Godot surface friction. Taxi and police cruiser share a Vehicles category with sedan and wagon mesh variants. Damage bends mesh vertices and changes local collision zones; this is not a full beam-based soft-body vehicle solver.
- Vignette center brightened and corners darkened.

## Local checks
Godot 4.8 Linux: main scene startup succeeded; advanced physics smoke (11/11) verifies prop spawning, car crumple collision, fixed root / released hand, FBX import and key creation; legacy animator timing (18/18); extended recovery regression (9/9) with both player/NPC completing and regaining balance; focused Modern Fred test measured hit rays at 19/21 visible part centers and >0.50 m movement under impulse.
The slip behavior, interactive trajectory editing, actual vehicle collision deformation, fighter kick appearance and all mobile/Windows/iOS exports still need hands-on playtesting. No native binaries were changed; branch-specific binaries remain at their existing versions.
