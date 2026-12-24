#!/usr/bin/env python3
"""Offline policy/source checks for Creator Hazard & Combat. Not Godot gameplay."""
from pathlib import Path
import itertools,math,re,subprocess,zipfile,zlib
p=Path(__file__).resolve().parents[1]
read=lambda n:(p/n).read_text()
a=read('scripts/delirium_awareness.gd');b=read('scripts/homer_brain.gd');s=read('scripts/studio.gd');r=read('scripts/animated_motion.gd');c=read('bridge/bridge.c')
# Execute the arithmetic of the pure GDScript avoidance function with a small translation.
body=a.split('static func avoidance_policy(speed:float,mass:float)->Vector2:',1)[1].split('\nfunc ',1)[0].strip('\n')
body=re.sub(r'var (\w+):\w+=',r'\1=',body).replace('Vector2(', 'tuple2(')
ns=dict(clampf=lambda x,l,h:min(h,max(l,x)),sqrt=math.sqrt,maxf=max,lerpf=lambda a,b,t:a+(b-a)*t,tuple2=lambda a,b:(a,b))
exec('def policy(speed,mass):\n'+body,ns);policy=ns['policy'];n=0
for mass in [1,5,10,20,30,60,100,300,1000,5000]:
 prev=0
 for i in range(201):
  speed=i/10;pace,fast=policy(speed,mass)
  assert .28-1e-9<=pace<=1.0+1e-9 and pace>=prev-1e-9
  assert fast in (0,1) and (speed<2.5 or speed>=4.0 or fast in (0,1))
  if speed>=4:assert fast and pace>=.65
  if speed<2.5:assert not fast and pace<=.6
  prev=pace;n+=1
for speed in [.7,1.5,2.5,3,4,8,15]:
 assert policy(speed,300)[0]>=policy(speed,5)[0]
print(f'PASS: {n:,} cases using the actual translated avoidance policy; pace is monotonic in speed, heavy hazards never get a slower pace.')
# Mirror the swept slab intersection arithmetic and test entry/no-hit boundaries.
def impact(point,vel,half,horizon=.75):
 enter=0.;leave=horizon
 for x,v,h in zip(point,vel,half):
  if abs(v)<.0001:
   if abs(x)>h:return math.inf
   continue
  a=(-h-x)/v;b=(h-x)/v;enter=max(enter,min(a,b));leave=min(leave,max(a,b))
  if enter>leave:return math.inf
 return enter
n=0
for x,y,h,velocity in itertools.product([.2,.4,1,2,4,8,16],[-1,0,.2,1],[.25,.5,1],[-25,-10,-4,-1,0,1,4,10,25]):
 result=impact((x,y,0),(velocity,0,0),(h,h,h));expected=0 if abs(x)<=h and abs(y)<=h else ((x-h)/-velocity if x>h and abs(y)<=h and velocity<0 else math.inf)
 if expected>.75:expected=math.inf
 assert (math.isinf(result) and math.isinf(expected)) or abs(result-expected)<1e-9,(x,y,h,velocity,result,expected)
 n+=1
print(f'PASS: {n:,} swept-OBB arithmetic cases (model), including stationary, departing, fast and out-of-path props.')
# Native activation path is restricted to the raw BodyBalance start, never pose snapping / agent replacement.
air=a.split('func _air_balance_tick(',1)[1].split('\nfunc ',1)[0]
for forbidden in ['runtime.task(', 'runtime.rearm_idle(', 'runtime.recover(', 'runtime.animated(', 'runtime.impulse(', 'runtime.animation_pose(', 'stopAllBehaviours']:
 assert forbidden not in air,forbidden
assert '_msg(id,"bodyBalance start=true")' in air and 'clampf(airborne_balance_delay,2.0,5.0)' in air and 'not runtime.task_running(id)' in air
assert 'not runtime.is_balancing(id)' in air and 'air_balance_ground' in air and 'recent_hit' in air
assert 'if _air_balance_tick(id,s,f,dt):' in a and 'if _upright_tick(id,s,f,dt):' in a
n=0
for delay,interrupted in itertools.product([2,2.5,3,3.5,4,4.5,5],[-1,30,90,150,240]):
 elapsed=0.;requested=False;requests=0
 for i in range(720):
  if i==interrupted:elapsed=0;requested=False
  if not requested:
   elapsed+=1/60
   if elapsed+1e-10>=delay:requested=True;requests+=1
  assert requests<3
 n+=1
