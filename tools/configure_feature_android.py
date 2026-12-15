#!/usr/bin/env python3
"""Select one Android ABI without changing the project's app identity or saves."""
from pathlib import Path
import re,sys
root=Path(__file__).resolve().parents[1];bits=sys.argv[1];assert bits in ('32','64')
p=root/'export_presets.cfg';s=p.read_text().split('[preset.1]')[0]
s=re.sub(r'^name="[^"]*"',f'name="Android ARM{bits}"',s,count=1,flags=re.M)
for abi,on in [('armeabi-v7a',bits=='32'),('arm64-v8a',bits=='64'),('x86',False),('x86_64',False)]:s=re.sub(r'^architectures/'+re.escape(abi)+r'=.*$',f'architectures/{abi}='+str(on).lower(),s,flags=re.M)
p.write_text(s)
p=root/'bin/delirium_studio.gdextension';s=p.read_text();s=re.sub(r'android\.arm(?:32|64)',f'android.arm{bits}',s).replace(', "res://bin/libph_euphoria_runtime.so": ""','');p.write_text(s)
(root/'bin/libph_euphoria_runtime.so').unlink(missing_ok=True)
print('Configured Android ARM'+bits+' with original package identity')
