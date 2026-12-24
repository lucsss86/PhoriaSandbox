# Phoria shader styles v2
A .phoriastyle is a ZIP with manifest.json and standalone .gdshader files at its root. Old single-shader manifests remain supported. Import and edit from Settings > Mods > Styles. Create a style, add passes, edit raw Godot shader code, set uniform values and environment in the manifest editor, save, Use, or Export. Remove deletes imported styles; built-in presets are retained.

Example manifest:
```json
{
  "name": "My studio",
  "shaders": [
    {"target": "body", "file": "body.gdshader", "uniforms": {"intensity": 0.75}},
    {"target": "objects", "file": "prop.gdshader"},
    {"target": "floor", "file": "floor.gdshader"},
    {"target": "sky", "file": "sky.gdshader"},
    {"target": "canvas_item", "file": "screen.gdshader"}
  ],
  "environment": {
    "graphics": {"ambient": 0.46, "sun": 0.77, "shadows": false, "ssao": false},
    "background_color": "#ffffff",
    "ambient_color": "#e5efff",
    "sun_color": "#ffffff",
    "floor_color": "#e9e9e9",
    "grid_color": "#d6d7d9",
    "fog_density": 0.008
  }
}
```
Spatial targets: spatial (global fallback), body, objects, floor. Use shader_type spatial. Several passes for a spatial target execute via material next_pass. A target-specific chain takes precedence over the global chain. Existing transparent material overlays are preserved. Sky and screen use shader_type sky and canvas_item respectively; one each. Up to 12 passes, 256 KiB per shader, 4 MiB ZIP. Uniforms can be scalar, bool, or arrays of 2–4 numeric vector components. Native Godot shader language is supported subject to renderer compatibility. Includes, external textures, GDScript and arbitrary resource paths are not supported through this style importer. The environment graphics object accepts Graphics-tab keys, with numeric values clamped to their normal ranges. Colors are HTML hex strings. Shader GPU compilation depends on device/renderer; keep shaders lightweight on mobile.

## Multiplayer
Protocol 7 includes usernames, preset profile icons, chat, player/server browser, host moderation and signed Creator credentials. Hosts can set chat levels (0 none except custom blacklist, 1 severe words, 2 swear words too). Name validation always applies. Ban IDs are local to each host and persist, but a reinstall can reset an installation identity. Creator permissions are validated by signed challenge; never distribute the private .phoriadev file. Hosts running modified code are not guaranteed to honor credential verification. Public room discovery uses the official HTTPS directory; gameplay still uses direct ENet and needs reachable UDP.
