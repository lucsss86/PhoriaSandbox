# ALS mannequin model
Apply after Phoria-Godot-ALS-Player-Replacement.zip, extracting into the folder containing project.godot.

Select Models → ALS Mannequin, then spawn a humanoid with any existing body preset or custom body sliders. Selection applies to new actors, like Homer/Fred/Wilma. Player Sandbox can use this model too.

The original supplied ALS skin is baked once per body definition into 21 weighted native body channels, preserving its materials and smooth mesh. Native rest anchors, body radii, capsule lengths and box proportions determine its fitted shape; every frame the skin follows the actual native physical transforms. It has no independent animation or physics controller. Mesh fittings are cached with a bounded 24-definition cache. Native body shapes, masses, reaction code and existing ALS player controller remain in place. Debug/X-ray views retain the native proxy shell.

Verified on Linux: Average, Small, Large, Fat, Lanky, Stocky and custom proportions; all 21 skin channels follow native active-ragdoll transforms. ALS player movement/weapon/crouch/shot ownership test passed with this model selected (476 source samples, zero failures). Final import has no script parse errors. Recording shows the seven fitted variants with a native fall reaction. Android device performance and every randomized body combination were not tested.

Files: scripts/als_mannequin.gd, studio.gd integration, spawn_catalog.gd model card, rendered preview, fixtures and result logs. No native binary rebuild or GitHub push.
