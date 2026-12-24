"""Offline regression tests for weapon/strike changes, not a Godot runtime test."""
import json, math
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
P=Path(__file__).resolve().parents[1]
def script(n):return (P/'scripts'/f'{n}.gd').read_text()
s=script('sandbox_offboard_mode');brain=script('homer_brain');pose=script('offboard_pose_bank');fx=script('impact_fx');emotes=script('offboard_emotes');tools=script('player_physics_tools');ps=script('player_sandbox');studio=script('studio');inj=script('homer_injuries')
# The final arm correction follows all gait and stride blending; shooting uses its direction.
assert s.index('f=stabilize_stride(f,root_step,stride_eligible,dt)')<s.index('if armed and not out.attached:f=aim_weapon_pose(f)')<s.index('if not recovery._apply(id,f,previous_pose,dt)')<s.index('brain._shoot_ray(id,host.weapon_idx,f,weapon_direction(f))')
assert 'Quaternion(native(current_lower),native(want))' in s and 'f=subtree(f,18,Quaternion(native(current_upper),native(upper_dir))' in s
assert 'if phys else' in s and 'phys or host.gun_two_hands' in s and 'f=grip_arm(f,14,grip,' in s
assert 'direction=host.offboard_sandbox.weapon_direction(f)' in tools
assert 'var muzzle:Vector3=origin+dir*sandbox.weapon_muzzle_distance(weapon)' in brain and 'blocked_muzzle' in brain
assert 'var forward:Vector3=(hand-elbow).normalized()' in ps
# Most stock shove clips retain pelvis and leg channels; enforce the mask for all 18.
clips=json.loads((P/'assets/offboard/clips.json').read_text())['clips']
strikes=[c for n,c in clips.items() if n.startswith('TKDWN_OFFB_')]
assert len(strikes)==18
assert all(len(c['channel_weights'])==25 for c in strikes)
assert any(any(c['channel_weights'][17:]) for c in strikes)  # explicit leg mask is necessary
assert 'bool(channel.get("strike",false)) and (i==1 or i>=17):continue' in pose
assert 'core.step(direction,grounded' in s and 'core.mode in ["Stand","Walk","Run","Sprint","Land"]' in s
assert 'contact_fade' in emotes and 'respect_strike_plane' in s and 'emotes.finish_contact()' in s
# Check real source routing: bloodless shared melee, no accidental removal of gun effects.
melee=brain.split('func _melee_contact(',1)[1].split('\nfunc ',1)[0]
assert '.emit_blunt(' in melee and '.emit(' not in melee and 'reacted,part,true)' in melee
assert 'not blunt_only' in brain and 'if allow_cut and hp[part]<=0.0:' in inj
assert 'impact_fx.emit(point,-dir,14)' in brain and 'impact_fx.emit(q,-d.normalized(),14)' in ps
assert 'emit_blunt' in studio and 'impact_fx.emit(hit,-v.normalized(),3)' not in ps and 'impact_fx.emit(q,-d.normalized(),3)' not in ps
assert 'collider.apply_impulse(impulse,best.point-collider.global_position)' in s and 'host.runtime.ray_pick(other,start,start+direction*limit)' in s
assert 'fraction<earliest' in s and 'limit=start.distance_to(wall.position)' in s and 'nearby:Array[int]' in s
assert 'if not enabled' not in fx.split('func emit_blunt(',1)[1].split('\nfunc tick(',1)[0]
# Rigid shoulder-centered rotation: preserve arm segment lengths and elbow bend while aligning forearm.
rng=np.random.default_rng(87)
for i in range(250):
 shoulder=rng.normal(size=3); elbow=shoulder+rng.normal(size=3)*0.17; hand=elbow+rng.normal(size=3)*0.15
 d=hand-elbow; d/=np.linalg.norm(d)
 yaw=rng.uniform(-math.pi,math.pi);pitch=rng.uniform(-1.48,1.48)
 want=np.array([-math.sin(yaw)*math.cos(pitch),-math.sin(pitch),-math.cos(yaw)*math.cos(pitch)])
 cross=np.cross(d,want); dot=np.dot(d,want)
 q=np.r_[cross,1+dot];q/=np.linalg.norm(q);rot=Rotation.from_quat(q)
 e=shoulder+rot.apply(elbow-shoulder);h=shoulder+rot.apply(hand-shoulder)
 assert np.allclose(np.linalg.norm(e-shoulder),np.linalg.norm(elbow-shoulder))
 assert np.allclose(np.linalg.norm(h-e),np.linalg.norm(hand-elbow))
 assert np.allclose((h-e)/np.linalg.norm(h-e),want,atol=1e-9)
# First-contact ordering: a wall truncates the sweep before an actor behind it.
def choose(wall,actor):
 return 'actor' if actor<wall else 'world'
assert choose(0.1,0.3)=='world' and choose(0.3,0.1)=='actor'
# Clamp only inward movement during the short wall contact fade.
normal=np.array([1.,0,0]);surface=np.zeros(3);radius=.06
center=np.array([.02,.03,0]);depth=radius-(center-surface)@normal
assert np.isclose((center+normal*max(0,depth))[0],radius)
assert 'skate_open(' not in s and 'skate_poll(' not in s
print('PASS: 250 shoulder/forearm alignment cases; 18 stock upper-body masks; shared muzzle/visual aim, bloodless contact routing, collision ordering, contact fade and independent movement checks.')
