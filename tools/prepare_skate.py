"""Convert supplied Xbox 360 files with the Delirium BIG/VLT/ABIN format.
Based on crates/delirium-room/src/skate_files.rs and skate-data/attrib_hash.rs.
Run: python prepare_skate.py <data folder or rar> <output root>.
"""
import ctypes as C, pathlib as P, struct as S, hashlib, json, sys, re, zlib, shutil
MASK=(1<<64)-1
be16=lambda d,p:S.unpack_from('>H',d,p)[0]
be32=lambda d,p:S.unpack_from('>I',d,p)[0]
be64=lambda d,p:S.unpack_from('>Q',d,p)[0]
align=lambda x,a:(x+a-1)//a*a

def hash64(s):
 if not s:return 0
 s=s.encode();a=b=0xabcdef0011223344;c=0x9e3779b97f4a7c13
 def mix(a,b,c):
  for x,y,z in [(43,9,8),(38,23,5),(35,49,11),(12,18,22)]:
   a=((a-b-c)&MASK)^(c>>x);b=((b-c-a)&MASK)^((a<<y)&MASK);c=((c-a-b)&MASK)^(b>>z)
  return a,b,c
 n=len(s)//24*24
 for i in range(0,n,24):
  x,y,z=S.unpack_from('<QQQ',s,i);a,b,c=mix((a+x)&MASK,(b+y)&MASK,(c+z)&MASK)
 c=(c+len(s))&MASK
 for i,v in enumerate(s[n:]):
  if i<8:a=(a+(v<<(i*8)))&MASK
  elif i<16:b=(b+(v<<((i-8)*8)))&MASK
  else:c=(c+(v<<((i-15)*8)))&MASK
 return mix(a,b,c)[2]

