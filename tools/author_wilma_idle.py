import json, math, numpy as np
from scipy.spatial.transform import Rotation as R
from pathlib import Path
root=Path(__file__).resolve().parents[1]
b=json.loads((root/'assets/skins/wilma-character.json').read_text())['build']
p=np.array([x['frame']['pos'] for x in b]); q=R.from_quat([x['frame']['rot'] for x in b]); parents=[x['parent'] for x in b]
pa=np.array([x['anchor_parent'] for x in b]); ca=np.array([x['anchor'] for x in b]);
X,Y,Z=np.eye(3)
def axis(a,t):return R.from_rotvec(a*t)
def norm(x):return x/np.linalg.norm(x)
def arc(a,c):
 a,c=norm(a),norm(c);v=np.cross(a,c);s=np.linalg.norm(v);d=np.dot(a,c)
 return R.identity() if s<1e-9 else R.from_rotvec(v/s*np.arctan2(s,d))
frames=[]
for k in range(97):
 t=k/96*2*np.pi; weight=.65+.22*np.sin(t); breath=np.sin(2*t+.35)
 rot=list(q);pos=p.copy();pos[0]+=np.array([.022*weight,-.009,-.022-.004*np.cos(t)])
 rot[0]=axis(Y,.025*weight)*axis(Z,.022*np.sin(t))*q[0]
 def fk(i):pos[i]=pos[parents[i]]+rot[parents[i]].apply(pa[i])-rot[i].apply(ca[i])
 for hip,knee,foot in [(1,2,3),(4,5,6)]:
  A=pos[0]+rot[0].apply(pa[hip]); B=p[foot]+q[foot].apply(ca[foot]); d=B-A;D=np.linalg.norm(d);u=norm(d)
  a=q[hip].apply(pa[knee]-ca[hip]);c=q[knee].apply(pa[foot]-ca[knee]);l1=np.linalg.norm(a);l2=np.linalg.norm(c)
  D=min(D,l1+l2-1e-5);u=norm(d);v=norm(-Y+u*np.dot(Y,u));along=(D*D+l1*l1-l2*l2)/(2*D);K=A+u*along+v*np.sqrt(max(0,l1*l1-along*along))
  rot[hip]=arc(a,K-A)*q[hip];fk(hip);rot[knee]=arc(c,B-K)*q[knee];fk(knee);rot[foot]=q[foot];fk(foot)
 # Relaxed asymmetric posture, small breath and hip/spine counterrotation.
 deltas={7:axis(Y,.008*weight),8:axis(Y,-.016*weight)*axis(X,-.008*breath),9:axis(Y,-.024*weight)*axis(Z,-.024*np.sin(t)),10:axis(Y,-.03*weight)*axis(X,-.012*breath),11:axis(Y,-.015*weight),12:axis(Z,.025*np.sin(t+.4))*axis(X,.012*np.sin(2*t)),13:axis(Y,.038),17:axis(Y,-.045),14:axis(Y,.53+.018*np.sin(t))*axis(X,-.035),18:axis(Y,-.57+.017*np.sin(t+.5))*axis(X,-.055),15:axis(X,-.17-.026*np.sin(t+.7)),19:axis(X,-.23-.022*np.sin(t)),16:axis(Z,.035*np.sin(t)),20:axis(Z,-.035*np.sin(t+.3))}
 # Local relative rest followed by small authored world-neutral corrections. Descendants inherit rotation.
 for i in range(7,21):
  parent=parents[i];carry=rot[parent]*q[parent].inv();rot[i]=carry*deltas.get(i,R.identity())*q[i];fk(i)
 # Shared animation convention faces +Y, rooted approximately one metre above floor.
 turn=axis(Z,np.pi); f=[]
 for i in range(21):f.extend([*turn.apply(pos[i]-np.array([0,0,1.])),*(turn*rot[i]).as_quat()])
 frames.append([round(float(v),7) for v in f])
frames[-1]=frames[0]
path=root/'assets/animations/wilma-idle.json';path.write_text(json.dumps({'duration':6.4,'travel':0.0,'authored':'Wilma ART rest rig; original 6.4 second idle, no male clip samples','frames':frames},separators=(',',':'))+'\n')
print(path,path.stat().st_size)
