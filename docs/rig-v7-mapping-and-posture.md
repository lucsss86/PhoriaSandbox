# Character Studio V7: mapping and fitted idle posture

New character imports and explicit Detect / fit skeleton use V7. Existing saved
models retain their importer version, authored joints, weights and idle choice
until the user re-rigs them. No native SDK binaries or native behavior-network
weights were changed.

The importer combines recognized source names, the actual parent graph and a
53–32–22 joint classifier. Its inputs are normalized joint position, parent
direction, depth/branching and the nearest *other* recognized ancestor and
descendant role. A joint's own label is never a feature. Named joints win;
virtual/IK/face/finger/hair helpers cannot replace primary body landmarks.
Learned proposals require measured calibration, confidence, a margin over other
classes, a margin over competing source joints, and compatible ancestry.
Ambiguous proposals are left for geometry fitting or manual review. Missing
spine regions can be interpolated without treating helper joints as anatomy.
Unrecognized or unskinned humanoid surfaces use the existing geometry/torso
fitter and explicitly mark all 21 landmarks for review.

For skeleton-backed imports with oversized hats/accessories, normalization uses
head/neck/foot anatomy when the silhouette would otherwise shrink the body.
The accessory stays intact; this does not resize or delete it independently.
Elevated scene control roots are corrected toward the hip landmarks when needed.

## Idle controls

New V7 models default to the authored standing cycle retargeted to their native
fitted rig. Idle > Adaptive fitted posture exposes upright correction, torso
strength, arm relaxation and head animation follow. Targets use the existing
native upper-body mask; pelvis and leg balance remain native-owned. Death,
movement, unsupported feet, cuts, foreign animation and recovery retain their
existing priority. Explicit player, native-only and authored A/B choices remain
available. The Character Studio preview and spawned catalog model use the same
configuration path. Restart the preview after changing controls. Its status
shows whether balance is active or the fit has fallen.

## Actual validation

- 19 user-supplied/bundled GLB inputs, representing 12 distinct character
  families. Duplicate exports are not counted as distinct characters.
- Seven native size presets, 360 solver ticks each, with an impulse at tick 240:
  133/133 finite, no invalid skin weights, 19/19 Average bodies upright for all
  ticks, and 123/133 cases upright for all ticks.
- Ten extreme-size cases still need collision/proportion work: Small column
  characters, several non-Average Hat Kid builds and Small imported Wilma.
  Details and exact tick counts are in `rig-v7-stress-results.json`. Finite is
  not equivalent to stable or visually perfect; a fallen test is not hidden.
- 244 source-joint name-removal cases: 218 exact source-joint recoveries, 26
  explicit abstentions, zero wrong accepted mappings. These use the training
  corpus and are regression tests, not unseen-model generalization evidence.
- Family-held-out classifier validation is in `rig-v7-training.json`: all
  exports of a character family stay in the same fold. Labels are automatically
  recognized source rig roles, not independent human anatomical annotations.
  The auxiliary class and surrounding recognized graph context are included;
  classification accuracy is not a guarantee of whole-character rigging.
- Existing built-in Endorphin preset/cut/teardown regression and Endorphin/ALS
  Animator idle/ownership regression passed. Posture/schema/helper-name
  contracts passed. OpenGL software-render testing is not phone testing.

Scope is the existing native 21-body humanoid topology. Arbitrary quadrupeds,
non-anatomical meshes, seated source poses, unusual axes with no usable source
landmarks and extreme proportions still require manual fitting. This update
does not claim universal automatic rigging or independent voxel cutting.

## Reproduction

The source GLBs are deliberately not redistributed. Supply a JSON manifest of
`[{"name":"model.glb","path":"/absolute/path/model.glb"}]`, then run:

```sh
RIG_ASSET_MANIFEST=/path/assets.json RIG_CORPUS_OUTPUT=/path/joints.json \
  godot --headless --path . --script tests/rig_corpus_extract.gd
OPENBLAS_NUM_THREADS=1 python3 tools/train_rig_joints.py \
  /path/joints.json scripts/rig_joint_model.gd /path/training.json
RIG_ASSET_MANIFEST=/path/assets.json RIG_REPORT=/path/stress.json \
  XDG_DATA_HOME=/path/isolated-test-data \
  godot --headless --path . --script tests/rig_corpus_stress.gd
RIG_ASSET_MANIFEST=/path/assets.json RIG_REPORT=/path/ablation.json \
  godot --headless --path . --script tests/rig_joint_ablation.gd
godot --headless --path . --script tests/rig_v7_contracts.gd
```

The stress harness creates and removes test-only catalog entries. Keep its
`XDG_DATA_HOME` isolated from the regular game profile. Training is deterministic
with seed 7021 and NumPy; runtime mapping needs neither Python nor a network
connection. Synthetic jitter/scaling samples are not counted as real models.
