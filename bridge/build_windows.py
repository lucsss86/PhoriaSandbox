#!/usr/bin/env python3
"""Build Win64 native Godot bridge from supplied CI SDK, using clang/lld/objdump."""
from pathlib import Path
import re, subprocess, tempfile
root=Path(__file__).resolve().parents[1]; sdk=root/'bin/windows/delirium_physics.dll'
def run(*args):subprocess.run(list(map(str,args)),check=True)
with tempfile.TemporaryDirectory() as d:
    tmp=Path(d)
    raw=subprocess.check_output(['objdump','-p',str(sdk)],text=True)
    exports=sorted(set(re.findall(r'^\s*\[\s*\d+\].*?\b(nm_\w+)\s*$',raw,re.M)))
    assert len(exports)>=200,len(exports)
    def lib(name,dll,symbols):
        df=tmp/(name+'.def');df.write_text('LIBRARY '+dll+'\nEXPORTS\n'+'\n'.join(symbols)+'\n')
        dest=tmp/(name+'.lib');run('lld-link','/lib','/machine:x64','/def:'+str(df),'/out:'+str(dest));return dest
    libs=[lib('delirium','delirium_physics.dll',exports),lib('crt','ucrtbase.dll',['calloc','malloc','free','memset','memcpy','strcmp','__stdio_common_vsprintf']),lib('kernel','kernel32.dll',['LoadLibraryA','GetProcAddress','FreeLibrary'])]
    objects=[]
    for file in ['bridge.c','windows_loader.c','windows_chkstk.s']:
        obj=tmp/(file+'.obj');run('clang','--target=x86_64-pc-windows-msvc','-O2','-ffreestanding','-fno-stack-protector','-fno-builtin','-Wno-ignored-attributes','-c',root/'bridge'/file,'-o',obj);objects.append(obj)
    run('lld-link','/dll','/noentry','/machine:x64','/export:delirium_studio_init','/out:'+str(root/'bin/windows/delirium_studio.dll'),*objects,*libs)
    (root/'bin/windows/delirium_studio.lib').unlink(missing_ok=True)
