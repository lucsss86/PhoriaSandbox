from pathlib import Path
import json, struct, math, re
root=Path(__file__).resolve().parents[1]
asset=root/'assets/offboard'
meta=json.loads((asset/'index.json').read_text()); raw=(asset/'points.f32').read_bytes(); clips=meta['clips'];offset=0
assert meta['stride']==72 and len(meta['bones'])==24 and len(clips)==130
for clip,c in clips.items():
    assert c['offset']==offset and c['frames']>0 and c['fps']>0
    offset+=c['frames']*72*4
assert offset==len(raw)
assert all(math.isfinite(x[0]) for x in struct.iter_unpack('<f',raw))
for name in ['NB_STAND_0_CYC','NB_WALK_FWD_CYC','NB_RUN_FWD_CYC','NB_SPRINT_FWD_CYC','JNB_RUN_FWD_0_TO_BIG_FWD_25','JNB_STAND_0_TO_BIG_FWD_0','NB_LAND_BIG_FWD_25_INTO_RUN_FWD','NB_LAND_BIG_GRND_0_INTO_STAND','G_BODYTWEAK_NB_CYC_CANNONBALL']:
    assert name in clips,name
studio=(root/'scripts/studio.gd').read_text(); player=(root/'scripts/player_sandbox.gd').read_text(); mode=(root/'scripts/sandbox_offboard_mode.gd').read_text(); core=(root/'scripts/offboard_core.gd').read_text()
assert '"Skate 3","Sandbox Player Mode"' in studio and 'next in [1,2,5]' in studio
assert 'studio.offboard_sandbox.tick(move,dt)' in player and 'studio.session_mode!=5' in player
assert 'host.recovery.active(id)' in mode and 'recovery.states[id]={"kind":"offboard"' in mode
assert '1.0-phase if reverse else phase' in core
assert 'skate_open' not in mode and 'skate_step' not in mode and 'skate_mount' not in mode
for curve in re.findall(r'curve\("([^"\n]+)"',core):assert curve in json.loads((asset/'tuning.json').read_text()),curve
print('PASS: 130 indexed clips including rig reference; complete finite FK bank; required locomotion, jump, landing and gesture samples; static mode routing and curve references.')
print('NOTE: static checks only, not a Godot parser, gameplay test or retail parity test.')
