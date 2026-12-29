"""Offline conversion of supplied SMD clips to direct 21-part Phoria animation.
SMD archive supplied by owner; attribution in output README. No ALS runtime, no
Valve skeleton or remapping at runtime. Uses Fred's physical joint anchors.
"""
import sys, zipfile, json, pathlib, re, math, zlib
import numpy as np
from scipy.spatial.transform import Rotation as R
ROOT=pathlib.Path(__file__).resolve().parents[1]
z=zipfile.ZipFile(sys.argv[1]); prefix='gmod-animations-master/'
out=ROOT/'assets/animations/fred_sandbox'
def load(name):
 lines=z.read(prefix+name).decode().splitlines(); names={}; parents={}; frames=[]; f={}
 for line in lines[lines.index('nodes')+1:lines.index('end')]:
  a=re.match(r'\s*(\d+)\s+"([^"]+)"\s+(-?\d+)',line); i=int(a[1]); names[i]=a[2].split('.')[-1].removeprefix('Bip01_');parents[i]=int(a[3])
 for line in lines[lines.index('skeleton')+1:]:
  if line.startswith('time ') or line=='end':
   if f:frames.append((frames[-1] if frames else {}) | f);f={}
   if line=='end':break
  else:
   a=line.split()
   if len(a)==7:f[int(a[0])]=np.array(list(map(float,a[1:])))
 def world(f):
  p={};r={}
  def visit(i):
   if i in p:return
   t=f[i];a=parents[i];q=R.from_euler('xyz',t[3:])
   if a>=0:visit(a);p[i]=p[a]+r[a].apply(t[:3]);r[i]=r[a]*q
   else:p[i]=t[:3];r[i]=q
  for i in f:visit(i)
  return ({names[i]:v for i,v in p.items()},{names[i]:v for i,v in r.items()})
 return [world(f) for f in frames]
mapping=['Pelvis','L_Thigh','L_Calf','L_Foot','R_Thigh','R_Calf','R_Foot','Spine','Spine1','Spine2','Spine4','Neck1','Head1','L_Clavicle','L_UpperArm','L_Forearm','L_Hand','R_Clavicle','R_UpperArm','R_Forearm','R_Hand']
refp,refr=load('base_m/Idle_unarmed.smd')[0]
directions=['N','NE','E','SE','S','SW','W','NW']
clips={'idle':'base_m/Idle_unarmed.smd','crouch_idle':'base_m/crouch_idle.smd','jump':'GMod/jump_c.smd','fall':'GMod/jump_n.smd','land':'GMod/jump_land.smd','punch':'GMod/fists_attack_01.smd','reload':'Police_XSI/Pistol_reload.smd','shoot':'Police_XSI/Pistol_shoot_1.smd'}
for d in directions:
 for gait,stem in [('walk','Walk'),('run','run'),('crouch','crouch_walk')]:clips[gait+'_'+d]='base_m/'+stem+d+'.smd'
sources={k:load(v) for k,v in clips.items()}
# The supplied player QC defines these hold centers, not generic running poses.
stance_sources={'free':('GMod/fists_idle.smd',0),'phys':('aimlayers/aimlayer_physgun.smd',4),'gun':('9way_central/pist_base_m.smd',4),'rifle':('combine_soldier_xsi/hold_ar2.smd',0),'shotgun':('9way_central/shotgun.smd',0),'smg':('combine_soldier_xsi/hold_smg1.smd',0),'revolver':('9way_central/revo_base_m.smd',4),'rpg':('humans_sdk/Male_animations/WeaponAnims_Shared/Aim_RPG_9_directions.smd',4)}
holds={k:load(v[0]) for k,v in stance_sources.items()}
stances={k:frames[min(stance_sources[k][1],len(frames)-1)] for k,frames in holds.items()}
# QC stance-specific arms for movement and airborne activities.
variant_sources={
 'phys':{'run':('aimlayers/aimlayer_physgun_run.smd',4),'walk':('aimlayers/aimlayer_physgun_run.smd',4),'crouch':('aimlayers/aimlayer_physgun_crouch.smd',4),'jump':('aimlayers/aimlayer_physgun_crouch.smd',4)},
 'gun':{'run':('aimlayers/aimlayer_pistol_run.smd',4),'crouch':('aimlayers/aimlayer_pistol_crouch.smd',4),'jump':('9way_central/revo_crouch.smd',4)},
 'smg':{'run':('9way_central/smg1_crouch.smd',0),'walk':('9way_central/smg1_crouch.smd',0),'crouch':('9way_central/smg1_crouch.smd',0),'jump':('9way_central/smg1_crouch.smd',0)},
 'rifle':{'crouch':('combine_soldier_xsi/shoot_ar2_crouch.smd',0),'jump':('combine_soldier_xsi/shoot_ar2_crouch.smd',0)},
 'shotgun':{'run':('combine_soldier_xsi/runn_aim_sg.smd',0),'crouch':('combine_soldier_xsi/shoot_sg_crouch.smd',0)},
 'revolver':{'run':('aimlayers/aimlayer_revolver_run.smd',4),'crouch':('9way_central/revo_crouch.smd',0),'jump':('9way_central/revo_crouch.smd',4)},
 'rpg':{'crouch':('aimlayers/aimlayer_rpg_crouch.smd',4),'jump':('aimlayers/aimlayer_rpg.smd',4)}
}
def load_center(src):
 frames=load(src[0]);return frames[min(src[1],len(frames)-1)]
