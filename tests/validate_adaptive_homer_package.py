import sys,zipfile,hashlib,io,wave
from pathlib import Path
base,new=map(Path,sys.argv[1:3])
with zipfile.ZipFile(base) as a,zipfile.ZipFile(new) as b:
    assert b.testzip() is None
    old=set(a.namelist()); assert not [n for n in old-set(b.namelist()) if not n.endswith('/')]
    bins=[n for n in old if n.lower().endswith(('.so','.dll','.dylib','.a','.exe'))]
    for n in bins: assert hashlib.sha256(a.read(n)).digest()==hashlib.sha256(b.read(n)).digest(),n
    def read(name):return b.read('scripts/'+name+'.gd').decode()
    brain=read('homer_brain');sit=read('homer_situations');fx=read('sandbox_weapon_fx');player=read('player_sandbox');off=read('sandbox_offboard_mode');studio=read('studio')
    for marker in ['situations.observe(id,b,p)','situations.clear()','situations.forget(id)','sandbox.weapon_interval','lost_view','threats.surrendering(target)']:assert marker in brain,marker
    for marker in ['ConfigFile.new()','homer_experience_v1.cfg','_learn(id,category','Observed ','_social','Disbelief']:assert marker in sit,marker
    for marker in ['OmniLight3D.new()','BLEND_MODE_ADD','AudioStreamPlayer3D.new()','SUPPORTED']:assert marker in fx,marker
    assert 'weapon_fx.flash(id,origin,dir,name)' in player and 'weapon_fx.audio(origin,family' in player
    assert 'weapon_fx.pulse(actor)' in off and 'weapon_interval(host.weapon_idx)' in off
    assert 'KEY_F6:_cycle_sandbox_weapon()' in studio and 'sandbox_weapon_picker.add_item' in studio
    hashes=set()
    for family in ['pistol','smg','rifle','shotgun','heavy']:
        for v in range(3):
            audio=b.read(f'assets/sfx/gun_{family}_{v}.wav');hashes.add(hashlib.sha256(audio).hexdigest())
            with wave.open(io.BytesIO(audio)) as wav:
                assert wav.getframerate()==44100 and wav.getsampwidth()==2 and wav.getnchannels()==1 and wav.getnframes()>15000
    assert len(hashes)==15
    print(f'PASS: archive CRC, {len(bins)} native binaries identical, original files retained, 15 distinct valid PCM sounds, source integration markers.')
    print('Godot parser/runtime and gameplay NOT tested.')
