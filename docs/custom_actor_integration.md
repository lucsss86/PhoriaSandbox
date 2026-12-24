# Fitted character integration fix

Custom character mods now always spawn through the native fitted 21-body rig, regardless of the stock body preset. Physical proxy meshes remain present for collisions, picking and attachments, but their render layers are disabled in ordinary gameplay. Debug overlays can reveal them. Reset preserves the selected actor's model.

With automatic get-up enabled, imported actors retry a grounded native muscle-rise attempt, then use the existing clearance-checked get-up animation retargeted to the fitted body if the muscle attempt stalls. The clip returns to native balance. Recovery does not activate for dead, grabbed, frozen, critically severed or active reaction-owned actors. Existing imported mods and compiled libraries are unchanged. Fitted visual mesh wounds and dismemberment are not implemented by this fix.

Linux headless validation (Godot 4.7.2): Creator Studio smoke 35/35; custom actor integration 15/15 with bundled Fred model; 30/30 with local Tung and Leon mods, including two consecutive recovery cycles per character. Real mobile gameplay and every mode are not tested.

Run: `godot --headless --fixed-fps 60 --path . tests/custom_actor_integration.tscn` (use an isolated user-data directory). Optional arguments after `--` are paths to existing character mods.
