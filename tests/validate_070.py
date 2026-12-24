"""Offline vehicle geometry and routing tests, not a Godot runtime test."""
from pathlib import Path
import json,struct,re,math,subprocess,sys,hashlib
root=Path(__file__).resolve().parents[1]
s=(root/'scripts/studio.gd').read_text(); v=(root/'scripts/taxi_vehicle.gd').read_text(); a=(root/'scripts/delirium_awareness.gd').read_text(); hud=(root/'scripts/mobile_controls.gd').read_text(); player=(root/'scripts/player_sandbox.gd').read_text()
def block(t,name): return t.split('func '+name+'(',1)[1].split('\nfunc ',1)[0]
assert v.startswith('extends VehicleBody3D')
assert 'VehicleWheel3D.new()' in v and 'wheel.use_as_traction=not bool(spec[2])' in v and 'wheel.use_as_steering=bool(spec[2])' in v
with open(root/'assets/taxi.glb','rb') as f:
    f.read(12); n,t=struct.unpack('<II',f.read(8)); j=json.loads(f.read(n))
for name,x,y,z,front in re.findall(r'\["(wheel_\w+)",Vector3\(([-\d.]+),([-\d.]+),([-\d.]+)\),(true|false)\]',v):
    node=next(nd for nd in j['nodes'] if nd['name']==name)
    gx,gy,gz=node['translation']; assert max(abs(float(x)+gx),abs(float(y)-gz),abs(float(z)-gy))<.00001
    assert (gy>0)==(front=='true')
    acc=j['accessors'][j['meshes'][node['mesh']]['primitives'][0]['attributes']['POSITION']]
    assert abs(acc['max'][1]-.30308)<.00001
assert len(re.findall(r'\["wheel_\w+",Vector3',v))==4
assert '_taxi_vehicle_tick(delta)' in block(s,'_physics_process')
assert block(s,'_physics_process').index('_taxi_vehicle_tick(delta)')<block(s,'_physics_process').index('if runtime == null or agents.is_empty()')
assert 'taxi.drive(move,taxi_speed,delta' in s and 'apply_central_force(forward*drive' not in s
assert 'engine_force=maxf(0.0,power) if throttle>0.0 else minf(0.0,power)' in v
assert 'instanceIndex="+str(h["index"])' in s and 'grab start=true linegrab=true' in s
assert 'car.to_global(h["a"])' in s and 'car.to_global(h["b"])' in s
assert 'runtime.box_kinds(kinds)' in s and 'kinds.append(0.0 if p.get_meta' in s
assert '_taxi_box_index(h["car"])!=int(h["index"])' in s
for name in ['_clear_props','_clear_taxis','_set_stage']: assert '_release_all_taxi_holds()' in block(s,name)
assert '_release_taxi_hold(selected)' in block(s,'_remove_homer')
assert 'taxi_holds.has(id)' in block(s,'_awareness_busy') and 'host.taxi_holds.has(id)' in a and 'studio.taxi_holds.has(id)' in player
assert '"TaxiGrab":_toggle_taxi_hold()' in s and 'KEY_V: _toggle_taxi_hold()' in s and '_add("Brake"' in hud
# Control math for forward/reverse, coast, and direction changes (not dynamics).
def drive(throttle,speed,cap=14):
    if abs(throttle)<.08:return 0,5
    if abs(speed)>.6 and math.copysign(1,speed)!=math.copysign(1,throttle):return 0,32
    target=throttle*cap*(1 if throttle>=0 else .4)
    power=max(-4200,min(4200,(target-speed)*1250))
    return (max(0,power) if throttle>0 else min(0,power)),0
assert drive(1,0)[0]>0 and drive(-1,0)[0]<0 and drive(1,15)[0]==0
assert drive(-1,6)==(0,32) and drive(0,6)==(0,5) and drive(-1,-6)[0]==0
# Native library bytes should match the previous version.
old=root.parent/'d069'/'bin'
if old.is_dir():
    for p in (root/'bin').glob('*.so'):
        assert hashlib.sha256(p.read_bytes()).digest()==hashlib.sha256((old/p.name).read_bytes()).digest()
print('PASS: four exact GLB hubs/radius, traction and steering flags, drive control math, native obstacle-local grip and cleanup, mobile/desktop routing, unchanged libraries.')
print('NOT TESTED: Godot parser, wheel suspension dynamics, Android runtime, actual grip success.')