print(f'PASS: {n} modeled upright confirmation timelines and native-only activation source checks.')
# Ordinary hits continue the combo; exceptional contacts use only localized reaction APIs.
melee=b.split('func _melee_contact(',1)[1].split('\nfunc ',1)[0]
assert 'host.runtime.impulse(target,part,hit' in melee and 'host.runtime.shot(target,part,hit' in melee
for forbidden in ['runtime.melee(', 'weapon_shot(', 'reaction_shot(', 'shot_feedback(', 'play_gun_audio(', '_voxel_hit(']:assert forbidden not in melee,forbidden
assert 'if hard and not native_busy' in melee and 'hand_speed>=4.5 and impulse.length()>=28.0' in melee
assert 'time+1.25' in melee and '_damage(target,damage*(0.22 if guard else 1.0),source,hit,reacted,part)' in melee
assert 'if interrupt_combo:queued_combat.erase(id)' in b and 'shot_reactions[id]=0.08 if blunt_reactions.has(id) else 0.35' in r
n=0
for speed,power,guard,busy in itertools.product([i/10 for i in range(151)],[0.15,.35,.55,.75,1.0],[False,True],[False,True]):
 impulse=min(62,max(3,speed*(4.5+(7-4.5)*power)));hard=not guard and speed>=4.5 and impulse>=28
 severity=min(1,max(0,(impulse-28)/34));chance=.30+(.92-.30)*severity
 assert 3<=impulse<=62 and 0<=chance<=1
 if speed<4.5 or guard or busy:assert not (hard and not busy)
 n+=1
print(f'PASS: {n:,} bounded contact/exceptional-reaction cases (model); guarded/light hits cannot request ShotTask.')
assert '_guard_target(f,forward,right,sign_value)' in b and '_guard_target(f,dir,side,-1.0)' in b
assert 'justbrace=true' in c and 'reachDistance=0.56 grabDist=0.68' in c
assert 'var compact_spacing:=0.085' in a and 'var compact_reach:=0.34' in a and 'var low_curl:=0.30' in a
assert 'var base:Quaternion=host.recovery._q(f,0)*host.recovery._q(reference,0).inverse()' in a
assert '"Predictive hazard detection / avoidance",true' in s and '"Sustained upright midair: native balance",true' in s
assert '_clear_step(p,candidate,distance)' in a and 'runtime.walk(id,0.0,pace,atan2(-direction.x,-direction.z))' in a
assert 'if (hands&1)!=0' in a and 'if (hands&2)!=0' in a
# Lexical audits and bridge symbol inventory. Not a GDScript compiler.
paths=set();methods=set(re.findall(r'\{"([a-z_]+)",\d+\}',c));used=set();files=list((p/'scripts').rglob('*.gd'))
for f in files:
 src=f.read_text();names=re.findall(r'^(?:static )?func\s+(\w+)\(',src,re.M);assert len(names)==len(set(names)),f
 paths.update(re.findall(r'(?:load|preload)\("res://([^"\n]+)"\)',src));used.update(re.findall(r'\bruntime\.([a-z_]+)\(',src))
 stack=[];quote=None;escape=False;comment=False
 for i,ch in enumerate(src):
  if comment:
   if ch=='\n':comment=False
   continue
  if quote:
   if escape:escape=False
   elif ch=='\\':escape=True
   elif ch==quote:quote=None
   continue
  if ch=='#':comment=True
  elif ch in "\"'":quote=ch
  elif ch in '([{':stack.append(ch)
  elif ch in ')]}':assert stack and stack.pop()=='([{'[')]}'.index(ch)],(f,i)
 assert not stack and quote is None,f
for path in paths:assert (p/path).exists(),path
assert not used-methods-{"has_method","save_marker","request_marker"},used-methods
print(f'PASS: {len(files)} script lexical audits, {len(paths)} resource paths and {len(used)} used bridge methods.')
def symbols(path,undefined):
 out=subprocess.check_output(['readelf','--dyn-syms','--wide',str(path)],text=True)
 return {l.split()[-1].split('@')[0] for l in out.splitlines() if len(l.split())>=8 and ('UND' in l.split())==undefined and l.split()[-1].startswith('nm_')}
imports=symbols(p/'bin/libdelirium_studio.so',True);exports=symbols(p/'bin/libdelirium_room.so',False);assert imports and not imports-exports,imports-exports
print(f'PASS: {len(imports)} native nm_ imports resolve against the shipped Delirium library.')
with zipfile.ZipFile(p.parent/'Delirium-Creator.zip') as z:
 unchanged=0;modified=[]
 for i in z.infolist():
  if i.is_dir():continue
  f=p/i.filename;assert f.is_file(),i.filename
  same=f.stat().st_size==i.file_size and zlib.crc32(f.read_bytes())==i.CRC
  if same:unchanged+=1
  else:modified.append(i.filename)
 for name in ['bin/libdelirium_room.so','bin/libdelirium_skate.so','bin/libph_euphoria_runtime.so']:
  assert name not in modified
 assert all(not n.startswith('assets/') for n in modified)
 print(f'PASS: {unchanged:,} baseline files unchanged, {len(modified)} modified, none removed; all original assets and three native runtime libraries unchanged.')
print('LIMITATION: Godot 4.4+ unavailable; live native stance activation, collision avoidance, animation/guard quality and mobile performance not tested.')
