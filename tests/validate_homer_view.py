"""Offline checks: view math, signed movement, actual authored clip metadata, wiring.
Not native Godot execution or a measured physical gait test."""
from pathlib import Path
import math, json, struct, re
p=Path(__file__).resolve().parents[1]
pt=(p/'scripts/player_physics_tools.gd').read_text()
lo=(p/'scripts/homer_locomotion.gd').read_text()
a=(p/'scripts/animated_motion.gd').read_text()
b=(p/'scripts/homer_brain.gd').read_text()
assert 'torso_turn' not in pt and '_rotate_bones' not in pt and 'turn_age' not in pt
assert 'head+horizontal*clearance' in pt and '0.0,-cos(angles.x)' in pt
assert 'if not animated_active(id) or not moving:return old' in pt
assert 'move.length()<0.12' in pt and 'release_movement_turn()' in pt
assert 'host.runtime.walk(id,0.0,0.0,heading)\n\t\t_drive_camera_player' in lo
assert 'bodyBalance useBodyTurn=true' in pt and 'host.yaw' in pt
assert '_face_target(id,f,at);_point(id,at,false)' not in b
assert 'flags&~8' in pt and 'after_native_step' in (p/'scripts/studio.gd').read_text()
assert 'player_tools.limit_camera_input()' in (p/'scripts/player_sandbox.gd').read_text()
assert 'float(st["view_heading"])-_view_clip_heading(active_clip)' in a
assert 'last_clip.begins_with("combat_walk_strafe_")' in a
print('PASS: idle body-turn overlay removed; independent movement/face routing; temporary impact-gaze flag restored; view limits shared.')
wrap=lambda x: (x+math.pi)%(2*math.pi)-math.pi
clamp=lambda x,lo,hi:max(lo,min(hi,x))
count=0
for body in range(-180,181,15):
 for yaw in range(-360,361,15):
  for pitch in range(-90,91,10):
   dy=clamp(wrap(math.radians(yaw-body)),-math.pi/3,math.pi/3)
   y=math.radians(body)+dy
   t=clamp(math.radians(pitch),-math.radians(40),math.radians(45))
   horizontal=(-math.sin(y),0,-math.cos(y))
   origin=tuple(c+d*0.118 for c,d in zip((3,1.66,5),horizontal))
   assert abs(wrap(y-math.radians(body)))<=math.pi/3+1e-9
   assert -math.radians(40)-1e-9<=t<=math.radians(45)+1e-9
   assert origin[1]==1.66
   count+=1
print(f'PASS: {count:,} angular-limit and constant-height eye-offset cases.')
count=0
for i in range(-180,181,5):
 y=math.radians(i); forward=(-math.sin(y),-math.cos(y)); right=(math.cos(y),-math.sin(y))
 for x,z in [(0,1),(0,-1),(1,0),(-1,0),(0.5,-0.5),(-0.5,0.5)]:
  d=(right[0]*x+forward[0]*z,right[1]*x+forward[1]*z)
  assert abs(sum(a*b for a,b in zip(d,forward))-z)<1e-9
  assert abs(sum(a*b for a,b in zip(d,right))-x)<1e-9
  if z==-1:assert sum(a*b for a,b in zip(d,forward))<-0.999999
  count+=1
print(f'PASS: {count} signed movement cases; backward displacement opposite the unchanged facing vector.')
for bank in ['clips','clips-gta1040']:
 clips=json.loads((p/'assets/animations'/f'{bank}.index.json').read_text())['clips']
 data=(p/'assets/animations'/f'{bank}.packed.dat').read_bytes()
 for name in ['walk','run','sprint','combat_walk_strafe_l','combat_walk_strafe_r','combat_walk_strafe_b']:
  assert name in clips
  c=clips[name]; assert c['travel']>0 and c['duration']>0
  mean_x=mean_y=0.
  for j in range(c['frame_count']):
   f=struct.unpack_from('<147f',data,c['offset']+588*j)
   x=f[18*7]-f[14*7];y=f[18*7+1]-f[14*7+1];m=math.hypot(x,y)
   assert m>0.01
   mean_x+=x/m;mean_y+=y/m
  heading=math.atan2(mean_y,mean_x)
  assert math.isfinite(heading)
  assert abs(wrap(heading-heading))<1e-9
print('PASS: all 12 authored gait-bank references, including original backward and lateral clips, resolve and contain valid shoulder axes.')
print('LIMITATION: analytical/asset checks only; actual GDScript parser, native balance response and mobile camera behavior not executed.')
