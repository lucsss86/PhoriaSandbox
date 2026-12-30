import struct, pathlib, zlib, sys
root=pathlib.Path(sys.argv[1]); root.mkdir(parents=True,exist_ok=True)
def i(b,o,*v):struct.pack_into('<'+'i'*len(v),b,o,*v)
def f(b,o,*v):struct.pack_into('<'+'f'*len(v),b,o,*v)
def st(b,o,s):b[o:o+len(s)+1]=s.encode()+b'\0'
m=bytearray(1300);m[:4]=b'IDST';i(m,4,48,12345);st(m,12,'Original test triangle');i(m,76,len(m));i(m,156,1,300);i(m,232,1,540)
i(m,300,216,-1);f(m,344,0,0,0,1);st(m,516,'ValveBiped.Bip01_Pelvis')
i(m,540,16,1,1,32);st(m,556,'body')
st(m,572,'triangle');i(m,644,1,148,3,0)
i(m,720,0,0,3,0)
i(m,204,2,860,1,988,1,2,992);i(m,860,140);i(m,924,90);i(m,988,1030);struct.pack_into('<HH',m,992,0,1)
st(m,1000,'original');st(m,1014,'alternate');st(m,1030,'fixture/')
v=bytearray(64+3*48);v[:4]=b'IDSV';i(v,4,4,12345,1,3);i(v,48,0,64,64,64+3*48)
for j,(p,uv) in enumerate([((0,-10,0),(0,0)),((0,10,0),(1,0)),((0,0,60),(.5,1))]):
 a=64+j*48;f(v,a,1,0,0);v[a+15]=1;f(v,a+16,*p);f(v,a+28,1,0,0);f(v,a+40,*uv)
x=bytearray(160);i(x,0,7);i(x,16,12345,1,0,1,36);i(x,36,1,8);i(x,44,1,8);i(x,52,1,12);i(x,64,1,9);i(x,73,3,25,3,52,1,58)
for j in range(3):struct.pack_into('<H',x,98+j*9+4,j)
struct.pack_into('<HHH',x,125,0,1,2);i(x,131,3,0,3,0);x[149]=1
def vtf(color):
 b=bytearray(80+16);b[:4]=b'VTF\0';i(b,4,7,2,80);struct.pack_into('<HH',b,16,2,2);struct.pack_into('<H',b,24,1);i(b,52,0);b[56]=1;b[80:]=bytes(color)*4;return b
files={'models/test.mdl':m,'models/test.vvd':v,'models/test.dx90.vtx':x,'materials/fixture/original.vmt':b'VertexLitGeneric { "$basetexture" "fixture/red" }','materials/fixture/alternate.vmt':b'VertexLitGeneric { "$basetexture" "fixture/blue" }','materials/fixture/red.vtf':vtf([255,0,0,255]),'materials/fixture/blue.vtf':vtf([0,0,255,255]),'lua/autorun/ignored.lua':b'error("never execute")'}
def gma(entries):
 header=bytearray(b'GMAD\3'+b'\0'*16+b'\0Original fixture\0{}\0Tester\0'+struct.pack('<I',1))
 for j,(p,b) in enumerate(entries.items(),1):header+=struct.pack('<I',j)+p.encode()+b'\0'+struct.pack('<QI',len(b),zlib.crc32(b))
 return header+b'\0'*4+b''.join(entries.values())
(root/'fixture.gma').write_bytes(gma(files));(root/'bad.gma').write_bytes(gma({'../bad.mdl':b'x'}))
for p,b in files.items():
 q=root/p;q.parent.mkdir(parents=True,exist_ok=True);q.write_bytes(b)
