PHORIA:SANDBOX v3.2.0 — Intro / Playroom incremental source patch

Install: apply PhoriaSandbox-v3.2.0-Source-Preview-Patch.zip to the full project first, then extract this archive into the same project root, replacing matching files. Reimport the new PNG/SVG assets in Godot.

Changes:
- Animated original Delirium icon: pop, sampled colored droplets, slide left, thick Powered by credit, original white SVG, right-aligned by PVCPC. Hold black cover until scene load and two frames; recenter, rotate 52 degrees total, shrink into sampled droplets and fade.
- Actual original icon colors sampled at 22 locations; blue/red pads and face grayscale preserved. Exit positions are transformed with the icon's rotation and scale.
- Subtle 25% soft shadows, 3px below the Phoria emblem and wordmark.
- Existing Pastel Playroom preset selected on fresh settings or explicit reset. Saved graphics preferences retained.
- Original Room only: gray surface RGB components increased by 12/255; no light, shadow, grid-line, orange, glass, geometry, or other map changes. Existing preset definitions untouched.
- No native, physics, animator, export, or GitHub changes.

Validation: original SVG and expanded Playroom base script matched the recovered GitHub blob hashes. Checked all 22 sample locations against actual engine icon. Isolated Godot 4.7.2 headless test with original assets and a mock main scene passed: main ready under cover; cover released after exit. Full v3.2.0 project rendering, Android, and platform exports not tested. This is a source-only incremental patch.
