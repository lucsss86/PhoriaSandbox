#!/usr/bin/env python3
"""Rebuild lossless runtime float32 animation indexes from the retained source JSON."""
import hashlib,json,struct
from pathlib import Path
root=Path(__file__).resolve().parents[1]/'assets/animations'
for filename in ('clips.json','clips-gta1040.json'):
    p=root/filename; data=json.loads(p.read_bytes()); meta={}; packed=bytearray()
    for name,clip in data.items():
        frames=clip['frames']; assert frames and all(len(f)==147 for f in frames)
        m={k:v for k,v in clip.items() if k!='frames'}
        m.update(offset=len(packed),frame_count=len(frames));meta[name]=m
        for frame in frames:packed.extend(struct.pack('<147f',*frame))
    p.with_suffix('.packed.dat').write_bytes(packed)
    p.with_suffix('.index.json').write_text(json.dumps({'version':1,'stride':147,'byte_count':len(packed),'source_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'clips':meta},separators=(',',':')))
