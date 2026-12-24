"""Source-level regressions and camera vector checks, not a Godot runtime test."""
from pathlib import Path
import math
s=(Path(__file__).resolve().parents[1]/'scripts/studio.gd').read_text()
def block(name):
    return s.split('func '+name+'(',1)[1].split('\nfunc ',1)[0]
assert '_set_tool' not in block('_toggle_camera') and '_end_pointer' not in block('_toggle_camera')
assert 'sandbox.freeze_target' not in block('_unhandled_input').split('if event is InputEventMouseButton',1)[1]
assert 'orbit_mouse=true' in block('_unhandled_input')
m=block('_desktop_owned_input')
assert 'if mouse_down:pointer=event.position' in m and 'if orbit_mouse:_orbit_touch(event.relative)' in m
assert 'MOUSE_BUTTON_LEFT and mouse_down' in m and 'MOUSE_BUTTON_RIGHT and orbit_mouse' in m
assert '_desktop_owned_input(event)' in block('_input')
t=block('_input')
assert 'pending_touch<0 and not queued_pointer' in t and '"multi"' not in t
assert 'if id==grab_touch or id==pending_touch:' in t and 'active.size()==1' in t
assert 'tool not in ["Grab","Camera"]' in t and 'not event.canceled' in t
assert 'id!=grab_touch and id!=pending_touch' in block('_free_touch_ids')
assert 'queued_ray_direction=cam.project_ray_normal' in block('_begin_pointer')
assert '_pick_pointer(queued_ray_origin,queued_ray_direction)' in block('_physics_process')
assert 'pitch+relative.y' in block('_orbit_touch')
for p in [-1.1,-.5,0,.5,1.1]:
    for y in [-10,10]:
        next_p=max(-1.48,min(1.48,p+y*.006))
        assert (-math.sin(next_p)>-math.sin(p))==(y<0)
assert 'mouse_down=false;orbit_mouse=false' in block('_notification')
print('PASS: independent desktop button ownership and releases; touch grab and camera routing; tap during orbit; input-time pick ray; pitch sign and focus cleanup (static/math only).')
