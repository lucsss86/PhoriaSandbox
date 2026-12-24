from pathlib import Path
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms,modes
import struct
import sys
p=Path(sys.argv[1]);c=Cipher(algorithms.AES(Path(sys.argv[2]).read_bytes()),modes.ECB())
def dec(b):
 n=len(b)//16*16;x=b[:n]
 for _ in range(16):
  ctx=c.decryptor();x=ctx.update(x)+ctx.finalize()
 return x+b[n:]
for f in [p/'pc/anim/anim.img',p/'pc/models/cdimages/componentpeds.img']:
 with f.open('rb') as h:
  b=dec(h.read(20)); print(f,b.hex()); magic,ver,n,sz,isz=struct.unpack_from('<IIIIH',b);t=dec(h.read(sz));names=t[n*isz:].split(b'\0');print(n,sz,isz);print([x.decode(errors='replace') for x in names[:n] if any(s in x.lower() for s in [b'get_up',b'move_player',b'fred',b'homer',b'player',b'taxi'])][:100]);
  dest=Path(__file__).resolve().parents[1]/'assets/animations';dest.mkdir(exist_ok=True)
  for i,name in enumerate(names[:n]):
   if name.lower() in (b'get_up.wad',b'get_up_back.wad',b'move_player.wad',b'player.wft',b'swimming.wad'):
    _,_,off,blocks,flags=struct.unpack_from('<IIIHH',t,i*isz);h.seek(off*2048);data=h.read(blocks*2048-(flags&0x7ff));(dest/name.decode()).write_bytes(data);print('EXTRACT',name,len(data),data[:16].hex())
r=(p/'pc/models/cdimages/playerped.rpf').read_bytes();sz,n,encrypted=struct.unpack_from('<III',r,4)[0],struct.unpack_from('<I',r,8)[0],struct.unpack_from('<I',r,16)[0];t=dec(r[0x800:0x800+sz]);names=t[n*16:];stack=[(0,'')]
while stack:
 i,parent=stack.pop();a,b,c,d=struct.unpack_from('<IIII',t,i*16);name=names[a:].split(b'\0')[0].decode(errors='replace');path=parent+name if i else ''
 if c&0x80000000:
  stack.extend((j,path+'/' if i else '') for j in range(c&0x7fffffff,(c&0x7fffffff)+d))
 elif name=='player.wft':
  off=c&0x7fffff00 if d&0xc0000000==0xc0000000 else c;data=r[off:off+b];(dest/name).write_bytes(data);print('EXTRACT',path,len(data),data[:16].hex())
