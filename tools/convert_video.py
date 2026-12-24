#!/usr/bin/env python3
"""Convert an exported Delirium MJPEG MP4 to widely supported H.264 MP4.
Requires FFmpeg with libx264. The original file is never overwritten.
"""
import argparse, pathlib, shutil, subprocess
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('input',type=pathlib.Path);p.add_argument('output',type=pathlib.Path,nargs='?')
a=p.parse_args();src=a.input;dst=a.output or src.with_name(src.stem+'-h264.mp4')
if not src.is_file():p.error('Input MP4 does not exist')
if src.resolve()==dst.resolve():p.error('Use a different output path')
if not shutil.which('ffmpeg'):p.error('Install FFmpeg first')
subprocess.run(['ffmpeg','-hide_banner','-n','-i',str(src),'-map','0:v:0','-vf','pad=ceil(iw/2)*2:ceil(ih/2)*2','-c:v','libx264','-preset','medium','-crf','19','-pix_fmt','yuv420p','-movflags','+faststart',str(dst)],check=True)
