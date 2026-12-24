# Delirium Radical City — Windows x64 project

This is the complete editable Godot project, with the native Rust Skate Windows DLL already installed. No separate installer, copy step, or Rust compilation is necessary. The original Android and Linux libraries, sandbox features, maps, assets, and LAN code are retained.

## Open on PC
1. Extract the whole archive to a folder on Windows 10/11 x64.
2. Use Godot 4.7.2 x64 (the version used to validate the base project). Import `project.godot` and press F6 only for individual scenes or F5 to run the full project.
3. Select Radical Skate Park XL or Living City XXL in the map menu, then Skate 3 mode. Existing keyboard/mouse and controller inputs are retained.
4. To make an executable, install the matching Godot export templates, select Project > Export > Windows Desktop x64, and export. This archive is a project, not an exported EXE. Keep exported companion libraries and data with the executable.

If Windows reports a missing VCRUNTIME140.dll, install the official Microsoft Visual C++ x64 Redistributable. The DLL is registered in `bin/delirium_studio.gdextension`; no substitute skating implementation is used.

## Verification
The matching Rust Session DLL was compiled on Windows in GitHub Actions run 47673016298, where the DLL was loaded and ABI 1 checked. All eight expected exports and x64 PE architecture have also been checked locally. The base Radical City project passed 26 geometry/population/physical NPC checks. The integrated archive has been checked for ZIP integrity, asset manifest sizes, native dependency paths and preserved source files. Actual Windows Godot gameplay, exported EXE startup and multiplayer have not been tested in this Linux environment. Existing Linux native Skate availability is unchanged.

CI: https://github.com/lucsss86/Open-Delirium-PlusPlus/actions/runs/47673016298
Source: https://github.com/lucsss86/Open-Delirium-PlusPlus/tree/skate-pc-native
