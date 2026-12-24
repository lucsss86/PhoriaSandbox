#!/usr/bin/env python3
"""Install a built ARM64 SDK only when every required bridge export exists.
Run with the Godot project closed. Requires readelf. Accepts the downloaded .so.
The prior library is backed up outside the Godot project to avoid exporting it.
"""
import hashlib, pathlib, re, shutil, subprocess, sys
root=pathlib.Path(__file__).resolve().parents[1]
if len(sys.argv)!=2:raise SystemExit('Usage: python tools/install_native_sdk.py /path/to/libdelirium_room.so')
src=pathlib.Path(sys.argv[1]).resolve(); dst=root/'bin/libdelirium_room.so'
if src==dst.resolve():raise SystemExit('Select a separate downloaded SDK file.')
def elf(*args):return subprocess.check_output(['readelf',*map(str,args)],text=True)
hdr=elf('-h',src)
if 'AArch64' not in hdr or 'DYN (Shared object file)' not in hdr:raise SystemExit('Rejected: not an ARM64 shared library')
def symbols(p,undefined):
    return {x[-1].split('@')[0] for l in elf('--dyn-syms','--wide',p).splitlines() if len(x:=l.split())>=8 and x[-1].startswith('nm_') and (x[-2]=='UND')==undefined}
need=symbols(root/'bin/libdelirium_studio.so',True); have=symbols(src,False); missing=need-have
if missing:raise SystemExit('Rejected: missing SDK symbols '+', '.join(sorted(missing)))
backup=root.parent/(root.name+'-previous-native.so')
if backup.exists():raise SystemExit('Backup already exists; move it before another install.')
shutil.copy2(dst,backup); shutil.copy2(src,dst)
try:subprocess.run(['bash',str(root/'bridge/build.sh')],check=True)
except Exception:
    shutil.copy2(backup,dst);raise SystemExit('Bridge rebuild failed: original SDK restored.')
print('Installed native library',hashlib.sha256(dst.read_bytes()).hexdigest(),'; required exports:',len(need))
print('Backup:',backup,'; Android runtime remains untested.')
