# Phoria:Sandbox — v3.2.0 source preview
Baseline: verified v3.1.10 full main project. Native libraries, package ID, ALS controller and core simulation unchanged.

Changes:
- User-supplied Phoria artwork split into emblem, wordmark, and app icon. Icon uses charcoal inside the circle and transparent outside; original reflection is preserved only in menu artwork.
- Powered by Delirium / by PVCPC boot credit retains original engine icon. Cover is held until the new main scene is ready; the main menu emblem and wordmark animate separately.
- Frame mode: shared frame cards, insert/delete, automatic pose/muscle/camera key capture, integer frame durations, native live muscle drag, automatic physical preview baking while playback is stopped. Legacy key timeline remains available.
- Game-only injury profiles use the authored native weapon damage and force. Head impacts apply after fatal-state ownership handoff.
- Touch-size setting also scales classic/experimental HUD rails and rotation pad; enlargement may be constrained by screen geometry.

Limitations:
- This is an editable main-source preview, not a platform export. No Android/Windows build, GitHub push, physical-device UI verification, or full legacy-project replay regression has been performed for this update.
- Automatic preview accelerates native actor-only scenes; scenes with Godot props remain on the host physics clock. Existing cache stores transforms, not complete native behavior or destruction state. Arbitrary destructive-event scrubbing/baking is not yet guaranteed.
- Other platform projects should be merged with their own native library/export preset differences preserved.
- Existing shutdown cleanup warnings remain.
