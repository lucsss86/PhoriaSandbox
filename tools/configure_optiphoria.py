#!/usr/bin/env python3
"""Create an ABI-isolated experimental app, independent of regular Delirium saves."""
from pathlib import Path
import sys
root=Path(__file__).resolve().parents[1];bits=sys.argv[1];assert bits in ('32','64')
p=root/'export_presets.cfg';s=p.read_text().split('[preset.1]')[0]
s=s.replace('name="Android"',f'name="OptiPhoria ARM{bits}"').replace('../dist/DeliriumSandbox.apk',f'../dist/OptiPhoria-ARM{bits}.apk')
s=s.replace('architectures/armeabi-v7a=false','architectures/armeabi-v7a='+str(bits=='32').lower()).replace('architectures/arm64-v8a=true','architectures/arm64-v8a='+str(bits=='64').lower())
s=s.replace('version/code=54','version/code=1').replace('version/name="v3.1"','version/name="v3.1-OptiPhoria-preview1"').replace('org.delirium.studio',f'org.r4d.optiphoria.arm{bits}').replace('package/name="Delirium Sandbox"',f'package/name="OptiPhoria ARM{bits}"')
p.write_text(s)
p=root/'bin/delirium_studio.gdextension';s=p.read_text();s=s.replace('android.arm64',f'android.arm{bits}').replace(', "res://bin/libph_euphoria_runtime.so": ""','');p.write_text(s)
# This optional library has no ARM32 build and is not required by the main bridge.
(root/'bin/libph_euphoria_runtime.so').unlink(missing_ok=True)
