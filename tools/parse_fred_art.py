from pathlib import Path
import struct,json,math
p=Path(__file__).resolve().parents[1];d=(p/'assets/gtaiv/Fred.art').read_bytes();rig=json.loads((p/'assets/homer-original.json').read_text());e='<' if d[8]==7 else '>'
class S:
 def __init__(self,pos):self.p=pos
 def tag(self):return d[self.p]&127
 def take(self,tag,n,align=False):
  if self.tag()!=tag:raise ValueError()
  if align and d[self.p]&128:
   r=(self.p-3+1)%4
   if r:self.p+=4-r
  a=self.p+1;self.p=a+n
  if self.p>len(d):raise ValueError()
  return d[a:self.p]
 def u(self,k=3):return struct.unpack(e+'I',self.take(k,4,True))[0]
 def f(self):return struct.unpack(e+'f',self.take(5,4,True))[0]
 def v(self):return struct.unpack(e+'3f',self.take(16,12,True))
 def m(self):return struct.unpack(e+'16f',self.take(22,64,True))
 def byte(self,k):return self.take(k,1)[0]
 def string(self):
  n=struct.unpack(e+'I',self.take(7,4))[0];a=self.p;self.p+=n
  if self.p>len(d):raise ValueError()
  return d[a:self.p]
joints=[];last=0
for i in range(3,len(d)-5):
 if i<last or d[i]&127!=7:continue
 try:
  s=S(i);name=s.string();assert 2<=len(name)<40 and name[-1]==0 and all(c in b'abcdefghijklmnopqrstuvwxyz0123456789_' for c in name[:-1]);idx=s.u();s.u();kind=s.byte(1);three=kind==0x33;vs=[];flags=[]
  while s.tag()==16:vs.append(s.v())
  while s.tag()==2:flags.append(s.byte(2))
  assert len(vs)>=2;blob=s.string();f=lambda k:struct.unpack(e+'f',blob[k:k+4])[0]
  j=dict(name=name[:-1].decode(),index=idx,three=three,pos=vs[0],twist_axis=vs[1],lean_axis=vs[2] if three and len(vs)>2 else [0,0,0],limits=[[f(12),f(16)],[f(20),f(24)],[f(28),f(32)]] if three else [[f(8),f(12)],[0,0],[0,0]],flip=[bool(v) for v in blob[8:11]] if three else [False]*3,muscle_stiffness=f(56 if three else 20),damping=f(60 if three else 24),strength=f(64 if three else 28),max_torque=[f(48),f(52)] if three else [f(16),0],centred=bool(flags and flags[0]));joints.append(j);last=s.p
 except (ValueError,IndexError,AssertionError,struct.error):pass
joints.sort(key=lambda j:j['index']);print('joints',len(joints),[(j['name'],j['strength'],j['damping']) for j in joints]);assert len(joints)==20 and [j['name'].replace('clavicle_jnt_','clavicle_') for j in joints]==[j['name'] for j in rig['joints']]
s=S(last);n=s.u();pairs=[[s.u(),s.u()] for _ in range(n)];print('pairs',n);assert all(0<=x<21 for pair in pairs for x in pair)
for part,build in zip(rig['parts'],rig['build']):
 name=part['name'].encode()+b'\0';pat=bytes([7 if e=='<' else 135])+struct.pack(e+'I',len(name))+name;s=S(d.index(pat));s.string();s.string();s.byte(2)
 for _ in range(5):s.f()
 m=s.m();mass=s.f();m=s.m();assert math.isfinite(mass) and mass>0;part['frame']=[m[i:i+3] for i in (0,4,8,12)];part['mass']=mass;build['mass']=mass
rig['joints']=joints;rig['self_collision']=pairs
(p/'assets/homer-gtaiv.json').write_text(json.dumps(rig,separators=(',',':')));print('masses', [v['mass'] for v in rig['parts']])
