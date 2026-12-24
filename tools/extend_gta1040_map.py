#!/usr/bin/env python3
"""Additional local relocation evidence, not a semantic reverse-engineered map.
No differing or previously missing values are enabled by default.
"""
import collections as C, csv, hashlib, json, math, struct, sys
from pathlib import Path
import numpy as np
ROOT=Path(__file__).resolve().parents[1]; OUT=ROOT/'assets/gtaiv/number_profiles'
exe=Path(sys.argv[1]).read_bytes(); lib=(ROOT/'bin/libdelirium_room.so').read_bytes()
old=json.loads((OUT/'gta1040_verified_reads.json').read_text()); assert hashlib.sha256(exe).hexdigest()==old['source_sha256']
t=lib.index(b'DKM1'+struct.pack('<Q',17425752)); table=lib[t+44:t+44+1096*13]
baseline={}
for line in (OUT/'matched.txt').read_text().splitlines():
 w=line.split('#')[0].split()
 if len(w)==2 and w[0].isdigit(): baseline[int(w[0])]=(float(int(w[1],16)) if w[1].startswith('0x') else float(w[1]),line.split('#',1)[-1].strip())
# Use embedded original confidence notes, not rewritten profile comments.
start=lib.index(b"# Delirium's numbers for running with NO game:")
for line in lib[start:start+52510].decode().splitlines():
 w=line.split('#')[0].split()
 if len(w)==2 and w[0].isdigit(): baseline[int(w[0])]=(float(int(w[1],16)) if w[1].startswith('0x') else float(w[1]),line.split('#',1)[-1].strip())
fmt={1:'<I',2:'<f',3:'<d'}; rows={}; anchors={}
for i in range(1096):
 r=table[i*13:i*13+13]; kind=r[0]&127
 if not kind:continue
 at=struct.unpack_from('<I',r,1)[0]; neg=bool(r[0]&128); rows[i]=(at,kind,neg)
 if i not in baseline:continue
 v,note=baseline[i]; conf=3 if note.startswith(('high','pinned')) else 2 if note.startswith('medium') else 1
 if not v or kind==1:continue # integers are too repetitive to serve as anchors
 try:b=struct.pack(fmt[kind],-v if neg else v)
 except (ValueError,OverflowError,struct.error):continue
 if at not in anchors or conf>anchors[at][1]:anchors[at]=(b,conf)
pe=struct.unpack_from('<I',exe,60)[0]; n=struct.unpack_from('<H',exe,pe+6)[0]; opt=struct.unpack_from('<H',exe,pe+20)[0]; spans=[]
for i in range(n):
 p=pe+24+opt+40*i; name=exe[p:p+8].rstrip(b'\0'); size,off=struct.unpack_from('<II',exe,p+16)
 if name in (b'.rdata',b'.data'):spans.append((off,min(off+size,len(exe))))
shifts=C.defaultdict(set)
for at,(b,conf) in anchors.items():
 for lo,hi in spans:
  hits=[]; pos=exe.find(b,lo,hi)
  while pos!=-1:
   if pos%4==at%4:hits.append(pos)
   if len(hits)>4000:break
   pos=exe.find(b,pos+1,hi)
  if len(hits)<=4000:
   for pos in hits:shifts[pos-at].add(at)
clusters=[]
for delta,found in shifts.items():
 if len(found)<4:continue
 group=[]
 for at in sorted(found)+[10**15]:
  if group and at-group[-1]>320:
   strong=[x for x in group if anchors[x][1]>=3]; distinct={anchors[x][0] for x in group}
   if len(distinct)>=4 and len({anchors[x][0] for x in strong})>=2 and all(x in found for x in anchors if anchors[x][1]>=3 and group[0]<=x<=group[-1]):
    clusters.append((group[0],group[-1],delta,len(distinct),len(strong)))
   group=[]
  group.append(at)
def raw(i,at):
 _,k,neg=rows[i]; v=struct.unpack_from(fmt[k],exe,at)[0];return -v if neg and k!=1 else v
def bits(i,v):
 k=rows[i][1];return struct.pack(fmt[k],int(v)&0xffffffff if k==1 else v)
prev={r['slot'] for r in old['slots']}; result=[]
for i,(at,k,neg) in rows.items():
 candidates=[]
 for lo,hi,delta,distinct,strong in clusters:
  if lo<=at<=hi and 0<=at+delta<=len(exe)-struct.calcsize(fmt[k]):
   v=raw(i,at+delta)
   if math.isfinite(v):candidates.append((distinct,strong,at+delta,v))
 if not candidates:continue
 # Require agreement across all qualifying local patterns, not just the highest score.
 if len({bits(i,v) for _,_,_,v in candidates})!=1:continue
 v=candidates[0][3]; offsets=sorted({a for _,_,a,_ in candidates}); prior=baseline.get(i,(None,''))[0]
 same=prior is not None and bits(i,v)==bits(i,prior)
 result.append(dict(slot=i,kind=k,offsets=offsets,value=v,baseline=prior,distinct_anchors=max(x[0] for x in candidates),strong_anchors=max(x[1] for x in candidates),status='previous' if i in prev else 'additional_matching' if same else 'candidate_not_applied'))
new=[r for r in result if r['status']=='additional_matching']; other=[r for r in result if r['status']=='candidate_not_applied']
report=dict(source_sha256=old['source_sha256'],external_slots=706,previous_locally_matched=len(prev),additional_locally_matched=len(new),total_locally_matched=len(prev)+len(new),additional_unapplied_candidates=len(other),unmapped=706-len(prev)-len(new),clusters=len(clusters),rows=result,warning='Anchor matches are evidence, not proof of semantic correspondence. No differing or missing values are applied.')
(OUT/'extended_audit.json').write_text(json.dumps(report,indent=2)+'\n')
print({k:v for k,v in report.items() if k!='rows'})
