import hashlib, sys, zipfile
from pathlib import Path
old, new = map(Path, sys.argv[1:3])
with zipfile.ZipFile(old) as base, zipfile.ZipFile(new) as result:
    assert result.testzip() is None
    before, after = set(base.namelist()), set(result.namelist())
    removed = [n for n in before-after if not n.endswith('/')]
    assert not removed, removed
    binaries=[n for n in before if n.lower().endswith(('.so','.dll','.dylib','.a','.exe'))]
    for n in binaries:
        assert hashlib.sha256(base.read(n)).digest()==hashlib.sha256(result.read(n)).digest(),n
    for n in ['scripts/complex_mechanisms.gd','tests/complex_mechanisms_smoke.gd','README-COMPLEX-MECHANISMS.md']:
        assert n in after
    changed=sorted(n for n in before&after if not n.endswith('/') and base.getinfo(n).CRC!=result.getinfo(n).CRC)
    print('Archive CRC check passed; original files retained; native binaries identical:',len(binaries))
    print('Changed original files:',changed)
    studio=result.read('scripts/studio.gd').decode()
    assert 'mechanisms.tick(delta)' in studio and 'mechanisms.pick(object_hit,best_id,closest)' in studio
    assert 'mechanisms.build(_tab("Complex Mechanisms"))' in studio
    assert 'shoulder_offset' in studio
    brain=result.read('scripts/homer_brain.gd').decode()
    assert 'host.mechanisms.ai_decide(id,self)' in brain
    assert '"Toolgun"' in result.read('scripts/sandbox_offboard_mode.gd').decode()
    print('Static integration checks passed; not Godot execution.')
