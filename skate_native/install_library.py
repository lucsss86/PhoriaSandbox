"""Install the compiled ARM64 Skate bridge in a local Godot project."""
import pathlib,struct,shutil,sys
p=pathlib.Path(sys.argv[1]);root=pathlib.Path(sys.argv[2]) if len(sys.argv)>2 else pathlib.Path(__file__).resolve().parents[1]
assert (root/'project.godot').is_file(),'Select the Godot project root'
b=p.read_bytes();assert b[:6]==b'\x7fELF\x02\x01' and struct.unpack_from('<H',b,18)[0]==183,'Expected AArch64 ELF library'
for n in [b'skate_abi',b'skate_open',b'skate_poll',b'skate_step',b'skate_mount',b'skate_info',b'skate_close']:assert n+b'\0' in b,n
out=root/'bin/libdelirium_skate.so';shutil.copy2(p,out)
g=root/'bin/delirium_studio.gdextension';s=g.read_text();key='"res://bin/libdelirium_skate.so": ""'
if key not in s:
 old='"res://bin/libph_euphoria_runtime.so": ""}';assert old in s;s=s.replace(old,'"res://bin/libph_euphoria_runtime.so": "", '+key+'}')
g.write_text(s);print('Installed',out,'and added Android export dependency.')
