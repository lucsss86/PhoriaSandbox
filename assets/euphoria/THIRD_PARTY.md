# Third-party components

- Godot renderer/engine: MIT, with bundled third-party components under their own notices. Engine and dependency notices are generated into docs/GODOT_LICENSES.txt from the installed 4.7.2 editor. Export templates came from the official godotengine/godot 4.7 branch workflow at commit c230cbeb6c3f4032055c7520db1747103157ebe1 (2026-11-18). They are CI templates, not a claim that the exact binaries are official signed release installers.
- Euphoria/Morpheme: supplied NaturalMotion 5.2 VS2022 source snapshot and original proprietary notices. The dependency archive retains them. They are not relicensed by the sandbox application's MIT license.
- Native character bridge: existing Euphorix V52 integration, with new collider readback, balance audit, physical pose-drive and skateboard/constraint functions. Its use still depends on the applicable runtime rights.
- Character mesh/rig and cooked network/animations: supplied Morpheme project assets, kept separate from the application's MIT scope.
- PhysX: the selected 3.4 source tree used by the existing runtime, commit 5e42a5f112351a223c19c17bb331e6c55037b8eb with compatibility patches preserved in the dependency. Original notices remain intact.

The complete project is provided for the user's authorized integration work. No blanket permission to publish proprietary components is represented. No Unity dependency is used.

0.8: assets/dms_homer_segments.json contains geometry derived from the user's supplied DMS Homer model (MDL/VVD), with axis/unit calibration and a shortened neck. It retains the original model's rights; it is not covered by the MIT license for application code. The original model files are not redistributed in this project.

0.9: authoring/Network_EuphoriaAndAnimation_v09_Tuned.mcn derives from the matching NaturalMotion sample authoring network and retains its original rights. The profile settings, updater script and native integration code do not relicense the underlying SDK or cooked network.

0.13: assets/gtg contains animation data statically decoded/retargeted from user-supplied gtg.zip, GrandTheftGMod Build 0.99.5 (workshop metadata ID 3824259874). Its archive describes itself as a GTA 5 animation library. No licence granting MIT redistribution was found in the supplied archive. Underlying animation/model rights remain with their respective owners; first-party decoder/controller code does not relicense these assets. Only derived animation banks/metadata are included, not the addon's audio, Lua runtime or executables. See docs/UPDATE_0_13.md.

0.15 development build: embeds official Lua 5.4.8 (MIT; see native/vendor/lua/lua.h). Includes the supplied GrandTheftGMod Lua, decoded weapon models/textures and original sound assets for the requested local integration. Their original rights remain unchanged. The first-party engine compatibility layer does not relicense them. The full addon conversion remains in progress.
