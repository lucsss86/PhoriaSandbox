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
last=None; stats=[]
for t in range(380):
 if t<120:
  th=-.2+1.0*math.sin(t/120*math.pi/2);pos=chest+.70*(FWD*math.cos(th)+RIGHT*math.sin(th))+np.array([0,0,.12]);
 elif t<210:
  th=.8+.14*math.sin(t*.08);pos=chest+.69*(FWD*math.cos(th)+RIGHT*math.sin(th))+np.array([0,0,.12-(t-120)*.0055]);
 elif t<250:
  th=.8;pos=chest+.69*(FWD*math.cos(th)+RIGHT*math.sin(th))+np.array([0,0,-.37]);
 else:pos=last.copy()
 v=(pos-last)*60 if last is not None else np.zeros(3);last=pos.copy()
 ok(setbox(w,(F*13)(*pos,0,0,0,1,.12,.12,.12,*v),1));ok(spinbox(w,(F*3)(0,0,0),1));ok(kind(w,(I*1)(1),1));ok(step(w,actors,1,1/60,1));f=frame();ok(net(a,n,12));ok(status(a,h,8));
 rel=R.from_quat(f[10,3:]).inv()*R.from_quat(f[12,3:]);head_angle=np.linalg.norm((rel*baserel.inv()).as_rotvec());head=R.from_quat(f[12,3:]).apply(headlocal);gaze=unit(pos-f[12,:3]);ch=forward(f);torso=math.atan2(np.cross(FWD,ch)[2],np.dot(FWD,ch));curl=math.asin(np.clip(unit(f[10,:3]-f[0,:3])[2],-1,1));local_torso=R.from_quat(f[0,3:]).inv()*R.from_quat(f[10,3:]); torso_vec=basepelvis.apply((local_torso*torso_base.inv()).as_rotvec()); pitch=float(torso_vec@RIGHT); stats.append([t,head_angle,float(head@gaze),float(ch@gaze),torso,curl,n[2],n[3],h[1],h[3],pitch])
 if t%20==0:print('t',t,'head angle',round(head_angle,2),'gaze vs body',round(head@gaze,2),round(ch@gaze,2),'yaw',round(torso,2),'curl',round(curl,2),'spine pitch',round(pitch,3),'arms',round(n[2],2),round(n[3],2),'hazard',h[1],round(h[3],2))
a1=np.array(stats);print('seen arms',np.max(a1[:,6:8]),'head angle mid',a1[100:200,1].mean(),'last',a1[-30:,1].mean(),'yaw',a1[:,4].min(),a1[:,4].max(),'curl',a1[:,5].min(),a1[:,5].max());balance=fn('nm_agent_is_balancing',I,P)(a);print('balance',balance);assert np.max(a1[:,6:8])>.15;assert a1[100:200,1].mean()>.4;assert a1[230:265,1].mean()>.35;assert a1[-30:,1].mean()<a1[100:200,1].mean()*.45;assert np.min(a1[:,4])<-.08;assert balance==1;front=float(a1[40:100,10].mean());low=float(a1[165:205,10].mean());print('Upper spine pitch front/low:',front,low);assert low<front-.025,(front,low,'downward curl too small');print('RESULT orbiting prop brace, head retention, fade, torso turn, downward curl and balance passed');fn('nm_agent_destroy',None,P)(a);fn('nm_world_destroy',None,P)(w);fn('nm_build_destroy',None,P)(b)
