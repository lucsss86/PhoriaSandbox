# DeliriumNetwork — native runtime integration

The highlighted Network tab is available in both existing catalogs. Choose a
native state, add nested layered containers and behavior lanes, edit weights,
save/load a graph, apply to a character, or restore its native defaults.

The SDK selects the active state from real support and motion. Group weights
multiply; duplicate lanes use maximum effective weight. The version 2 profile
compiles to 5 × 9 native weights (attention, independent arm placement and
brace, shield, recovery, Windmill, Ledge grab). Version 1 profiles and 35-float
native callers remain accepted. Per-actor tables survive native idle rearming.

Windmill is driven by airborne physical motion and yields to protection and
other native tasks. Neutral idle adds no aim or wave. Ledge candidates need
a walkable top and actual arm reach; native grip constraints replace proximity
guessing when available. Weak brace retains the original balance controller and
releases when the hazard or ownership ends. The native C bridge forwards the
weights rather than simulating a second ragdoll. Linux live actor apply/read/reset
was tested.

The complete Phoenix evaluator and arbitrary transition graph editing are not
implemented: this stage retains Delirium's five native states and existing
actuators. Weak-brace and ledge weights act as enable gates, not independent
continuous animation blends. No external Morpheme assets were included.

The APK and Windows exports have not been gameplay-tested on real devices.
Native hazard/animal smoke has one pre-existing intercept/cushion failure;
frame-update, weak-brace release and the network tests pass.

```sh
godot --headless --path . --script tests/network_editor_smoke.gd
godot --headless --path . tests/network_tab_smoke.tscn
```
