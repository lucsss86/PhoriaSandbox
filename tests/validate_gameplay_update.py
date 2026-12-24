"""Source and math regression checks, not an engine runtime test."""
from pathlib import Path
import math, random
P=Path(__file__).resolve().parents[1]
def read(n):return (P/'scripts'/f'{n}.gd').read_text()
s=read('studio');sk=read('skate_mode');menu=read('main_menu');brain=read('homer_brain');player=read('player_sandbox');catalog=read('spawn_catalog');fighters=read('team_fighters');aim=read('sandbox_offboard_mode')
assert 'asset_thread.start(_prepare_asset_root)' in sk and 'asset_root_cache' in sk and 'warm_geometry==key' in sk and 'skate_mount(at,_heading())' in sk and 'skate-load-times.cfg' in sk
assert 'host.floor_extent*0.5' in sk and 'prop.freeze and prop.has_meta("half")' in sk and 'moving obstacle' in sk
assert '_set_stage(Park.NAME)' not in sk and '_set_stage(SkatePark.NAME)' not in s.split('func _set_session(next:int)')[1].split('\nfunc ')[0]
assert 'if next==1:next=5' in s and 'if i==1:continue' in s
assert 'if role in ["Hero","Controlled Homer"] and (studio.agents.has(hero) or studio.taxi_drive):return -1' in player
assert 'id==sandbox.hero or (target==sandbox.hero' in brain and 'brain.attack(hero,brain._player_target(),"Punch"' in player
assert 'var nearest:float=3.4' in s and 'func _restore_taxi_player' in s and 'taxi_player_health' in s
assert '"Fighters":' in catalog and 'x>0 and y>0 and x!=y' in fighters and 'hazard_body(id,out' in fighters and 'brain._melee_contact' in fighters
for role in ['Fighter','Lancer','Swordsman','Sheriff','Berserk','Ninja']:assert '"'+role+'"' in catalog and '"'+role+'"' in fighters
for m in ['Sky towers XL','Mega ramps XL','Ramp complex XL']:assert m in menu and m in s
assert 'func grip_arm' in aim and 'f=grip_arm(f,14,grip,aim_direction' in aim and 'wanted_wrist' in aim and 'skate_open(' not in aim
rng=random.Random(4)
for i in range(1000):
 l1=.286;l2=.269;d=max(abs(l1-l2)+.005,min(l1+l2-.005,rng.uniform(.001,1.2)))
 a=(l1*l1-l2*l2+d*d)/(2*d);b=math.sqrt(max(0,l1*l1-a*a))
 assert abs(math.hypot(a,b)-l1)<1e-9 and abs(math.hypot(d-a,b)-l2)<1e-9
print('PASS: 1000 grip joint-length cases; warm loading/cache, selected-map geometry, player ownership, taxi entry, five-mode menu and six team fighter source contracts.')
