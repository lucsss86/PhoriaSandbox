#!/usr/bin/env python3
"""Apply the exact reviewed hazard ownership changes to the pinned native runtime."""
from pathlib import Path
import json,shutil,sys,subprocess
root=Path(__file__).resolve().parents[1];sdk=Path(sys.argv[1])
subprocess.run([sys.executable,str(root/'tools/prepare_optiphoria.py'),str(sdk)],check=True)
for patch in json.loads((root/'native093/network-weak-brace-patches.json').read_text()):
 p=sdk/patch['path'];s=p.read_text()
 if s.count(patch['before'])!=1:raise SystemExit('SDK source mismatch: '+patch['path'])
 p.write_text(s.replace(patch['before'],patch['after'],1))
crate=sdk/'crates/godot-skate';(crate/'src').mkdir(parents=True,exist_ok=True)
shutil.copyfile(root/'skate_native/Cargo.toml',crate/'Cargo.toml')
p=crate/'Cargo.toml';s=p.read_text()
if 'android-activity' not in s:
 s+='\n[target.\'cfg(target_os = "android")\'.dependencies]\nandroid-activity = { version = "0.6.1", features = ["native-activity"] }\n';p.write_text(s)
shutil.copyfile(root/'skate_native/src/lib.rs',crate/'src/lib.rs')
shutil.copyfile(sdk/'crates/delirium-room/src/skate_rails.rs',crate/'src/skate_rails.rs')
p=sdk/'Cargo.toml';s=p.read_text();member='"crates/godot-skate"'
if member not in s:
 i=s.index('[',s.index('members ='));s=s[:i+1]+member+', '+s[i+1:];p.write_text(s)
print('Network Weak Brace and matching native Skate workspace ready')
