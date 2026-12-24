"""Train the portable torso region MLP from rig36_dataset.gd output.
Labels are weak anatomical labels, not human annotations. No native SDK training.
"""
import json,sys,numpy as np
from pathlib import Path
D=json.loads(Path(sys.argv[1]).read_text()); rng=np.random.default_rng(36)
# Geometry-normalized torso height and shoulder location. Equalized sampling across models and classes.
sets=[]
for d in D:
 b=np.array(d['bones']); p=np.array(d['rows']); span=b[11,1]-b[0,1]; shoulder=np.clip((b[[14,18],1].mean()-b[0,1])/span,.72,.98)
 t=(p[:,1]-b[0,1])/span; keep=np.isin(p[:,3],[0,7,8,9,10]); t=t[keep]; t=np.clip(t,-.35,1.20)
 boundaries=np.array([.12,.32,.52,shoulder-.19]); y=np.searchsorted(boundaries,t)
 x=np.column_stack([t,np.full(len(t),shoulder)])
 sets.append((d['name'],x,y))
def train(sets,steps=1500):
 x=[];y=[]
 for _,a,b in sets:
  for k in range(5):
   ix=np.flatnonzero(b==k)
   if len(ix):
    j=rng.choice(ix,160,replace=True);x.extend(a[j]);y.extend(b[j])
 x=np.array(x); y=np.array(y); x=(x-[.45,.85])*[3,8]; target=np.eye(5)[y]
 W=rng.normal(0,.4,(2,16)); h=np.zeros(16); V=rng.normal(0,.3,(16,5)); c=np.zeros(5)
 # full-batch Adam with deterministic seed
 params=[W,h,V,c]; m=[np.zeros_like(v) for v in params]; s=[v.copy() for v in m]
 for i in range(1,steps+1):
  j=rng.integers(len(x),size=512); a=x[j]; z=np.tanh(a@W+h); q=z@V+c; q=np.exp(q-q.max(1,keepdims=True));q/=q.sum(1,keepdims=True); e=(q-target[j])/len(j); delta=(e@V.T)*(1-z*z); grads=[a.T@delta,delta.sum(0),z.T@e,e.sum(0)]
  for k,(p,g) in enumerate(zip(params,grads)):
   m[k]=.9*m[k]+.1*g;s[k]=.999*s[k]+.001*g*g;p-=.015*m[k]/(1-.9**i)/(np.sqrt(s[k]/(1-.999**i))+1e-8)
 return params
def predict(x,params):
 W,h,V,c=params;return (np.tanh(((x-[.45,.85])*[3,8])@W+h)@V+c).argmax(1)
for i,(name,x,y) in enumerate(sets):
 p=train([s for j,s in enumerate(sets) if i!=j],650);print(name,len(y),round(float((predict(x,p)==y).mean()),4))
p=train(sets); print('full training samples',sum(len(s[2]) for s in sets));print('training accuracy',[(n,round(float((predict(x,p)==y).mean()),4)) for n,x,y in sets]);
fmt=lambda a:json.dumps(np.round(a,7).tolist(),separators=(',',':'))
Path(sys.argv[2]).write_text('extends RefCounted\n## Trained 2-16-5 classifier; weak anatomical labels, ten imported model types.\nconst W='+fmt(p[0])+'\nconst H='+fmt(p[1])+'\nconst V='+fmt(p[2])+'\nconst C='+fmt(p[3])+'\n')
