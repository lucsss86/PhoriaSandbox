#!/usr/bin/env python3
"""Apply reviewed CPU optimizations to the pinned SDK, retaining its physics settings."""
from pathlib import Path
import json,shutil,sys
root=Path(__file__).resolve().parents[1];sdk=Path(sys.argv[1])
for patch in json.loads((root/'native093/optiphoria-patches.json').read_text()):
 p=sdk/patch['path'];s=p.read_text()
 if s.count(patch['before'])!=1:raise SystemExit('SDK source mismatch: '+patch['path'])
 p.write_text(s.replace(patch['before'],patch['after'],1))
s=(sdk/'crates/delirium-sdk/src/lib.rs').read_text()
for symbol in ['nm_build_edit_part','nm_build_rotate_part','nm_world_step_agents']:
 assert symbol in s,symbol
crate=sdk/'crates/godot-skate';(crate/'src').mkdir(parents=True,exist_ok=True)
shutil.copyfile(root/'skate_native/Cargo.toml',crate/'Cargo.toml')
shutil.copyfile(root/'skate_native/src/lib.rs',crate/'src/lib.rs')
shutil.copyfile(sdk/'crates/delirium-room/src/skate_rails.rs',crate/'src/skate_rails.rs')
p=sdk/'Cargo.toml';s=p.read_text();member='"crates/godot-skate"'
if member not in s:
 i=s.index('[',s.index('members ='));s=s[:i+1]+member+', '+s[i+1:];p.write_text(s)
print('OptiPhoria SDK patches and Skate wrapper ready')