variants={k:{g:load_center(src) for g,src in choices.items()} for k,choices in variant_sources.items()}
shoot_sources={'gun':'GMod/attack_pistol.smd','revolver':'GMod/attack_revolver.smd','rifle':'combine_soldier_xsi/Shoot_AR2.smd','smg':'combine_soldier_xsi/Shoot_SMG1.smd','shotgun':'combine_soldier_xsi/Shoot_SG.smd','phys':'Player/HL2DM_Fire_Gravgun.smd','rpg':'humans_sdk/Male_animations/WeaponAnims_Shared/ShootRPG.smd'}
reload_sources={'gun':'Police_XSI/Pistol_reload.smd','revolver':'GMod/reload_revolver.smd','rifle':'combine_soldier_xsi/Reload_standing.smd','smg':'combine_soldier_xsi/Reload_standing.smd','shotgun':'GMod/reload_shotgun.smd'}
extra={}
for src in set(shoot_sources.values()) | set(reload_sources.values()):extra[src]=load(src)
sources['punch_left']=load('GMod/FightPose_PunchB.smd')
sources['punch']=load('GMod/FightPose_PunchA.smd')
def align(a,b):
 a=a/np.linalg.norm(a);b=b/np.linalg.norm(b);cross=np.cross(a,b);s=np.linalg.norm(cross);dot=np.clip(a@b,-1,1)
 if s<1e-7:return R.identity() if dot>0 else R.from_rotvec(np.array([0,0,math.pi]))
 return R.from_rotvec(cross/s*math.atan2(s,dot))
for profile in ['gta1040','gtaiv','original']:
 rig=json.loads((ROOT/('assets/homer-'+profile+'.json')).read_text())['build']
 pos=np.array([p['frame']['pos'] for p in rig]); rot=[R.from_quat(p['frame']['rot']) for p in rig]
 # Make reference orientation follow actual supplied source joint direction
 # while keeping exact Fred joint geometry and body dimensions.
 children={1:2,2:3,4:5,5:6,7:8,8:9,9:10,10:11,11:12,13:14,14:15,15:16,17:18,18:19,19:20}
 calibrated=[]
 for i,n in enumerate(mapping):
  q=rot[i]
  if i in children:
   j=children[i]; target=refp[mapping[j]]-refp[n]
   native=rot[i].apply(np.array(rig[j]['anchor_parent'])-np.array(rig[i]['anchor']))
   if np.linalg.norm(native)>1e-5:q=align(native,target)*q
  calibrated.append(q)
 index={}; data=[]
 for stance,hold in stances.items():
  for name,frames in sources.items():
   if name=='idle':frames=holds[stance][:128] if stance=='free' else [hold]*30
   if name=='shoot' and stance in shoot_sources:frames=extra[shoot_sources[stance]]
   if name=='reload' and stance in reload_sources:frames=extra[reload_sources[stance]]
   if name=='fall':frames=frames[13:28] if len(frames)>28 else frames
   if name=='jump':frames=frames[:18]
   if name=='land':frames=frames[:24]
   if name in ['punch','punch_left','shoot']:frames=frames[:60]
   stride=2; frames=frames[::stride]
   if len(frames)<2:frames=frames*2
   offset=len(data)
   start=frames[0][0]['Pelvis']; end=frames[-1][0]['Pelvis']
   for frame_number,(sp,sr) in enumerate(frames):
    # Remove authored linear root displacement, retaining small cyclic hip motion.
    progress=frame_number/max(1,len(frames)-1)
    drift=sp['Pelvis']-(start+(end-start)*progress)
    q=[]
    for i,n in enumerate(mapping):
     if hold and i>=13 and name not in ('idle','punch','punch_left','reload','shoot'):
      # Bake stance into each complete 21-body motion (not an overlay).
      _,hr=variants.get(stance,{}).get(name.split('_')[0],hold)
      r=sr['Spine4']*hr['Spine4'].inv()*hr[n]
     else:r=sr[n]
     q.append(r*refr[n].inv()*calibrated[i])
    centers=[np.array([np.clip(drift[0]*.0254,-.055,.055),np.clip(drift[1]*.0254,-.055,.055),pos[0,2]+(sp['Pelvis'][2]-refp['Pelvis'][2])*.0254])]
    for i in range(1,21):
     p=int(rig[i]['parent']);centers.append(centers[p]+q[p].apply(rig[i]['anchor_parent'])-q[i].apply(rig[i]['anchor']))
    # Motor owns root movement; normalize sole height in grounded clips.
    if name not in ('jump','fall'):
     feet=[]
     for i in (3,6):
      part=rig[i]; box=part.get('boxed')
      if box:reach=np.abs(q[i].as_matrix()[2])@np.array(box)
      else:reach=abs(q[i].as_matrix()[2,1])*float(part['half'])+float(part['radius'])
      feet.append(centers[i][2]-reach)
     lift=min(feet);centers=[v-np.array([0,0,lift]) for v in centers]
    f=np.concatenate([np.r_[centers[i],q[i].as_quat()] for i in range(21)])
    data.extend(f)
   index[stance+'/'+name]={'offset':offset,'count':len(frames),'fps':15,'loop':name not in ['jump','land','punch','punch_left','reload','shoot']}
 quantized=np.rint(np.array(data).reshape(-1,7)*np.array([4096]*3+[32767]*4)).clip(-32767,32767).astype('<i2')
 (out/(profile+'.bin')).write_bytes(zlib.compress(quantized.tobytes(),9))
 (out/(profile+'.json')).write_text(json.dumps(index,separators=(',',':')))
 print(profile,len(data)*4,len(index))
