from pathlib import Path
import hashlib, zipfile, sys, math, xml.etree.ElementTree as ET
root=Path(__file__).resolve().parents[1]
def src(n):return (root/'scripts'/f'{n}.gd').read_text()
assert 'PanelContainer.new()' not in src('hall_of_meat')
assert 'func score()' in src('hall_of_meat') and 'func sample(' in src('hall_of_meat')
assert 'mode.meat' in src('skate_original_hud')
for marker in ['manual_camera_input(event)','set_native_camera','manual_fingers','host._touch_zoom','host._orbit_touch']:
 assert marker in src('skate_mode')+src('studio'),marker
for marker in ['fly_pad.consume(e)','fly_pad.axis.x','fly_pad.lift','fly_pad.clear()']:
 assert marker in src('dedicated_editor'),marker
for marker in ['move_id','lift_ids','InputEventScreenDrag']:
 assert marker in src('editor_fly_pad')
for f in (root/'assets/ui/editor').glob('tool_*.svg'):ET.parse(f)
assert len(list((root/'assets/ui/editor').glob('tool_*.svg')))==9
s=src('sandbox_offboard_mode');c=src('offboard_core')
for marker in ['func leg_ik','wanted_knee','wanted_ankle','stance_surface.to_global','core.slide.length()>1.1','runtime.gta_context(id,"dive"','runtime.task(id,"relax")','runtime.message(id,"bodyBalance start=false")','physical_actor','host.recovery.feet_supported(id)']:
 assert marker in s,marker
assert 'var wanted:float=atan2(face.x,face.z)' in c and 'slide=slide.lerp' in c
assert 'runtime.part_frames(id)' in src('player_physics_tools') and 'first_person_visual_tick(delta)' in src('studio')
assert 'KEY_N:' in src('studio') and 'KEY_V:' in src('studio')
# Independently check the scalar two-link reach construction used by leg_ik.
for l1,l2 in [(0.37,0.42),(0.4,0.4),(0.26,0.5)]:
 for raw in [0.01,0.3,0.6,1.2]:
  reach=min(max(raw,abs(l1-l2)+.008),l1+l2-.008)
  along=(l1*l1-l2*l2+reach*reach)/(2*reach)
  bend=math.sqrt(max(0,l1*l1-along*along))
  assert abs(math.hypot(along,bend)-l1)<1e-8
  assert abs(math.hypot(reach-along,bend)-l2)<1e-8
for i in range(8):
 target=i*math.pi/4
 yaw=0
 for _ in range(120):
  error=(target-yaw+math.pi)%(2*math.pi)-math.pi
  yaw=(yaw+max(-5.5/60,min(5.5/60,error))+math.pi)%(2*math.pi)-math.pi
 assert abs((target-yaw+math.pi)%(2*math.pi)-math.pi)<1e-6
print('PASS: static source/asset checks, synthetic 2-link length and eight-way yaw math (not gameplay).')
if len(sys.argv)>1:
 allowed={f'scripts/{name}.gd' for name in ['dedicated_editor','hall_of_meat','mobile_controls','offboard_core','player_physics_tools','sandbox_offboard_mode','skate_mode','studio']}
 with zipfile.ZipFile(sys.argv[1]) as z:
  files=[n for n in z.namelist() if not n.endswith('/')];changed=[]
  for n in files:
   assert (root/n).is_file(),n
   if hashlib.sha256((root/n).read_bytes()).digest()!=hashlib.sha256(z.read(n)).digest():changed.append(n)
  assert set(changed)==allowed,changed
  print(f'PASS: {len(files)} original files retained; exactly {len(changed)} edited. All native binaries, original Skate HUD, combo scoring and artwork unchanged.')
print('Godot parsing/runtime: NOT RUN.')
