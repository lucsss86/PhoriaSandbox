"""Asset integrity, static live binding and original ZIP preservation. No Godot runtime claims."""
from pathlib import Path
import json,hashlib,zipfile,math,sys
from PIL import Image
root=Path(__file__).resolve().parents[1];base=root/'assets/skate_hud';g=json.loads((base/'geometry.json').read_text());fonts=json.loads((base/'fonts.json').read_text());report=json.loads((base/'recovery-report.json').read_text())
assert len(g)==24 and sum(map(len,g.values()))==179 and not report['errors'];assert len(list((base/'textures').glob('*.png')))==236
required={'homscoring':[2,5,18,28,33,35,37,39,41,47,59,63],'trickdisplay2':[81],'hudminimap':[2,7],'manualmeter':[2,4,7,16]}
for movie,ids in required.items():assert all(str(i) in g[movie] for i in ids)
for movie,shapes in g.items():
    for id,units in shapes.items():
        for u in units:
            assert len(u['vertices'])==len(u['uv']) and len(u['vertices'])%3==0
            assert all(math.isfinite(x) for row in u['vertices']+u['uv'] for x in row)
            if u['texture']:assert (base/'textures'/u['texture']).is_file()
for name,f in fonts.items():
    with Image.open(base/'textures'/f['atlas']) as im:
        w,h=im.size
        for glyph in f['glyphs'].values():
            x,y,gw,gh,*_=glyph
            if gw and gh:assert x>=0 and y>=0 and x+gw<=w and y+gh<=h,(name,glyph,w,h)
for path in (base/'textures').glob('*.png'):
    with Image.open(path) as im:im.verify()
with Image.open(base/'xray-film.png') as im:assert im.size==(512,512);im.verify()
mode=(root/'scripts/skate_mode.gd').read_text();touch=(root/'scripts/skate_touch.gd').read_text();editor=(root/'scripts/dedicated_editor.gd').read_text();hud=(root/'scripts/skate_original_hud.gd').read_text()
for marker in ['skate_info(0)','skate_info(1)','skate_poll()','original_hud.prepare_assets()','meat.layout(false)','original_hud.queue_redraw()','hud.visible=false','touch_hud.editor_input(event)']:
    assert marker in mode,marker
for name,bit in [('Up',1),('Down',2),('Left',4),('Right',8)]:assert f'"Gesture {name}"):bit|={bit}' in mode
for marker in ['ConfigFile.new()','cfg.save(CONFIG)','backup=profiles.duplicate(true)','"board":{},"foot":{}','_save_layout()','begin_edit()','editor_input']:
    assert marker in touch,marker
for marker in ['host.cam.global_position+=travel','host.cam.look_at(host.cam.global_position+forward','tool=="Freecam"','KEY_W','KEY_E','KEY_SHIFT']:
    assert marker in editor,marker
assert 'mode.meat' in hud and 'mode.last_trick' in hud and 'mode.packet' in hud
print('PASS: 24 retail movies, 179 geometry shapes, 236 texture/atlas PNGs, all geometry/bitmap references, X-ray film, native-state binding and layout/freecam source checks.')
if len(sys.argv)>1:
    allowed={'export_presets.cfg','scripts/dedicated_editor.gd','scripts/hall_of_meat.gd','scripts/skate_mode.gd','scripts/skate_touch.gd','scripts/studio.gd'}
    with zipfile.ZipFile(sys.argv[1]) as z:
        files=[n for n in z.namelist() if not n.endswith('/')];changed=[]
        for n in files:
            p=root/n;assert p.is_file(),n
            if hashlib.sha256(p.read_bytes()).digest()!=hashlib.sha256(z.read(n)).digest():changed.append(n)
        assert set(changed)<=allowed,changed
        print(f'PASS: {len(files)} original files retained, {len(changed)} changed; all original binary and gameplay data files identical.')
print('Godot parser/runtime and Android gameplay: NOT RUN.')
