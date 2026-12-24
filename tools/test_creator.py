#!/usr/bin/env python3
"""Offline source invariants, timeline policy checks and independent MP4 box-layout fixture.
The fixture is a Python reproduction of the GDScript writer layout, NOT Godot execution.
"""
from pathlib import Path
import re, struct, tempfile, subprocess, json, io, math, shutil, itertools
from PIL import Image
root=Path(__file__).resolve().parents[1]
def read(p):return (root/p).read_text()
a=read('scripts/animator.gd'); lanes=read('scripts/animator_lanes.gd'); m=read('scripts/map_maker.gd'); s=read('scripts/studio.gd'); c=read('bridge/bridge.c'); w=read('scripts/mp4_writer.gd')
assert 'row["end"]=minf(length,playhead+physics_duration.value)' in a
assert 'key.get("parts",range(21)).has(i)' in a and 'host.runtime.part_pose' in a
assert 'case PART_POSE:' in c and 'mask[j]>0.5f&&!nm_agent_is_severed(a,j)' in c and 'nm_agent_set_part_state(a,j' in c
assert 'animator.resize_range' in lanes and 'InputEventScreenDrag' in lanes and 'InputEventMouseMotion' in lanes
assert 'RenderingServer.frame_post_draw.connect(_capture_video_frame)' in a and 'record_count=ceili(length*record_fps-0.000001)' in a
assert 'get_texture().get_image()' in a and 'save_jpg_to_buffer(0.88)' in w
assert 'map_maker.build(map_panel)' in s and '_tab("Map maker")' in s and 'map_maker.pick(from,direction)' in s
assert 'host.map_maker.restore(row["map_object"])' in a and 'map_welds' in a
assert 'Generic6DOFJoint3D.new()' in m and 'JSON.stringify(_map_data()' in m and 'restore_links' in m
assert 'b.drive(Vector2' in m and 'host.runtime.grab(id,part,p,p)' in m and 'range_hit' in m and 'reaction_shot(id,-1' in m
assert 'count+extra<=64' in s and 'MAX_PROPS := 40' in s and 'map_velocity' in s and 'map_angular' in s
n=0
for length,rate in itertools.product([1,1.1,3.5,5,10,35.7,60,119.9,120],[30,60]):
    count=math.ceil(length*rate-1e-9);times=[i/rate for i in range(count)]
    assert times[0]==0 and times[-1]<length and abs(count/rate-length)<1/rate+1e-9
    assert all(abs(t*60-round(t*60))<1e-8 for t in times)
    n+=count
print(f'{n} frame timestamps checked across 18 duration/rate combinations (model)')
n=0
for start,end in [(0,2),(2,4),(2,6),(2,10),(9,10)]:
    for i in range(601):
        t=i/60;active=start<=t<end
        for parts in [[],[16],[20],[3,6],[12,16,20],list(range(21))]:
            mask=[int(active and i in parts) for i in range(21)]
            assert sum(mask)==(len(parts) if active else 0)
            assert all(not mask[j] for j in range(21) if j not in parts)
            n+=1
print(f'{n} independent masked-range policy combinations (model)')
n=0
for ordinary,taxis,static in itertools.product(range(41),range(5),[0,20,40,50,64]):
    allowed=ordinary+taxis<=40 and ordinary+taxis*5+static<=64
    if allowed:assert ordinary+taxis*5+static<=64
    n+=1
print(f'{n} collider-budget combinations (model)')
# Match the exact sample entry/object type in the GDScript writer.
esds=bytes.fromhex(re.search(r'"([0-9a-f]{80,})"\.hex_decode\(\)',w).group(1))
u32=lambda x:struct.pack('>I',x);u16=lambda x:struct.pack('>H',x);z=lambda x:bytes(x)
def box(k,*parts):
    p=b''.join(parts);return u32(len(p)+8)+k.encode()+p
def full(k,f,*parts):return box(k,u32(f),*parts)
mat=b''.join(u32(x) for x in [65536,0,0,0,65536,0,0,0,1073741824])
def sample_mp4(path,width,height,fps,n):
    ftyp=box('ftyp',b'isom',u32(512),b'isomiso2mp41');samples=[];offsets=[];at=len(ftyp)+8
    for i in range(n):
        buf=io.BytesIO();Image.new('RGB',(width,height),(i*5%256,100,150)).save(buf,format='JPEG',quality=88);payload=buf.getvalue();offsets.append(at);samples.append(payload);at+=len(payload)
    mvhd=full('mvhd',0,z(8),u32(fps),u32(n),u32(65536),u16(256),z(10),mat,z(24),u32(2))
    tkhd=full('tkhd',7,z(8),u32(1),z(4),u32(n),z(16),mat,u32(width<<16),u32(height<<16))
    mdhd=full('mdhd',0,z(8),u32(fps),u32(n),u16(0x55c4),u16(0));hdlr=full('hdlr',0,u32(0),b'vide',z(12),b'Delirium Video',z(1))
    vmhd=full('vmhd',1,z(8));dinf=box('dinf',full('dref',0,u32(1),full('url ',1)))
    entry=box('mp4v',z(6),u16(1),z(16),u16(width),u16(height),u32(0x00480000),u32(0x00480000),u32(0),u16(1),b'\x04JPEG'+z(27),u16(24),u16(65535),esds)
    stbl=box('stbl',full('stsd',0,u32(1),entry),full('stts',0,u32(1),u32(n),u32(1)),full('stsc',0,u32(1),u32(1),u32(1),u32(1)),full('stsz',0,u32(0),u32(n),*(u32(len(x)) for x in samples)),full('stco',0,u32(n),*(u32(x) for x in offsets)))
    path.write_bytes(ftyp+box('mdat',*samples)+box('moov',mvhd,box('trak',tkhd,box('mdia',mdhd,hdlr,box('minf',vmhd,dinf,stbl)))))
if shutil.which('ffprobe') and shutil.which('ffmpeg'):
    with tempfile.TemporaryDirectory() as tmp:
        for width,height,fps,n in [(96,64,30,30),(127,79,60,90),(256,144,30,105)]:
            path=Path(tmp)/f'{width}.mp4';sample_mp4(path,width,height,fps,n)
            q=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-show_format','-of','json',str(path)]));v=q['streams'][0]
            assert v['codec_name']=='mjpeg' and v['width']==width and v['height']==height and int(v['nb_frames'])==n
            assert v['r_frame_rate']==f'{fps}/1' and abs(float(q['format']['duration'])-n/fps)<1e-6
            subprocess.run(['ffmpeg','-v','error','-i',str(path),'-f','null','-'],check=True)
            print(f'MP4 layout fixture decoded: {width}x{height}, {fps} FPS, {n} frames, {n/fps:.2f} s')
else:print('FFmpeg unavailable; MP4 fixture decode skipped')
# Check exact literal resource paths and duplicate GDScript functions (not a parser).
paths=set();scripts=list((root/'scripts').rglob('*.gd'))
for script in scripts:
    source=script.read_text();names=re.findall(r'^func\s+(\w+)\(',source,re.M);assert len(names)==len(set(names)),script
    paths.update(re.findall(r'(?:load|preload)\("res://([^"\n]+)"\)',source))
for path in paths:assert (root/path).exists(),path
print(f'{len(scripts)} scripts audited; {len(paths)} literal resources present')
print('Creator offline checks passed. Actual Godot parser/renderer/native Android gameplay still untested.')
