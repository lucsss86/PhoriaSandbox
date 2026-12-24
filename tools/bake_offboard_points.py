"""Bake the user-owned offboard bank into FK joint positions for the existing Homer retargeter."""
import json, sys, pathlib, numpy as np
from scipy.spatial.transform import Rotation as R
src=pathlib.Path(sys.argv[1]); dst=pathlib.Path(sys.argv[2]);dst.mkdir(parents=True,exist_ok=True)
j=json.loads((src/'clips.json').read_text()); data=np.fromfile(src/'human_poses.f32',dtype='<f4').reshape(-1,25,10); rest=data[0]; offset=0; index={}; bank=[]
def bake(f, raw=False):
    count=len(f); pos=np.zeros((count,25,3)); rot=[R.identity(count)]; scale=np.ones((count,25,3));
    for i in range(1,25):
        t=f[:,i,7:10]; q=R.from_quat(f[:,i,3:7]); s=f[:,i,:3]
        if not raw:
            r=R.from_quat(rest[i,3:7]);t=r.apply(t)+rest[i,7:10];q=r*q;s=s*rest[i,:3]
        p=j['parents'][i];pos[:,i]=pos[:,p]+rot[p].apply(t*scale[:,p]);rot.append(rot[p]*q);scale[:,i]=scale[:,p]*s
    return pos[:,1:,:].astype('<f4')
for name,c in j['clips'].items():
    if name.startswith('G_BODYTWEAK_NB_'):continue
    f=data[c['offset']//1000:c['offset']//1000+c['frames']];p=bake(f,name=='RIG_TPOSE');index[name]={**c,'offset':offset};bank.append(p);offset+=p.nbytes
# Keep authored additive samples as overlays on a held stock air pose. This is a custom composition, not the retail graph.
base=j['clips']['JNB_STAND_0_TO_BIG_FWD_0']; b=data[base['offset']//1000+base['frames']-1]
for name,c in j['clips'].items():
    if not name.startswith('G_BODYTWEAK_NB_'):continue
    f=data[c['offset']//1000:c['offset']//1000+c['frames']];combined=np.broadcast_to(b,f.shape).copy()
    for i in range(1,25):
        q=R.from_quat(b[i,3:7]);combined[:,i,3:7]=(q*R.from_quat(f[:,i,3:7])).as_quat();combined[:,i,7:10]=b[i,7:10]+q.apply(f[:,i,7:10]);combined[:,i,:3]=b[i,:3]*f[:,i,:3]
    p=bake(combined);index[name]={**c,'offset':offset};bank.append(p);offset+=p.nbytes
with (dst/'points.f32').open('wb') as out:
    for p in bank:out.write(p.tobytes())
(dst/'index.json').write_text(json.dumps({'bones':j['bones'][1:],'clips':index,'stride':72,'source_sha256':j['source_sha256']},separators=(',',':')))
(dst/'tuning.json').write_bytes((src/'tuning.json').read_bytes())
assert np.isfinite(np.concatenate(bank)).all();print(len(index),'clips;',offset,'bytes')
