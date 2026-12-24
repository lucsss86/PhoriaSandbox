PHORIA:SANDBOX v3.2.0 — Fred default / main menu incremental source patch

Install after the v3.2.0 Source Preview and Intro / Playroom patches, on top of the full project. Extract at the project root and replace matching files.

- The interactive menu's existing isolated native actor renders the original Fred skin, all 21 body meshes and both head-local eyes, in Fred's neutral #5C78C4 color.
- Fred is selected at studio initialization; the normal initial actor, fresh maps, spawn catalog, and player character use this selected model by default. The same selection system still permits explicitly choosing Homer, Wilma, ALS, Endorphin, and user models.
- Internal "Homer" role remains unchanged to preserve gameplay, AI, serialization and native rig behavior. Generic spawn buttons describe selected characters. The wave setting retains its existing saved key.
- Intro, logos, map surface colors, lighting, native libraries and physics are unchanged. No GitHub push or export.

Validation: Godot 4.8 headless Fred menu smoke test: 26/26 checks passed, including original meshes, both eyes, native runtime stepping and retained eye alignment. The full sandbox smoke test is included but blocked on the recovered base project's missing res://scripts/als_port/player_motion.gd, referenced by the existing v3.2 preview. No full-device or visual test was run.
