#!/usr/bin/env python3
"""Add original credits, provenance and simple launch/log helpers to the PC ZIP folders."""
from pathlib import Path
import argparse, hashlib, json, shutil
ROOT=Path(__file__).resolve().parents[1]
def package(out):
    for folder in Path(out).glob('DeliriumSandbox-PC-NoAVX-*'):
        if not folder.is_dir():continue
        for filename in ['LICENSE','NOTICE','native_pc_baseline.json']:
            shutil.copy2(ROOT/filename,folder/filename)
        shutil.copy2(ROOT/'docs/PC-NoAVX.md',folder/'README-PC-NoAVX.md')
        if 'Windows' in folder.name:
            for filename in ['DeliriumSandbox.exe','delirium_physics.dll','delirium_skate.dll','delirium_studio.dll','vcruntime140.dll']:
                assert (folder/filename).is_file(),filename+' missing'
            (folder/'Collect-Startup-Log.bat').write_bytes(b'@echo off\r\ncd /d "%~dp0"\r\n"%~dp0DeliriumSandbox.exe" --verbose --log-file "%~dp0startup.log" > "%~dp0console.log" 2>&1\r\necho Please share startup.log and console.log if startup fails.\r\npause\r\n')
        else:
            for filename in ['DeliriumSandbox.x86_64','libdelirium_room.so','libdelirium_skate.so','libdelirium_studio.so']:
                assert (folder/filename).is_file(),filename+' missing'
            launch=folder/'Launch.sh';launch.write_text('#!/bin/sh\ncd "$(dirname "$0")" || exit 1\nexec ./DeliriumSandbox.x86_64 "$@"\n');launch.chmod(0o755)
        sums={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in folder.iterdir() if p.suffix in ['.dll','.so','.exe','.x86_64','.pck']}
        (folder/'BUILD-SHA256.json').write_text(json.dumps(sums,indent=2)+'\n')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('output');package(p.parse_args().output)
