# Source model import / Rig Intelligence V9 preview

Character and Object Studio now accept a local `*.mdl` with its matching
`*.vvd` and `*.dx90.vtx` (or another supported VTX companion), or a local
`*.gma` archive. The chooser lists complete model sets, bodygroups and skin
families. It converts the selected combination to embedded GLB and passes it
through the existing Studio import, auto-fit and mod-saving pipeline.

Supported in this preview: IDST versions 44–49, VVD version 4, VTX version 7,
LOD0 fixups, triangle lists and strips, bone rest poses, vertex weights,
UVs, basic VMT base textures, and common single-frame VTF RGB(A), DXT1/3/5
textures. Source coordinates (inches, Z-up) convert to Godot meters/Y-up.
No Lua or executable addon contents are mounted or loaded. Archive entry paths,
counts and offsets are bounded. Existing GLB/VRM limits still apply.

Current limits: PHY collision constraints and ANI/MDL animation sequences
are recognized but not decoded; Phoria generates its own 21-joint physical
rig and uses its animation controller. Source bodygroups and skins select
the imported variant, not live spawn-menu switches. Source material shader
proxies, complex VMT effects, cubemaps and animated/volume VTF are not
supported. Real-world Source game branch variations may need additional
format handling. This is not a complete GMod compatibility layer.

Rig fixes: numbered exporter bone names, mixamo spines, ValveBiped naming,
hip/knee/elbow aliases, auxiliary controls, and material-labeled hair/face
shells on unrigged models. Original mesh geometry is retained; existing
weights are mapped to Phoria's physical rig, not to a full independent
visual skeleton with facial, finger and accessory animation.

Tests:
- `python tests/make_source_fixture.py /tmp/source_fixture`
- `godot --headless --path . --script tests/source_model_import_test.gd -- /tmp/source_fixture`
- `godot --headless --path . --script tests/rig_v7_contracts.gd`
- `godot --headless --path . tests/import_user_glbs.tscn -- /path/to/model.glb ...`

Test assets are generated from original synthetic geometry; the user's
three GLBs are not included. Tested with Godot 4.8 headless, not in-game
visual/physics playback. Native SDK binaries were unchanged.

## Workshop ZIP support and secondary motion

Local ZIP archives are now supported, with a bounded central-directory size check
and extraction of only model/material companions. Lua is ignored. Source
procedural type 5 bones (jigglebones) are marked during conversion. GLB rigs
also detect named skirt, hair, ribbons, tails, coat and accessory chains.
The original vertex influences on these bones are retained for the visual
mesh; collision fitting continues to use the original 21-body proxy mesh.

The additional bones use independent bounded spring-tip dynamics, driven by
the real body/animation transforms. Springs do not add native SDK bodies,
and currently do not implement cloth mesh collisions or Source's exact
jiggle parameter solver. A maximum of 192 secondary bones per character is
retained. Secondary motion is evaluated in the scene and Studio simulation;
manual weight painting overrides automatic secondary assignments. Imported
character and prop meshes are exempt from the Euphoria Studio material
overlay; global environment lighting and screen effects are unchanged.

Headless integration tests (private owner-supplied assets, not committed):
Spice: 40 secondary bones, 7,914 affected vertices; Jane: 148 secondary bones,
20,419 affected vertices; Gold Ship: 71 secondary bones, 5,917 affected
vertices. All core joints resolved and all tested weights normalized. Each
ran 120 finite spring steps. Jane ZIP lacks VMT/VTF; Spice has one missing
Lambert material, with its three primary texture materials decoded.
No visual gameplay or cross-platform export test was performed.

Run: `godot --headless --path . tests/source_secondary_workshop.tscn -- /path/to/Spice.zip /path/to/janedoe.zip /path/to/rigged.glb`
