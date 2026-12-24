# Phoria add-ons — format v1

Open Settings > Mods to import a character/object GLB package (.phoriamod), shader style (.phoriastyle), map (.phoriamap), or general add-on (.phoriaaddon). The latter is a normal ZIP. Make the archive with manifest.json at its root (not inside a containing directory).

## Data bundles
```json
{"format":"phoriaaddon","version":1,"id":"my_pack","name":"My pack","packages":["models/character.phoriamod","styles/lighting.phoriastyle","maps/test.phoriamap"]}
```
Use the existing Character/Object Studio to create .phoriamod files, existing map exporter for .phoriamap, and shader importer for .phoriastyle. List only packages to register; other files are available to script add-ons. Enabling imports the packages into the respective catalogs. Disabling parks generated registrations (including edits) in the add-on folder, so enabling restores them rather than importing duplicates. Removing the add-on removes the parked content too. Installed add-on IDs are unique; remove an old package before installing a new version. Data-only packages need no executable permission. Max archive 128 MiB, max expanded total 256 MiB, max entry 64 MiB, max 512 files; paths cannot escape the package.

## Code add-ons
Set `"entrypoint":"main.gd"` and include a GDScript extending Node with `phoria_start(api)` and optionally `phoria_stop()`. Executable add-ons are not sandboxed and can use the full permissions of the game. Imported add-ons start disabled; explicitly trust known authors only. Never trust downloaded code just because its file extension is .phoriaaddon. The engine calls start on enabling or startup, and stop on disabling. Register cleanup callbacks for anything not owned by the entry node. Launch with `-- --no-addons` to skip startup code. For recovery, set enabled=false in the local add-on's installed.json with the game closed.

API:
- `api.host`: the live studio (advanced hooks; version-sensitive). Implement new NPCs, weapons, game modes and behaviors in GDScript using the host's simulation and catalog interfaces, or your own nodes. There is no stable declarative schema for those types yet.
- `api.file("path/to/asset")`: local package asset path (for GLB, textures, JSON, shader source, etc.).
- `api.register_tab("Title", builder)`: build a Control section inside the Mods list via a Callable receiving its parent.
- `api.register_catalog_tab("Title", builder)`: adds a real spawn catalog category; use the supplied parent Control to create new spawn actions for weapons, NPCs or objects.
- `api.register_gamemode("Title", start)`: registers a selectable game mode in the Maps screen. Callback receives the live studio after map selection and base Playroom initialization. Own your mode state and use cleanup callbacks.
- `api.register_animation("name", clip)`: adds a namespaced animation to the live motion bank. Dictionary requires duration, frames (each a 147-value native pose, 21 position/quaternion pairs), and optionally travel. Access under `addon_id_name`. Playback is controlled by addon code.
- `api.register_cleanup(callable)`: invoke on disable before releasing the add-on.
- The entry Node is added to the live studio, so it can process, own children, and connect signals. Keep a reference to registered resources, disconnect on stop and do not patch unrelated content.

Arbitrary assets may be carried in the ZIP; GDScript is the executable extension API for version 1. Native DLL/SO plugins, Godot editor plugins, and packaged resource packs aren't automatically executable. Mobile platforms may limit available OS functionality. Build integrations against the game's current source rather than assuming a stable public ABI.
