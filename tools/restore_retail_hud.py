#!/usr/bin/env python3
"""Recover original Skate 3 HUD artwork from a local retail data archive.
GEO/APT/RW4 parsing follows Delirium v0.9.3 skate_hud_files.rs (GPL-3.0).
Does not run APT scripts or invent native score/analog values.
"""
from prepare_skate import archive,big,contents,be32
from pathlib import Path
from PIL import Image
import struct,json,re,sys,math,hashlib
U=be32
F=lambda b,o:struct.unpack_from('>f',b,o)[0]

def tiled(x,y,w,k):
    off=(((x>>5)+(y>>5)*((w+31)//32))<<(k+7));micro=((x&7)+((y&14)<<2))<<k
    off+=((micro&~15)<<1)+(micro&15)+((y&1)<<4)
    return (((off&~511)<<3)+((y&16)<<7)+((off&448)<<2)+(((((y&8)>>2)+(x>>3))&3)<<6)+(off&63))>>k

def decode(raw,at,n,info):
    a,b,c=struct.unpack_from('>III',raw,info+28);w=(c&8191)+1;h=((c>>13)&8191)+1;fmt=b&63;tile=bool(a&0x80000000);pitch=((a>>22)&511)*32
    bs,bpb={18:(4,8),19:(4,16),20:(4,16),6:(1,4)}[fmt];bw=(w+bs-1)//bs;bh=(h+bs-1)//bs;stride=max(bw,(pitch+bs-1)//bs);width=((w+(127 if bs==4 else 31))//(128 if bs==4 else 32))*(128 if bs==4 else 32)//bs
    d=raw[at:at+n];lin=bytearray(bw*bh*bpb)
    for y in range(bh):
        for x in range(bw):
            off=(tiled(x,y,width,bpb.bit_length()-1) if tile else y*stride+x)*bpb
            z=d[off:off+bpb];assert len(z)==bpb,(w,h,off,n)
            if bs==4:z=b''.join(z[i:i+2][::-1] for i in range(0,bpb,2))
            else:z=bytes((z[1],z[2],z[3],z[0])) # ARGB => RGBA
            o=(y*bw+x)*bpb;lin[o:o+bpb]=z
    if bs==1:return Image.frombytes('RGBA',(w,h),bytes(lin))
    return Image.frombytes('RGBA',(bw*4,bh*4),bytes(lin),'bcn',{18:1,19:2,20:3}[fmt]).crop((0,0,w,h))

def rw4(raw):
    assert raw[:8]==b'\x89RW4xb2\0';n,dct,hdr=(U(raw,i) for i in (32,48,68));es=[(U(raw,dct+i*24),U(raw,dct+i*24+8),U(raw,dct+i*24+20)) for i in range(n)]
    toc=next(e[0] for e in es if e[2]==0xeb000b);count=U(raw,toc);items=U(raw,toc+4)
    for i in range(count):
        at=toc+items+i*24;k=U(raw,at+20)
        if not 0<k<len(es):continue
        name=raw[toc+U(raw,at):].split(b'\0',1)[0].decode(errors='replace');p,ln,_=es[k-1]
        yield name,decode(raw,p+hdr,ln,es[k][0])

def bitmap_ids(a,k):
    root=U(k,20)+16;assert U(a,root-16)==9
    count,table=U(a,root+12),U(a,root+16);out={}
    for i in range(count):
        pos=U(a,table+i*4)
        if pos and U(a,pos)==7:out[i]=U(a,pos+16)
    return out

def geo(raw,ids,tex):
    out={}
    for i in range(U(raw,4)):
        s=U(raw,8+i*4)
        if not s:continue
        id,n=U(raw,s),U(raw,s+4);units=[]
        for k in range(n):
            u=U(raw,s+8+k*4);kind=U(raw,u);color=[F(raw,u+j*4) for j in range(1,5)];m=[F(raw,u+24+j*4) for j in range(6)];p=U(raw,u+48);vertices=[list(struct.unpack_from('>ff',raw,u+52+j*8)) for j in range(p*3)];uv=[[0,0] for _ in vertices];file=''
            if kind==0:continue
            if kind in (2,3):
                file,w,h=tex[ids[U(raw,u+20)]];uv=[[(m[0]*x+m[2]*y+m[4])/w,(m[1]*x+m[3]*y+m[5])/h] for x,y in vertices]
            units.append(dict(texture=file,color=color,vertices=vertices,uv=uv,render_type=kind))
        out[str(id)]=units
    return out

def font(raw,atlas):
    txt=raw.decode('latin1');matches=list(re.finditer(r'(?m)^([A-Za-z][A-Za-z0-9]*):\s*',txt));d={m.group(1):txt[m.end():matches[i+1].start() if i+1<len(matches) else len(txt)].strip() for i,m in enumerate(matches)}
    def rows(k):
        r=[list(map(int,s.split())) for s in d[k].split(',')];n=r[0].pop(0);assert n==len(r);return r
    gs={r[0]:[r[2]+r[6],r[3]-r[7],r[4],r[5],r[6],r[7],r[8]] for r in rows('GlyphMetricsMap')};return {'atlas':atlas,'ascent':float(d['Ascent']),'glyphs':{str(c):gs[g] for c,g in rows('CharMapSet') if g in gs}}

def main(src,out):
    out.mkdir(parents=True,exist_ok=True);(out/'textures').mkdir(exist_ok=True);(out/'retail').mkdir(exist_ok=True)
    assets={}; data=archive(src) if not src.is_dir() or not list(src.glob('*.big')) else {p.name:p.read_bytes() for p in src.glob('*.big')}
    for path,d in data.items():
        if not path.lower().endswith('.big'):continue
        for e in big(d):
            name=e[0].lower();stem=Path(name).stem
            if ('/hud2/' in name or ('/fonts/' in name and stem in ('futuraheavy','futurashadow','futuraglow')) or stem=='globaltextures') and Path(name).suffix in ('.apt','.const','.geo','.rx2','.bmpfont'):
                assets[name]=contents(d,e)
    g={};fonts={};failed={};images=0
    for path,a in sorted(assets.items()):
        if not path.endswith('.apt'):continue
        prefix=path[:-4];movie=Path(prefix).name
        try:
            k=assets[prefix+'.const'];d=assets[prefix+'.geo'];raw=assets.get(prefix+'.rx2');ids=bitmap_ids(a,k);tex={}
            for ext,val in (('.apt',a),('.const',k),('.geo',d)):(out/'retail'/(movie+ext)).write_bytes(val)
            if raw:
                for name,im in rw4(raw):
                    stem=Path(name.replace('\\','/')).stem
                    if not stem.isdigit():continue
                    file=f'{movie}-{stem}.png';im.save(out/'textures'/file);tex[int(stem)]=(file,*im.size);images+=1
            g[movie]=geo(d,ids,tex)
        except Exception as e:failed[movie]=repr(e)
    for name in ('futuraheavy','futurashadow','futuraglow'):
        p='data/fe/fonts/'+name
        im=next(rw4(assets[p+'.rx2']))[1];file=name+'.png';im.save(out/'textures'/file);fonts[name]=font(assets[p+'.bmpfont'],file)
    # Original global X-ray film, if supplied.
    for path,d in assets.items():
        if Path(path).stem=='globaltextures':
            try:
                for name,im in rw4(d):
                    if 'xray' in name.lower() and im.size==(512,512):im.save(out/'xray-film.png');break
            except Exception as e:failed['xray']=repr(e)
    (out/'geometry.json').write_text(json.dumps(g,separators=(',',':')));(out/'fonts.json').write_text(json.dumps(fonts,separators=(',',':')))
    report={'movies':list(g),'shapes':sum(map(len,g.values())),'textures':images,'fonts':list(fonts),'errors':failed,'source':'local user retail BIG archives; upstream Delirium 0.9.3 skate_hud_files.rs','source_sha256':{p:hashlib.sha256(d).hexdigest() for p,d in data.items() if p.endswith('.big')}};(out/'recovery-report.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
    assert all(x in g for x in ('homscoring','trickdisplay2','hudminimap','manualmeter')),failed
if __name__=='__main__':main(Path(sys.argv[1]),Path(sys.argv[2]))
