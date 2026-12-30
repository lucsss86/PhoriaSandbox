Motion source: owner-supplied gmod-animations-master.zip (commit 9a588af0cb1a2d53de35496ba1737305a877e50c).
Source archive README requests attribution to Maxime Lebled, Facepunch Studios LTD / Valve Software for reuse. Adapted at authoring time into the Phoria Fred 21-body rig; no Source/Valve skeleton, ALS overlay or retargeting at runtime. See tools/bake_fred_sandbox.py.

6.5 activity pass: the source QC (gm_anims.qci, gm_sequences.qci and movement/aim-layer macros) distinguishes standing holds from range attack and reload gestures. SMG1 uses Hold_SMG1 for idle and Shoot_SMG1 for range attack; AR2 uses Hold_AR2 and Shoot_AR2. Physgun uses its dedicated center aim pose and run/crouch variants. The eight locomotion directions share a normalized gait phase, with linear root translation removed because the Godot motor owns movement. Jump and landing remain separate activities.

First-person arms are derived from the same direct Fred hold/gesture data, adapted to camera-local grip sockets. The original Phoria spring drives the arms and tool together; there is no claim that these are original Source first-person viewmodel sequences. The original Phoria Physgun glove and housing are retained. Unsupported weapon-specific reloads use a generic authored gesture rather than claiming an exact Source activity.

## Phoria 6.6 ALS movement
The separate als_* banks are baked from the project-supplied Godot ALS character animation GLB using tools/bake_fred_als.py. See addons/godot_als/LICENSE.md for its MIT license and attribution. Direct Fred 21-part data, 30 Hz, no runtime ALS skeleton. Existing weapon bank binaries remain unchanged.
