"""Decode embedded PC animation resources using the Delirium anim.rs/resource.rs/skeleton.rs layouts.
Retarget using the same idle-relative rotations as getup.rs import_pc. No learned network."""
import json, struct, zlib, re, sys
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R
P=Path(__file__).resolve().parents[1]
b= (P/'bin/libdelirium_room.so').read_bytes()
def U(d,a):return struct.unpack_from('<I',d,a)[0]
def H(d,a):return struct.unpack_from('<H',d,a)[0]
def F(d,a):return struct.unpack_from('<f',d,a)[0]
def ptr(p):
 assert p>>28==5,hex(p)
 return p&0xfffffff
def S(d,a):return d[a:d.index(b'\0',a)].decode('utf8','replace')
def fs(d,a,n):return list(struct.unpack_from('<'+'f'*n,d,a))
def resource(i):return zlib.decompress(b[i+12:])
def dictionary(d):
 l=ptr(U(d,24));return {S(d,ptr(U(d,ptr(U(d,l+i*4))+28))).removeprefix('pack:/').removesuffix('.anim'):ptr(U(d,l+i*4)) for i in range(H(d,28))}
def chan(d,ch):
 kind=d[ch+5];a=ch+8
 if kind==1:return [fs(d,ptr(U(d,a)),H(d,ch+12))]
 if kind==4:return [[F(d,a)]]
 if kind==6:
  start=ptr(U(d,a));bits=U(d,ch+12);n=U(d,ch+16);scale=F(d,ch+20);off=F(d,ch+24)
  assert 0<bits<=32 and n<100000
  words=int.from_bytes(d[start:start+((n*bits+31)//32)*4],'little')
  return [[((words>>(i*bits))&((1<<bits)-1))*scale+off for i in range(n)]]
 if kind==9:return [[v] for v in fs(d,ptr(U(d,a)),4)]
 if kind==13:return [[v] for v in fs(d,ptr(U(d,a)),3)]
 return None
def clip(d,name):
 a=dictionary(d)[name]; n=H(d,a+8);per=max(1,H(d,a+10));tracks=[]
 for i in range(H(d,a+36)):
  t=ptr(U(d,ptr(U(d,a+32))+4*i));kind=d[t];bone=H(d,t+2)
  if kind not in (0,1,5):continue
  parts=[]
  for j in range(H(d,t+12)):
   block=ptr(U(d,ptr(U(d,t+8))+4*j));vals=[]
   for k in range(U(d,block+20)):
    v=chan(d,ptr(U(d,block+4+4*k)))
    if v is None:break
    vals.extend(v)
   parts.append(vals)
  if not parts or any(len(x)!=(4 if kind==1 else 3) for x in parts):continue
  v=[]
  for f in range(n):
   j=min(f//per,len(parts)-1) if len(parts)>1 else 0
   v.append([c[min(f-j*per,len(c)-1)] for c in parts[j]])
  tracks.append((kind,bone,np.array(v)))
 return n,F(d,a+12),tracks
def skeleton(d):
 draw=ptr(U(d,180));sk=ptr(U(d,draw+12));base=ptr(U(d,sk));bones=[]
 for i in range(H(d,sk+20)):
  at=base+i*224;p=U(d,at+16)
  bones.append((S(d,ptr(U(d,at))),None if p==0 else (ptr(p)-base)//224,H(d,at+22),np.array(fs(d,at+32,3)),R.from_quat(fs(d,at+64,4))))
 return bones
if __name__=='__main__':
 resources={}
 for m in re.finditer(b'RSC\x05',b):
  i=m.start()
  if b[i+12]!=0x78:continue
  try:
   d=resource(i)
   if b'Char_Pelvis' in d:resources['skeleton']=d;continue
   if b'get_up_fast' in d:resources.setdefault('rise',[]).append(d);continue
   if b'pack:/walk.anim' in d and b'pack:/idle.anim' in d:resources.setdefault('move',[]).append(d)
  except zlib.error:pass
 print([(k,len(v)) for k,v in resources.items()])
 bones=skeleton(resources['skeleton']); print('bones',len(bones),[(x[0],x[1],x[2]) for x in bones[:30]])
 for i,d in enumerate(resources['move']):print('move',i,len(d),list(dictionary(d))[:35])
 for i,d in enumerate(resources['rise']):print('rise',i,list(dictionary(d)),[(k,clip(d,k)[:2],len(clip(d,k)[2])) for k in dictionary(d) if k=='get_up_fast'])
