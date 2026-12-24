# Imported character catalog cards

Models now displays built-in and imported characters together in a single thumbnail grid. Selecting a card preserves the normal selected-model behavior: newly spawned humanoids use that model, while existing actors remain unchanged.

Custom thumbnails are generated from the real skinned mesh, using the first authored idle pose when available, in a single temporary 160×192 isolated viewport. The resulting PNG is cached locally in the mod directory; editing/saving a mod invalidates it. The cache is not included in `.phoriamod` exports. A generic icon is shown until rendering completes. No live thumbnail viewports are retained.

To verify with installed test mods, run `godot --path . tests/model_preview_smoke.tscn -- /path/to/character.phoriamod` with a graphical renderer and isolated user data. The test checks thumbnails, selection, cache reuse and invalidation. Tested on Linux OpenGL compatibility with Leon and Tung; Android device testing remains outstanding.
