#!/usr/bin/env python3
"""Packet-copy the first twenty quiet-transition sections of the supplied playlist.
MP3 is already compressed. ZIP DEFLATE preserves every copied MP3 byte; no re-encoding.
Run: python tools/build_default_ost.py /path/to/supplied.mp3 assets/ost
"""
import argparse,hashlib,json,subprocess,tempfile,zipfile
from pathlib import Path
CUTS=[0.0,102.736,264.781,882.701,1072.232,1248.960,1460.560,1642.241,1806.213,1974.447,2126.504,2237.703,2489.755,2730.395,2892.491,2984.564,3095.119,3168.222,3288.100,3413.843,3680.950]
def build(source,destination):
 destination.mkdir(parents=True,exist_ok=True)
 tracks=[]
 with tempfile.TemporaryDirectory() as tmp:
  for i,(start,end) in enumerate(zip(CUTS,CUTS[1:]),1):
   mp3=Path(tmp)/'track.mp3'
   subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-ss',str(start),'-i',str(source),'-t',str(end-start),'-map','0:a:0','-c:a','copy','-map_metadata','-1','-write_xing','0',str(mp3)],check=True)
   data=mp3.read_bytes();pack=f'track-{i:02d}.ostpack'
   pieces=[]
   for offset in range(0,len(data),10*1024*1024):
    piece=pack if len(data)<=10*1024*1024 else f'track-{i:02d}-{len(pieces)+1}.ostpack'
    with zipfile.ZipFile(destination/piece,'w',zipfile.ZIP_DEFLATED,compresslevel=9) as z:z.writestr('track.mp3',data[offset:offset+10*1024*1024])
    pieces.append(piece)
   pack=pieces[0]
   duration=float(subprocess.check_output(['ffprobe','-v','error','-show_entries','format=duration','-of','default=nw=1:nk=1',str(mp3)],text=True).strip())
   tracks.append({'id':f'default-ost-{i:02d}.mp3','name':f'Default OST {i:02d}','pack':pack,'pieces':pieces,'entry':'track.mp3','duration':duration,'source_start':start,'source_end':end,'sha256':hashlib.sha256(data).hexdigest(),'size':len(data)})
 manifest={'format':'Delirium Default OST','version':1,'source':source.name,'encoding':'MP3 packet copy; lossless ZIP compression; no re-encoding','segmentation':'First 20 sequential sections at detected quiet transitions; original song titles unavailable in the file.','tracks':tracks}
 (destination/'default.ost').write_text(json.dumps(manifest,indent=2)+'\n')
 (destination/'README.txt').write_text('Default OST\nReadable index: default.ost (JSON).\nEach .ostpack is a standard ZIP containing one MP3 stream copied without re-encoding.\nOnly the requested first twenty sections are included. Track labels are numeric because the supplied audio contains no song-title metadata.\nFades and randomized pauses are applied at playback; source audio is unchanged.\n')
 print(json.dumps({'tracks':len(tracks),'bytes':sum(p.stat().st_size for p in destination.iterdir()),'duration':CUTS[-1]}))
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('source',type=Path);p.add_argument('destination',type=Path);a=p.parse_args();build(a.source,a.destination)
