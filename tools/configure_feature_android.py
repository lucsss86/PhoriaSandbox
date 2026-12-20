#!/usr/bin/env python3
"""Select one Android ABI without changing the project's app identity or saves."""
from pathlib import Path
import re,sys
root=Path(__file__).resolve().parents[1];bits=sys.argv[1];assert bits in ('32','64')
p=root/'export_presets.cfg';s=p.read_text().split('[preset.1]')[0]
s=re.sub(r'^name="[^"]*"',f'name="Android ARM{bits}"',s,count=1,flags=re.M)
for abi,on in [('armeabi-v7a',bits=='32'),('arm64-v8a',bits=='64'),('x86',False),('x86_64',False)]:s=re.sub(r'^architectures/'+re.escape(abi)+r'=.*$',f'architectures/{abi}='+str(on).lower(),s,flags=re.M)
p.write_text(s)
# The native compiler always stages the selected ABI in bin/ (not bin/arm32/).
# Delete both existing Android mappings before creating exactly one per section.
p=root/'bin/delirium_studio.gdextension'
s=re.sub(r'^android\.arm(?:32|64)\s*=.*\n?', '', p.read_text(), flags=re.M)
lib=f'android.arm{bits} = "res://bin/libdelirium_studio.so"'
deps=f'android.arm{bits} = {{"res://bin/libdelirium_room.so": "", "res://bin/libdelirium_skate.so": ""}}'
s=s.replace('[libraries]', '[libraries]\n'+lib, 1)
s=s.replace('[dependencies]', '[dependencies]\n'+deps, 1)
assert len(re.findall(r'^android\.arm(?:32|64)\s*=', s, flags=re.M))==2
assert 'bin/arm32/' not in s
p.write_text(s)
(root/'bin/libph_euphoria_runtime.so').unlink(missing_ok=True)
print('Configured Android ARM'+bits+' with original package identity')
