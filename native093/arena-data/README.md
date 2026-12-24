# Arena input data for the 0.9.3 no-game build

Imported from the user-supplied Delirium-Arena.zip. `provenance.json` records the
source paths and hashes. No game executable or raw QSA/NMB asset is included.

- `numbers-1096.txt`: exact Arena gta1040-expanded profile, 549 entries. Its mixed
  provenance is retained in its per-line comments; its inherited header alone is
  not an accurate description of every entry. Forty-nine text values differ
  from the old fixture; none changes the corresponding typed engine bits.
- `kv.map`: inherited map identity used only to migrate slots into the 1,107-slot
  0.9.3 schema. This is compatibility data, not the old 0.7.0 engine/build.
- `character.json`: Arena's current 21-part hybrid body, including its idle/bind
  reference, masses, bounds, joints and inertia data. This replaces the old
  embedded default fixture without changing the solver or behaviour algorithms.
- `idle.json`: Arena's retargeted idle entry (31 frames, 147 floats per frame).
  The Godot installer updates its existing animation-bank idle entry from this
  data. Native physical balance remains physical; the clip is not forced over
  reactions. Animated idle uses the host's existing animation path.

These are supplied hybrid/reference data, not a claim of full GTA IV parity.
Only the 0.9.3 native build is supported by the current repository layout.
