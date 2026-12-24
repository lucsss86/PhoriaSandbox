"""Offline VBR decoder port of skate-core animation/vbr, standard trig instead of console bit-exact arithmetic."""
import json,struct,pathlib,math,hashlib
import numpy as np
from bake_offboard_gestures import records,U,F,name,decode
ROOT=pathlib.Path(__file__).resolve().parents[1]; A=ROOT/'assets/offboard'; B=ROOT/'assets/skate3/private/stock/data/anim'
H=lambda b,o:struct.unpack_from('>H',b,o)[0]
DCT=np.cos((np.arange(8)[:,None]+.5)*np.arange(8)[None,:]*np.pi/8)*.25; DCT[:,0]*=.5
Q=np.log(np.arange(2,10))*2**-15

def vbr(b,at,frames):
 hw,ds,hr,dr=struct.unpack_from('>4I',b,at); n=((hw>>6)&63)+1; h=at+hr; d=at+dr; assert H(b,h+2)==frames
 runs=H(b,h); scale=max(abs(F(b,h+4)),abs(F(b,h+8))); assert b[h+12]==3
 dic=b[h+13]; table=h+16+4*dic; blocks=(frames+7)//8; types=(table+blocks*2+15)&~15
 channels=[]; constants=[]; cursor=d
 for i,ncomp in enumerate([3,4,3]):
  pos=types+16*i; dy,co=struct.unpack_from('>HH',b,pos); lo,hi=F(b,pos+4),F(b,pos+8); assert dy+co==n and b[pos+12]==ncomp
  channels.append((dy,co,ncomp,lo,hi-lo))
  for j in range(co*ncomp):constants.append(F(b,h+16+4*b[cursor])*(hi-lo)+lo);cursor+=1
 flags=[]
 for i in range(runs):flags.extend([bool(i%2)]*b[cursor]);cursor+=1
 if not flags and not constants:flags=[False]*3*n
 assert len(flags)==3*n
 widths=[U(b,cursor+4*i) for i in range(sum(x[0]*x[2] for x in channels))];cursor+=len(widths)*4
 out=np.zeros((frames,n,10),dtype=np.float32); displacement=0
 for block in range(blocks):
  sz=H(b,table+2*block); chunk=b[cursor+displacement:cursor+displacement+sz];displacement=(displacement+sz)&65535;assert len(chunk)==sz and sz>=3
  if widths:
   pfx=chunk[3]; sel=int.from_bytes(chunk[4:4+(pfx+7)//8],'little'); mag=int.from_bytes(chunk[4+(pfx+7)//8:],'little'); sp=mp=0; coef=np.zeros((len(widths),8))
   for j,w in enumerate(widths):
    for i in range(8):
     width=(w>>(4*i))&15
     if width:
      yes=(sel>>sp)&1;sp+=1
      if yes:
       sign=(mag>>mp)&1;mp+=1;v=(mag>>mp)&((1<<width)-1);mp+=width;coef[j,i]=v if sign else -v
   assert sp<=((pfx+7)//8)*8 and mp<=len(chunk[4+(pfx+7)//8:])*8
  co=dy=off=0; end=min(8,frames-block*8)
  for ci,(_,_,comp,lo,rng) in enumerate(channels):
   for bone in range(n):
    for k in range(comp):
     if flags[ci*n+bone]: vals=constants[co];co+=1
     else:
      weights=Q*(1+.2*chunk[ci])*scale*scale+scale*2**-15
      vals=((DCT@ (weights*coef[dy]))[:end]+.5)*rng+lo;dy+=1
     out[block*8:block*8+end,bone,off+k]=vals
   off+=comp
 return out

def human(b,p,frames):
 chunks=[];weights=[];flags=U(b,p+52)
 for i in range(5):
  at=p+(U(b,p+56+i*4)&0xffffff); assert at>p
  a=vbr(b,at,frames);chunks.append(a)
  weights.extend([F(b,at+16+4*j) for j in range(a.shape[1])] if flags&0x20000000 else [1.]*a.shape[1])
 out=np.concatenate(chunks,axis=1); assert out.shape==(frames,25,10) and np.isfinite(out).all()
 assert np.max(np.abs(np.linalg.norm(out[:,:,3:7],axis=2)-1))<.03
 return out,weights

def attrs(b,p,e):
 at=p+U(b,p+44); result={}
 for i in range(U(b,p+52)&255):
  size=U(b,at);assert size==64 and at+size<=e
  result[name(b,at+12,5)]=dict(start=F(b,at+4),end=F(b,at+8),value=F(b,at+48));at+=size
 return result

def main():
 base=json.loads((A/'clips.json').read_text()); clips=base['clips']; raw=(A/'human_poses.f32').read_bytes(); b=(B/'OffBoard.abin').read_bytes(); rs=list(records(b)); by={x[0]:x for x in rs}
 # Compare decoder with an existing independently decoded clip before adding anything.
 key='NB_STAND_0_CYC';c=clips[key];p=by[key][3];a,_=human(b,p,c['frames']);old=np.frombuffer(raw,dtype='<f4',count=c['frames']*250,offset=c['offset']).reshape(a.shape); print('reference max error',np.max(np.abs(a-old))); assert np.max(np.abs(a-old))<.004
 manifest={'source_sha256':hashlib.sha256(b).hexdigest(),'clips':{},'spaces':{},'female':{},'failed':{},'channels':{},'trees':{}}
 pieces=[raw];offset=len(raw)
 def append(key,a,fps,flags,source,weights=None):
  nonlocal offset
  if key in clips:
   if weights is not None:clips[key]['channel_weights']=weights
   return
  data=a.astype('<f4').tobytes();pieces.append(data);clips[key]=dict(offset=offset,frames=len(a),fps=fps,flags=flags,loop_translation=[0,0,0],loop_rotation=[0,0,0,1],kind=2,source=source);offset+=len(data)
  if weights is not None:clips[key]['channel_weights']=weights
 for n,k,codec,p,e in rs:
  if k==2 and (n.startswith('TKDWN_OFFB_') and not n.endswith('_BRD') or n in ['NB_STAND_READYPOSE','NB_STAND_HI_READYPOSE']):
   frames=int(F(b,p+36));a,w=human(b,p,frames);append(n,a,F(b,p+32),U(b,p+52),'OffBoard.abin',w);manifest['clips'][n]=dict(attributes=attrs(b,p,e),weights=w,frames=frames)
  if k==11 and n=='SHOVE_OFFB_SEL_SPACE':
   count,po,nc,co=struct.unpack_from('>4I',b,p);stride=U(b,p+co)
   manifest['spaces'][n]={'parameters':[dict(name=name(b,p+po+40*i),mode=U(b,p+po+40*i+24),weight=F(b,p+po+40*i+28),minimum=F(b,p+po+40*i+32),maximum=F(b,p+po+40*i+36)) for i in range(count)],'candidates':[dict(tree=name(b,p+co+i*stride+4),values=[F(b,p+co+i*stride+U(b,p+co+i*stride+28)+j*4) for j in range(count)]) for i in range(nc)]}
  if k==7 and n.startswith('TKDWN_OFFB_') and not n.endswith('_BRD'):
   # type 7 children are packed after the 20-byte parameter name.
   count=U(b,p+8); children=[name(b,p+36+24*i) for i in range(count)]
   assert all(child in clips for child in children), (n,children)
   manifest['trees'][n]=children
 for f in sorted((B/'gesture').glob('cac_female_*.abin')):
  try:
   fb=f.read_bytes();fr=list(records(fb));h=next(x for x in fr if x[1]==4);p=h[3];nn,_,cnt=struct.unpack_from('>HHI',fb,p);nb=p+8+8*nn+36*cnt;assert [name(fb,nb+20*i,5) for i in range(25)]==base['bones']
   r=next(x for x in fr if x[1]==2);assert r[2]==0x4452;p,e=r[3:];frames=int(F(fb,p+36));a=decode(fb,p,e,frames,56);key='GESTURE_FEMALE_'+f.stem.removeprefix('cac_female_').upper();append(key,a,F(fb,p+32),U(fb,p+52),f.name);manifest['female'][key]={'record':r[0],'bank':f.name,'frames':frames,'fps':F(fb,p+32),'sha256':hashlib.sha256(fb).hexdigest()}
  except Exception as ex:manifest['failed'][f.name]='No clip record' if isinstance(ex,StopIteration) else str(ex) or type(ex).__name__
 on=(B/'OnBoard.abin').read_bytes()
 for n,k,codec,p,e in records(on):
  if k==2 and '_GSTR_' in n:
   try:
    frames=int(F(on,p+36));a,w=human(on,p,frames);append(n,a,F(on,p+32),U(on,p+52),'OnBoard.abin',w);manifest['channels'][n]=dict(frames=frames,weights=w,attributes=attrs(on,p,e))
   except Exception as ex:manifest['failed'][n]=str(ex) or type(ex).__name__
 manifest['onboard_source_sha256']=hashlib.sha256(on).hexdigest()
 (A/'human_poses.f32').write_bytes(b''.join(pieces));(A/'clips.json').write_text(json.dumps(base,indent=2));(A/'combat_emotes.json').write_text(json.dumps(manifest,indent=2));print('combat',len(manifest['clips']),'female',len(manifest['female']),'failed',manifest['failed'])
if __name__=='__main__':main()
