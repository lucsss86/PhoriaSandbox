"""Train the V7 fallback joint classifier. Labels come from recognized source rigs.
Keep model families together during validation; duplicate exports cannot cross folds.
Usage: python tools/train_rig_joints.py CORPUS.json OUTPUT.gd REPORT.json
"""
import json,sys,re
from pathlib import Path
import numpy as np
rows=json.loads(Path(sys.argv[1]).read_text())
def family(name):
 n=name.lower()
 for key in ['deadpool','tung','fred','male_07','niko','boykisser','hatkid','als','standard_simulation']:
  if key in n:return key
 return re.sub(r'\(\d+\)','',n)
groups={}
for row in rows:
 group=family(row['family']);x=np.array([b['features'] for b in row['bones']],float);y=np.array([b['role'] for b in row['bones']],int)
 groups.setdefault(group,[]).append((x,y))
def train(names,steps):
 rng=np.random.default_rng(7021);xs=[];ys=[]
 for name in names:
  data=groups[name];x=np.concatenate([a for a,_ in data]);y=np.concatenate([a for _,a in data])
  for label in np.unique(y):
   ix=np.flatnonzero(y==label);ix=rng.choice(ix,80,replace=True)
   a=x[ix].copy();a[:,:6]+=rng.normal(0,.006,(len(a),6));a[:,[0,3]]*=rng.uniform(.80,1.20,(len(a),1));a[:,[1,4]]*=rng.uniform(.88,1.12,(len(a),1));xs.append(a);ys.append(y[ix])
 x=np.clip(np.concatenate(xs),-3,3);y=np.concatenate(ys);p=[rng.normal(0,.3,(53,32)),np.zeros(32),rng.normal(0,.2,(32,22)),np.zeros(22)];m=[np.zeros_like(a) for a in p];v=[a.copy() for a in m]
 for step in range(1,steps+1):
  idx=rng.integers(len(x),size=384);a=x[idx];z=np.tanh(a@p[0]+p[1]);q=z@p[2]+p[3];q=np.exp(q-q.max(1,keepdims=True));q/=q.sum(1,keepdims=True);q[np.arange(len(idx)),y[idx]]-=1;q/=len(idx);d=(q@p[2].T)*(1-z*z)
  grads=[a.T@d,d.sum(0),z.T@q,q.sum(0)]
  for k,g in enumerate(grads):m[k]=.9*m[k]+.1*g;v[k]=.999*v[k]+.001*g*g;p[k]-=.008*m[k]/(1-.9**step)/(np.sqrt(v[k]/(1-.999**step))+1e-8)
 return p
def predict(x,p):
 q=np.tanh(np.clip(x,-3,3)@p[0]+p[1])@p[2]+p[3];q=np.exp(q-q.max(1,keepdims=True));return q/q.sum(1,keepdims=True)
validation=[]
for name in sorted(groups):
 p=train([k for k in groups if k!=name],1600);x=np.concatenate([a for a,_ in groups[name]]);y=np.concatenate([a for _,a in groups[name]]);q=predict(x,p);pred=q.argmax(1);top=np.sort(q,axis=1);accepted=(top[:,-1]>=.80)&(top[:,-1]-top[:,-2]>=.25)&(pred<21)
 validation.append({'family':name,'joints':len(y),'top1_accuracy':float((pred==y).mean()),'confident_predictions':int(accepted.sum()),'confident_correct':int(((pred==y)&accepted).sum())})
 print(validation[-1],flush=True)
p=train(sorted(groups),5000)
fmt=lambda a:json.dumps(np.round(a,8).tolist(),separators=(',',':'))
Path(sys.argv[2]).write_text('extends RefCounted\n## 53-32-22 MLP: source-rig weak labels; family-held-out validation in docs/rig-v7-training.json.\n'+''.join('const '+name+'='+fmt(a)+'\n' for name,a in zip(['W','H','V','C'],p)))
report={'seed':7021,'architecture':[53,32,22],'families':len(groups),'source_skeletons':len(rows),'source_joints':sum(len(r['bones']) for r in rows),'labels':'Automatically recognized source skeleton roles; auxiliary class 21. Not human anatomical annotations.','augmentation':'Balanced family/class sampling; positional jitter, lateral and height scaling. Synthetic augmentation is not counted as real models.','validation':'Leave one character family out, keeping duplicate exports together. Scores describe joint classification, not native physics reliability.','folds':validation}
Path(sys.argv[3]).write_text(json.dumps(report,indent=2)+'\n')
