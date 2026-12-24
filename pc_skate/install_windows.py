#!/usr/bin/env python3
"""Install the CI-produced native Win64 Rust Skate DLL into an extracted Godot project."""
import argparse, ctypes, os, pathlib, shutil, struct
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('dll', type=pathlib.Path);p.add_argument('project', type=pathlib.Path)
a=p.parse_args(); dll=a.dll.resolve(); root=a.project.resolve()
assert (root/'project.godot').is_file(), 'Select extracted Delirium Godot project folder'
with dll.open('rb') as f:
    assert f.read(2)==b'MZ','Not a Windows PE binary'
    f.seek(60); offset=struct.unpack('<I',f.read(4))[0];f.seek(offset)
    assert f.read(4)==b'PE\0\0','Invalid PE header'
    assert struct.unpack('<H',f.read(2))[0]==0x8664,'Not a Win64 x86-64 binary'
if os.name=='nt':
    lib=ctypes.CDLL(str(dll))
    for name in ('skate_open','skate_poll','skate_step','skate_mount','skate_info','skate_close','skate_abi','skate_net_tick'):getattr(lib,name)
    lib.skate_abi.restype=ctypes.c_int
    assert lib.skate_abi()==1,'Incompatible Skate ABI'
    # Windows may hold a lock on a loaded library; release it before replacing the destination.
    import _ctypes
    _ctypes.FreeLibrary(lib._handle)
else:
    print('PE architecture checked; DLL loading must be verified on Windows.')
config=root/'bin/delirium_studio.gdextension';s=config.read_text();old='windows.x86_64 = {"res://bin/windows/delirium_physics.dll": ""}'
new='windows.x86_64 = {"res://bin/windows/delirium_physics.dll": "", "res://bin/windows/delirium_skate.dll": ""}'
assert old in s or new in s,'Unknown GDExtension dependency configuration'
dest=root/'bin/windows/delirium_skate.dll'
assert (root/'bin/windows/delirium_studio.dll').is_file(),'Missing Win64 Godot bridge'
if dll!=dest:shutil.copy2(dll,dest)
if old in s:config.write_text(s.replace(old,new))
print('Installed:',dest,'\nOpen Godot on Windows; choose Skate 3 mode and Radical Skate Park XL.')
