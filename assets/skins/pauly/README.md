# Pauly model family
Six source meshes supplied by the repository owner in `Pauly pack..zip` (Polytoria avatar v3 models). Source names: Pauly base, Action Figure, Action Figure slim, Tubby, Athlete, Slim. Original head texture retained; torso uses an actor-specific team material. No original asset author or redistribution license was included in the supplied archives; confirm redistribution rights before distributing public game builds.

The three mesh surfaces are head, white limbs, torso. Every indexed triangle has exactly one native body influence; invisible shoulder/clavicle, neck and intermediate spine connectors have no triangles. Native collision fitting uses per-shape rest measurements; standard/custom body sizes use the existing SDK's proportion controls. No native binaries changed.

Regenerate from the supplied ZIP with:
1. `python tools/bake_pauly.py "/path/to/Pauly pack..zip" /tmp/pauly_bake`
2. `godot --headless --path . --script tools/bake_pauly.gd`
3. `PAULY_BAKE_PROFILES=1 PAULY_PREVIEW=1 godot --headless --path . tests/pauly_native_test.tscn`
4. `python tools/pauly_preview.py /tmp/pauly_bake assets/skins/pauly`