def refpack(src,size):
 p=6 if src[:2]==b'\x90\xfb' else 5 if src[:2]==b'\x10\xfb' else 0;out=bytearray()
 while p<len(src):
  c=src[p];p+=1
  if c<0x80:lit=c&3;dist=((c&0x60)<<3)+src[p]+1;n=((c>>2)&7)+3;p+=1
  elif c<0xc0:lit=src[p]>>6;dist=((src[p]&63)<<8)+src[p+1]+1;n=(c&63)+4;p+=2
  elif c<0xe0:lit=c&3;dist=((c&16)<<12)+(src[p]<<8)+src[p+1]+1;n=((c&12)<<6)+src[p+2]+5;p+=3
  elif c<0xfc:lit=((c&31)<<2)+4;dist=n=0
  else:lit=c&3;dist=n=0
  out.extend(src[p:p+lit]);p+=lit
  if n:
   assert 0<dist<=len(out)
   # Repeating overlapping backreferences.
   out.extend((out[-dist:]*((n+dist-1)//dist))[:n])
  assert len(out)<=size
  if c>=0xfc:break
 assert len(out)==size,(len(out),size)
 return bytes(out)
def unpack(src,size,mode):
 if mode==0:return src
 if mode==1:return refpack(src,size)
 assert mode in (2,3,4) and src[:8]==b'chunkref' and be32(src,8)==2
 total,chunk,n,a=S.unpack_from('>IIII',src,12);assert total==size
 out=bytearray();at=28
 for _ in range(n):
  p=align(at+8,a);ln,m=S.unpack_from('>II',src,p-8);packed=src[p:p+ln];want=min(chunk,total-len(out))
  b=packed if m in (0,4) else refpack(packed,want) if m==2 else zlib.decompress(packed) if m==3 else None
  assert b is not None and len(b)==want;out.extend(b);at=p+ln
 return bytes(out)
def big(d):
 assert d[:4]==b'EB\x00\x03';n=be32(d,4);flags=be16(d,8);shift=d[10];index,names=be32(d,12),be32(d,16);nr,dr=d[20:22];entry=20 if flags&1 else 16;comp=48+align(entry*n,16)
 dirs=[d[p:p+dr].split(b'\0',1)[0].decode(errors='replace') for p in range(index+align(nr*n,16),index+names-dr+1,dr)]
 for i in range(n):
  e=48+i*entry;off=be32(d,e)<<shift;stored=be32(d,e+4);size=be32(d,e+8) or stored;stored=stored or size;r=d[index+i*nr:index+(i+1)*nr];name=r[2:].split(b'\0',1)[0].decode(errors='replace');di=be16(r,0);folder=dirs[di] if di<len(dirs) else '.';path=(name if folder in ('','. ') or folder=='.' else folder+'/'+name).replace('\\','/');assert off+stored<=len(d)
  yield path,off,stored,size,d[comp+i]
def contents(d,e):
 p,o,s,n,c=e;v=unpack(d[o:o+s],n,c);assert len(v)==n,p;return v

def archive(path):
 if path.is_dir():return {str(p.relative_to(path)).replace('\\','/').lower():p.read_bytes() for p in path.rglob('*') if p.is_file()}
 l=C.CDLL('libarchive.so');l.archive_read_new.restype=C.c_void_p
 for k in ['archive_read_support_filter_all','archive_read_support_format_all','archive_read_free','archive_read_data_skip']:getattr(l,k).argtypes=[C.c_void_p]
 l.archive_read_open_filename.argtypes=[C.c_void_p,C.c_char_p,C.c_size_t];l.archive_read_next_header.argtypes=[C.c_void_p,C.POINTER(C.c_void_p)];l.archive_entry_pathname.argtypes=[C.c_void_p];l.archive_entry_pathname.restype=C.c_char_p;l.archive_entry_size.argtypes=[C.c_void_p];l.archive_entry_size.restype=C.c_longlong;l.archive_read_data.argtypes=[C.c_void_p,C.c_void_p,C.c_size_t];l.archive_read_data.restype=C.c_ssize_t
 a=l.archive_read_new();l.archive_read_support_filter_all(a);l.archive_read_support_format_all(a);assert l.archive_read_open_filename(a,str(path).encode(),65536)==0;e=C.c_void_p();out={}
 try:
  while l.archive_read_next_header(a,C.byref(e))==0:
   p=l.archive_entry_pathname(e).decode().replace('\\','/').lower();n=l.archive_entry_size(e)
   if n<=0 or not ('/big/' in p or '/anim/' in p):l.archive_read_data_skip(a);continue
   b=C.create_string_buffer(n);at=0
   while at<n:
    got=l.archive_read_data(a,C.byref(b,at),n-at);assert got>0,(p,got);at+=got
   out[p]=b.raw
 finally:l.archive_read_free(a)
 return out

def vault(v,b):
 v=bytearray(v);b=bytearray(b);ex=[];at=0
 while at<len(v):
  tag,size=S.unpack_from('>II',v,at);assert size>=8 and at+size<=len(v);start=at+8
  if tag==0x5074724e:
   tov=False
   for p in range(start,at+size,16):
    offset,kind,index,dest=S.unpack_from('>IHHQ',v,p)
    if kind==0:break
    if kind==2:tov=index==0
    elif kind in (1,3):S.pack_into('>I',v if tov else b,offset,0 if kind==1 else dest)
    else:assert kind==4
  elif tag==0x4578704e:
   n=be64(v,start);assert n<=(size-16)//24;ex=[S.unpack_from('>QQII',v,start+8+i*24) for i in range(n)]
  if tag==0x456e6443:break
  at+=size
 return v,b,ex

def collections(db):
 sv,sb,se=vault(db['skaterschema.vlt'],db['skaterschema.bin']);cv,cb,ce=vault(db['skatercollections.vlt'],db['skatercollections.bin']);names=['EA::Reflection::'+s for s in ['Text','Float','Int32','UInt32','Bool','Vector2','Vector3','Vector4','Matrix44','Int8','UInt8','Int16','UInt16','Hash','Double']]
 table=P.Path(__file__).with_name("skate_names.txt")
 if table.is_file():names.extend(table.read_text().splitlines())
 for d in (sb,cb):names.extend(x.decode() for x in re.findall(rb'[A-Za-z_][A-Za-z0-9_:./ -]{1,180}(?=\x00)',d))
 lookup={hash64(s):s for s in names};name=lambda k: '' if k==0 else lookup.get(k,f'Hash_{k:016X}');classes={}
 for _,kind,_,at in se:
  if kind!=0x2A7895AC4A876152:continue
  key=be64(sv,at);count,defs=be32(sv,at+12),be32(sv,at+16);fields={}
  for i in range(count):
   d=defs+i*24;fields[be64(sb,d)]=(be64(sb,d+8),be16(sb,d+16),be16(sb,d+18),sb[d+22])
  classes[key]=fields
 rows=[];sha=hashlib.sha256(db['skatercollections.vlt']).hexdigest()
 for _,kind,_,at in ce:
  if kind!=0xAD303B8F42B3307E:continue
  key,cls,parent=S.unpack_from('>QQQ',cv,at);count=be32(cv,at+32);typeslen=be16(cv,at+38);layout=be32(cv,at+40);fields=classes[cls];out={}
  def value(fk,d,pos,inline=False):
   typ,_,n,flags=fields[fk];t=name(typ)
   if t=='EA::Reflection::Text' and not flags&1:
    ptr=be32(d,pos);raw=bytes(cb[ptr:]).split(b'\0',1)[0].decode(errors='replace') if ptr else ''
    if raw.isascii():lookup[hash64(raw)]=raw
   else:
    size=4 if inline else n;assert pos+size<=len(d);raw=bytes(d[pos:pos+size]).hex().upper()
   out[name(fk)]={'type':t,'data':raw}
  if layout:
   for fk,(_,off,_,flags) in fields.items():
    if flags&2:value(fk,cb,layout+off)
  entries=at+48+typeslen*8
  for i in range(count):
   pos=entries+i*16;fk=be64(cv,pos);ptr=be32(cv,pos+8);_,_,size,flags=fields[fk]
   if size<=4 and not flags&1:value(fk,cv,pos+8,True)
   else:value(fk,cb,ptr)
  rows.append((cls,key,parent,out))
 return {'version':1,'collections':[{'class':name(c),'key':name(k),'parent':name(p),'fields':o,'source':'skatercollections.vlt','sha256':sha} for c,k,p,o in rows]}
def skeleton(d):
 def fast(at,n):
  s='';abc='0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ_'
  for w in range(n):
   v=be32(d,at+w*4)
   for power in range(5,-1,-1):
    q,v=divmod(v,38**power)
    if not q:assert not v;break
    s+=abc[q-1]
  return s
 end,ver=S.unpack_from('>II',d);assert ver==1 and end<=len(d);at=48;sk=[]
 while at<end:
  size,kind=S.unpack_from('>II',d,at);assert size>=48 and size%16==0 and at+size<=end
  if kind==5:
   payload=(at+55)&~15;n=be32(d,payload);start=payload+16;assert start+n*112<=len(d)
   sk.append({'name':fast(at+16,6),'source_offset':at,'bones':[{'name':fast(start+i*112+92,5),'source_offset':start+i*112,'words':list(S.unpack_from('>28I',d,start+i*112))} for i in range(n)]})
  at+=size
 assert sk;return {'version':1,'source_sha256':hashlib.sha256(d).hexdigest(),'skeletons':sk}
def main():
 src=P.Path(sys.argv[1]);out=P.Path(sys.argv[2]);files=archive(src);stock=out/'private/stock';stock.mkdir(parents=True,exist_ok=True)
 def get(p):return files[next(k for k in files if k==p or k.endswith('/'+p))]
 def put(p,data):
  rel=P.PurePosixPath(p);assert not rel.is_absolute() and '..' not in rel.parts;f=stock/rel;f.parent.mkdir(parents=True,exist_ok=True);f.write_bytes(data)
 def write(p,obj):p.parent.mkdir(parents=True,exist_ok=True);p.write_text(json.dumps(obj,separators=(',',':')))
 n=0
 for big_name,keep in [('miscload.big',lambda p:p.lower().startswith(('data/anim/','data/state/','data/script/','data/joystick/','data/camera/'))),('miscboot.big',lambda p:p.lower()=='data/config/input.cfg')]:
  d=get('data/big/'+big_name)
  for e in big(d):
   if keep(e[0]):put(e[0],contents(d,e));n+=1
 for p,d in files.items():
  if p.startswith('data/anim/'):put(p,d)
 d=get('data/big/db.big');wanted={'skaterschema.bin','skaterschema.vlt','skatercollections.bin','skatercollections.vlt'};db={e[0].split('/')[-1].lower():contents(d,e) for e in big(d) if e[0].split('/')[-1].lower() in wanted};assert set(db)==wanted
 co=collections(db);write(stock/'skater-collections.json',co);sk=skeleton((stock/'data/anim/OnBoard.abin').read_bytes());write(stock/'physics-skeletons.json',sk)
 manifest={'version':1,'character_scene':'private/skater.glb','initial_animation':'R_IDLE_HCOM_000','action_graph':'private/stock/data/state/ActionGraph_OnBoard.stategraph','motion_graph':'private/stock/data/state/MotionGraph_OnBoard.stategraph'}
 for p in [manifest['action_graph'],manifest['motion_graph'],'private/stock/data/anim/OffBoard.abin','private/stock/data/config/input.cfg']:assert (out/p).is_file(),p
 write(out/'private/game.json',manifest)
 print(f'{n} archived assets; {len(co["collections"])} collections; {len(sk["skeletons"])} physics skeletons; all required banks and graphs present')
if __name__=='__main__':main()
