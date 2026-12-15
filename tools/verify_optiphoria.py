#!/usr/bin/env python3
from pathlib import Path
import struct,sys,zipfile
bits=int(sys.argv[1]);abi='armeabi-v7a' if bits==32 else 'arm64-v8a';machine=40 if bits==32 else 183
expected={'libdelirium_room.so','libdelirium_studio.so','libdelirium_skate.so'}
def check(data,name):
 assert data[:4]==b'\x7fELF' and data[4]==(1 if bits==32 else 2),name+' wrong ELF class'
 assert struct.unpack_from('<H',data,18)[0]==machine,name+' wrong machine'
if len(sys.argv)>2:
 with zipfile.ZipFile(sys.argv[2]) as z:
  libs=[n for n in z.namelist() if n.startswith('lib/') and n.endswith('.so')]
  assert {n.split('/')[1] for n in libs}=={abi},libs
  assert expected<={Path(n).name for n in libs}
  for n in libs:check(z.read(n),n)
else:
 for name in expected:check((Path('bin')/name).read_bytes(),name)
print('Verified ARM'+str(bits)+' libraries'+(' in APK' if len(sys.argv)>2 else ''))
