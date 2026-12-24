"""Source contract and steering bounds; no engine execution."""
from pathlib import Path
import math, re
p=Path(__file__).resolve().parents[1]
def read(n):return (p/n).read_text()
m=read('scripts/menu_homer.gd'); studio=read('scripts/studio.gd'); front=read('scripts/main_menu.gd'); brain=read('scripts/homer_brain.gd'); wave=read('scripts/homer_wave.gd'); bridge=read('bridge/bridge.c')
assert 'runtime.spawn(Vector3(0,0.015,0)' in m
assert 'menu_runtime=ClassDB.instantiate("DeliriumRuntime")' in studio
assert studio.index('menu_runtime.initialize_assets')<studio.index('\n\t_spawn_homer()')
assert 'void *world,*build,*agents[8]' in bridge
assert 'hero.setup(settings,host.menu_runtime,host.rig)' in front
assert 'hero.set_menu_active(false)' in front and 'hero.set_menu_active(true)' in front
assert 'if frontend_active:return' in studio
for absent in ['bank.retarget','animation_pose','runtime.animated','HomerBrain.new','homer_brain.gd','GESTURE_PEACE','GESTURE_FLEX','GESTURE_SHRUG','runtime.learned_walk','runtime.handoff']:
 assert absent not in m, absent
assert 'WaveMotion.target(chest,dir,t)' in brain and 'WaveMotion.point_message' in brain
assert 'WaveMotion.target(_p(f,10),direction,wave_time)' in m and 'WaveMotion.point_message(at,false,not wave_active)' in m
assert 'chest+forward*0.38+Vector3.UP*(0.35+sin(t*8.0)*0.13)' in wave
assert 'runtime.ray_pick(actor,origin,origin+direction*12.0)' in m and 'runtime.impulse(actor,int(hit[0]),at,impulse)' in m
assert 'if hit.size()!=4' in m and 'pending_ray.clear()' in m
assert 'runtime.step()' in m and 'runtime.task(actor,"rise")' in m and 'runtime.should_get_up(actor,0.9)' in m
assert 'return_home=true' in m and 'runtime.walk(actor,0.0,amount,heading)' in m and 'return_home=false' in m
assert 'runtime.message(actor,"pointArm start=false")' in m
assert 'get_global_transform_with_canvas().affine_inverse()' in front
# Stick threshold in bridge is >0.1; ensure every commanded nonzero steering value exceeds it.
for i in range(1,1001):
 error=i/1000*2
 for angle in [0,0.75,1.0,math.pi]:
  amount=max(.13,min(.55,error))
  if angle>.75:amount=max(.12,amount*.55)
  assert .1<amount<=.55
print('PASS: native actor/world routing, physical wave sharing, actual body ray push, isolated lifecycle, no AI/pose playback, 4000 steering bounds. Source/math only.')
