exec(open('tests/wilma_wall_music_results/test_wall.py').read().split('for wall_y')[0])
import numpy as np
from scipy.spatial.transform import Rotation as R
w=fn('nm_world_create',P)();ok(fn('nm_world_add_floor',I,P,F,F,F,F)(w,0,0,0,60));a=fn('nm_agent_create',P,P,V,F,F)(b,None,0,1);actors=(P*1)(a);ok(fn('nm_agent_task_balance',I,P,P,S,V)(a,w,b'*',None));ok(fn('nm_agent_network_enable',I,P,I)(a,1));ok(fn('nm_agent_hazard_awareness',I,P,I,I)(a,1,1));frames=(F*147)();h=(F*8)();n=(F*12)();setbox=fn('nm_world_set_boxes',I,P,V,I);spinbox=fn('nm_world_set_box_spins',I,P,V,I);kind=fn('nm_world_set_box_kinds',I,P,C.POINTER(I),I)
def frame():read(a,frames,21);return np.array(frames).reshape((21,7))
def unit(x):return x/max(1e-8,np.linalg.norm(x))
def forward(f):return unit(np.cross([0,0,1],f[18,:3]-f[14,:3]))
for i in range(120):ok(step(w,actors,1,1/60,1))
f=frame();headlocal=R.from_quat(f[12,3:]).inv().apply(forward(f));chest=(f[14,:3]+f[18,:3])/2;FWD=forward(f);RIGHT=unit(f[18,:3]-f[14,:3]);print('chest',chest,'forward',FWD,'right',RIGHT)
basehead=R.from_quat(f[12,3:]);baserel=R.from_quat(f[10,3:]).inv()*basehead; torso_base=R.from_quat(f[0,3:]).inv()*R.from_quat(f[10,3:]); basepelvis=R.from_quat(f[0,3:])
last=None;stats=[]
for t in range(300):
 th=.65+.12*math.sin(t*.08);dist=.68 if t<120 else min(3.0,.68+(t-120)*.035)
 pos=chest+dist*(FWD*math.cos(th)+RIGHT*math.sin(th))+np.array([0,0,.03]);v=(pos-last)*60 if last is not None else np.zeros(3);last=pos.copy()
 ok(setbox(w,(F*13)(*pos,0,0,0,1,.12,.12,.12,*v),1));ok(spinbox(w,(F*3)(0,0,0),1));ok(kind(w,(I*1)(1),1));ok(step(w,actors,1,1/60,1));f=frame()
 rel=R.from_quat(f[10,3:]).inv()*R.from_quat(f[12,3:]);angle=np.linalg.norm((rel*baserel.inv()).as_rotvec());stats.append(angle)
 if t%30==0:print('step',t,'distance',round(dist,2),'speed',round(np.linalg.norm(v),2),'relative head rotation',round(angle,3))
near=float(np.mean(stats[70:120]));far=float(np.mean(stats[215:265]));print('near',near,'far',far);assert near>.35 and far<near*.45,(near,far);print('RESULT distance-based gaze fade passed');fn('nm_agent_destroy',None,P)(a);fn('nm_world_destroy',None,P)(w);fn('nm_build_destroy',None,P)(b)
