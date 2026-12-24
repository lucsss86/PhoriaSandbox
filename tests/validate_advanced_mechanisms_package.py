import sys, zipfile, hashlib
from pathlib import Path
base, result = map(Path, sys.argv[1:3])
with zipfile.ZipFile(base) as a, zipfile.ZipFile(result) as b:
    assert b.testzip() is None
    old, new = set(a.namelist()), set(b.namelist())
    assert not [n for n in old-new if not n.endswith('/')]
    bins = [n for n in old if n.lower().endswith(('.so','.dll','.dylib','.a','.exe'))]
    for n in bins: assert hashlib.sha256(a.read(n)).digest() == hashlib.sha256(b.read(n)).digest(), n
    read = lambda name: b.read('scripts/'+name+'.gd').decode()
    adv, mech, off, studio, mobile, fp, cat = [read(n) for n in ('advanced_mechanisms','complex_mechanisms','sandbox_offboard_mode','studio','mobile_controls','player_physics_tools','spawn_catalog')]
    for item in ('Ride seat','Seat steering','Steering wheel','Turbine','Jet engine','Exoskeleton','Robot controller','Walking turret','Proximity trap'):
        assert f'"{item}"' in adv, item
    assert 'advanced.tick_module(m,a,b,input,dt)' in mech
    assert 'advanced.assemble_walker(body,m)' in mech and 'FLAG_ENABLE_MOTOR' in adv
    assert 'offboard_special' in off and '_special_tick(id,move,dt)' in off and 'r._apply(id,f,special_pose_frames,dt)' in off
    assert 'KEY_F8' in studio and 'KEY_F7' in studio and 'KEY_K: _toggle_taxi_drive()' in studio
    assert '"Fly"' in mobile and '"Ride"' in mobile and 'maxf(base_camera_fov,70.0)' in studio
    assert 'not off.special_pose' in fp
    for prop in ('Vehicle chassis','Robot chassis','Robot limb','Exoskeleton frame','Tire','Seat','Turbine housing','Jet nozzle'):
        assert prop in studio and prop in cat
    print(f'PASS: archive CRC, all original files retained, {len(bins)} native binaries identical, source integration markers verified.')
    print('No Godot runtime test performed.')
