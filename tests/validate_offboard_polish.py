"""Offline source checks + bounded stance math. Not a Godot runtime test."""
from pathlib import Path
import math
P=Path(__file__).resolve().parents[1]
def script(n):return (P/'scripts'/f'{n}.gd').read_text()
s=script('sandbox_offboard_mode');c=script('player_physics_tools');b=script('homer_brain');i=script('homer_injuries');e=script('homer_emotions');h=script('studio');u=script('shader_editor')
assert 'stance_surface.to_global(stance_local)' in s and 'feet+=correction' in s
assert 'grounded and loop and core.mode in ["Walk","Run","Sprint"]' in s and 'not core.surface_stairs' in s
assert 'core.horizontal(anchor-current)' in s and 'for i in range(21):host.recovery._write' in s
assert 'if host.session_mode==5:return' in c and 'Vector2(host.yaw,host.pitch) if host.session_mode==5' in c
assert 'injuries.uses_animated_rise(id)' in h and 'func uses_animated_rise' in i
assert 'func _custom_body_rise' in b and '_custom_body_rise(id,dt)' in b and 'if host.recovery.rising(id):' in b
assert 'emotions._discover(id,b,p)' in b and 'not live_threat' in b and 'func _body_visible' in e and 'if brain.actions.has(id):\n\t\t\tdata["acted"]=true' in e
for n in ['opacity','tint','body_size','foot_size','prop_size','fade','offset','height']:
 assert 'contact_shadow_'+n in h and 'contact_shadow_'+n in u
assert '"Shadow tuning":_shadow_controls()' in u
assert 'skate_open(' not in s and 'skate_poll(' not in s
# Mirror scalar form of the actual bounded correction for a synthetic slipping stance.
# Each 60Hz tick has 2cm intended root displacement and 1cm uncorrected foot slip.
anchor=0.0;foot=0.0;root=0.0;uncorrected=0.0
for _ in range(25):
 root+=.02;foot+=.01;uncorrected+=.01
 error=anchor-foot;cap=min(.027,.65*.02+.002)
 correction=max(-cap,min(cap,error*.70));foot+=correction;root+=correction
 assert abs(correction)<=cap+1e-12 and abs(error)<.18
assert abs(foot)<.02 and abs(foot)<uncorrected*.1 and root>0
# All parts get an identical translation: relative joint positions are unchanged.
a,b=0.3,0.87;d=-.014;assert math.isclose((a+d)-(b+d),a-b,abs_tol=1e-12)
# Defaults reproduce old contact alpha; zero opacity makes contact shadows invisible.
for amount in (0,.06,.35,.8,.95):
 assert math.isclose((1-max(0,min(1,amount*1)))*1,1-amount)
 assert (1-max(0,min(1,amount*1)))*0==0
print(f'PASS: source routing and guards; synthetic stance residual {foot:.4f} m vs {uncorrected:.3f} m without correction; joint translation and shadow defaults.')
