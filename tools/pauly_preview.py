"""Rasterize the exact fitted rest skin dumped by the headless native smoke test."""
from pathlib import Path
import json, numpy as np
from PIL import Image
import sys
root=Path(sys.argv[1] if len(sys.argv)>1 else '/tmp/pauly_bake')
dest=Path(sys.argv[2] if len(sys.argv)>2 else 'assets/skins/pauly')
tex=np.asarray(Image.open(root/'face.png').convert('RGB'))
def render(surfs, sign):
 size=np.array([320,384]); canvas=np.zeros((size[1],size[0],4),np.uint8);depth=np.full(canvas.shape[:2],-np.inf)
 # Camera orthographic with a small sideways and elevated view.
 forward=np.array([.13,.04,sign],float);forward/=np.linalg.norm(forward)
 right=np.cross([0,1,0],forward);right/=np.linalg.norm(right);up=np.cross(forward,right)
 mat=np.stack((right,up,forward),axis=1)
 vs=[np.array(s['v'])@mat for s in surfs]
 v=np.concatenate(vs);low=v.min(0);high=v.max(0);center=(low+high)/2;scl=min(280/(high[0]-low[0]),348/(high[1]-low[1]))
 for k,(s,v) in enumerate(zip(surfs,vs)):
  coord=(v[:,:2]-center[:2])*scl;coord[:,1]*=-1;coord+=size/2
  uv=np.array(s['uv']);norm=np.array(s['n']);light=np.array([-.4,.8,sign*.6]);light/=np.linalg.norm(light)
  for tri in np.array(s['i']).reshape(-1,3):
   p=coord[tri];bottom=np.maximum(0,np.floor(p.min(0)).astype(int));top=np.minimum(size-1,np.ceil(p.max(0)).astype(int))
   if np.any(top<bottom):continue
   x,y=np.meshgrid(np.arange(bottom[0],top[0]+1),np.arange(bottom[1],top[1]+1));dx=x+.5-p[0,0];dy=y+.5-p[0,1];a=p[1]-p[0];b=p[2]-p[0];det=a[0]*b[1]-a[1]*b[0]
   if abs(det)<1e-8:continue
   w1=(dx*b[1]-dy*b[0])/det;w2=(a[0]*dy-a[1]*dx)/det;w0=1-w1-w2
   z=w0*v[tri[0],2]+w1*v[tri[1],2]+w2*v[tri[2],2]
   valid=(w0>=-1e-6)&(w1>=-1e-6)&(w2>=-1e-6)&(z>depth[y,x])
   if not valid.any():continue
   weights=np.stack((w0[valid],w1[valid],w2[valid]),axis=1)
   shade=np.clip(.60+.40*(weights@norm[tri]@light),.38,1.0)
   if k==0:
    t=weights@uv[tri];px=np.clip((t[:,0]*(tex.shape[1]-1)).astype(int),0,tex.shape[1]-1);py=np.clip((t[:,1]*(tex.shape[0]-1)).astype(int),0,tex.shape[0]-1);color=tex[py,px]
   else:color=np.array([242,244,248] if k==1 else [66,123,227])
   yy=y[valid];xx=x[valid];canvas[yy,xx,:3]=(color*shade[:,None]).astype(np.uint8);canvas[yy,xx,3]=255;depth[yy,xx]=z[valid]
 return Image.fromarray(canvas).resize((160,192),Image.Resampling.LANCZOS)
for p in root.glob('*_preview.json'):
 key=p.stem.removesuffix('_preview');s=json.loads(p.read_text())
 # The imported avatar face is oriented by the native rest skeleton.
 render(s,1).save(dest/(key+".png"))
