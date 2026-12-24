#!/usr/bin/env python3
"""Offline map comparison and conservative local relocation. Never uses old offsets blindly.
Run: python tools/remap_exe_numbers.py GTAIV.exe [--root /path/to/project]
The anchor table comes from the original, unchanged SDK binary. Results are not a verified full port.
"""
import argparse, collections, csv, hashlib, json, math, re, struct
from pathlib import Path

def run(exe,root):
    lib=(root/'bin/libdelirium_room.so').read_bytes(); data=exe.read_bytes()
    marker=b'DKM1'+struct.pack('<Q',17425752)
    start=lib.index(marker); table=lib[start:start+44+1096*13]
    marker=b"# Delirium's numbers for running with NO game:"
    start=lib.index(marker); baseline=lib[start:start+52510].decode('utf8')
    vals={}
    for line in baseline.splitlines():
        v=line.split('#',1)[0].split()
        if len(v)==2 and v[0].isdigit():
            vals[int(v[0])]=(int(v[1],16) if v[1].startswith('0x') else float(v[1]),line.split('#',1)[-1].strip())
    assert len(vals)==549
    rows=[]
    for slot in range(1096):
        r=table[44+13*slot:57+13*slot]; kind=r[0]&127
        if kind: rows.append((slot,struct.unpack_from('<I',r,1)[0],kind,bool(r[0]&128)))
    fmt={1:'<I',2:'<f',3:'<d'}
    def read(row,offset):
        slot,at,k,neg=row
        if offset<0 or offset+struct.calcsize(fmt[k])>len(data):return None
        v=struct.unpack_from(fmt[k],data,offset)[0]
        return -v if neg and k!=1 else v
    def equal(row,x,y):
        if x is None or y is None:return False
        try:
            f=fmt[row[2]]
            return struct.pack(f,int(x)&0xffffffff if row[2]==1 else x)==struct.pack(f,int(y)&0xffffffff if row[2]==1 else y)
        except (OverflowError,ValueError,struct.error):return False
    pe=struct.unpack_from('<I',data,0x3c)[0]; assert data[pe:pe+4]==b'PE\0\0'
    n=struct.unpack_from('<H',data,pe+6)[0]; opt=struct.unpack_from('<H',data,pe+20)[0]
    sections=[]
    for i in range(n):
        p=pe+24+opt+40*i; name=data[p:p+8].rstrip(b'\0').decode(); size,off=struct.unpack_from('<II',data,p+16); sections.append((name,off,min(off+size,len(data))))
    spans=[(a,b) for name,a,b in sections if name in ('.rdata','.data')]
    by={}
    for row in rows:
        j,at,k,neg=row
        if j not in vals or not vals[j][1].startswith(('pinned','high')):continue
        v=vals[j][0];v=-v if neg else v
        if v==0:continue
        try: bs=struct.pack(fmt[k],int(v)&0xffffffff if k==1 else v)
        except (ValueError,OverflowError,struct.error):continue
        if at not in by:by[at]=bs
    shifts=collections.defaultdict(set)
    for at,bs in by.items():
        for a,b in spans:
            i=data.find(bs,a,b)
            while i!=-1:
                if i%4==at%4:shifts[i-at].add(at)
                i=data.find(bs,i+1,b)
    clusters=[]
    for shift,anchors in shifts.items():
        group=[]
        for at in sorted(anchors)+[10**12]:
            if group and at-group[-1]>160:
                if len(group)>=3 and len({by[x] for x in group})>=3 and all(x in anchors for x in by if group[0]<=x<=group[-1]):
                    clusters.append((group[0],group[-1],shift,len(group)))
                group=[]
            group.append(at)
    confirmed={}; uncertain={}; audit=[]
    for row in rows:
        j,at,k,neg=row; prior=vals.get(j,(None,''))[0]; raw=read(row,at)
        candidates=[]
        for lo,hi,delta,count in clusters:
            if lo<=at<=hi:
                v=read(row,at+delta)
                if v is not None and math.isfinite(v): candidates.append((count,at+delta,v))
        # Same values and >=3 locally agreeing distinct anchors; alternatives must agree for acceptance.
        status='unresolved'; offsets=[]; value=None; support=0
        if candidates:
            best=max(c[0] for c in candidates); bests=[c for c in candidates if c[0]==best]; first=bests[0][2]
            if all(equal(row,first,c[2]) for c in bests):
                offsets=sorted({c[1] for c in bests}); support=best;value=first
                if prior is not None and equal(row,prior,first):confirmed[j]=first;status='matching_table_value'
                elif prior is not None and best>=4 and j in (29,751) and k==2:
                    # Only these two reviewed candidates: bounded damage multiplier and vehicle damage band.
                    # These are hypotheses, not confirmed semantics. Keep separately from matched table.
                    if (j==29 and 0.0<first<=1.0) or (j==751 and 0.0<first<70.0):uncertain[j]=first;status='experimental_candidate'
                else:status='unverified_candidate_not_applied'
            else:status='ambiguous_relocation_not_applied'
        audit.append({'slot':j,'old_offset':hex(at),'kind':k,'baseline':prior,'same_offset_value':raw if raw is not None and math.isfinite(raw) else str(raw),'same_offset_matches_baseline':equal(row,prior,raw),'relocation_status':status,'candidate_offsets':';'.join(hex(x) for x in offsets),'anchor_count':support,'candidate_value':value})
    out=root/'assets/gtaiv/number_profiles';out.mkdir(parents=True,exist_ok=True)
    # Preserve every existing stand-in (including the existing absent slots) exactly; only overlay reviewed values.
    def profile(path,replace):
        lines=[]
        for line in baseline.splitlines():
            match=re.match(r'^(\d+)\s+',line)
            if match and int(match.group(1)) in replace:
                j=int(match.group(1));v=replace[j];lines.append(f'{j} {v!r} # read from supplied PC executable; see relocation audit')
            else:lines.append(line)
        path.write_text('\n'.join(lines)+'\n')
    profile(out/'matched.txt',confirmed);profile(out/'experimental.txt',confirmed|uncertain)
    with (out/'relocation_audit.csv').open('w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=list(audit[0]));w.writeheader();w.writerows(audit)
    report={'source_exe_size':len(data),'source_sha256':hashlib.sha256(data).hexdigest(),'reference_exe_size':17425752,'reference_blake3':table[12:44].hex(),'map_slots':1096,'external_slots':len(rows),'map_literal_slots':1096-len(rows),'baseline_entries':len(vals),'baseline_missing_external_slots':len(rows)-len(vals),'same_offset_finite':sum(isinstance(a['same_offset_value'],(int,float)) for a in audit),'same_offset_in_bounds':sum(at+struct.calcsize(fmt[k])<=len(data) for j,at,k,neg in rows),'same_offset_matching_baseline':sum(a['same_offset_matches_baseline'] for a in audit),'same_offset_f32_matching_baseline':sum(a['kind']==2 and a['same_offset_matches_baseline'] for a in audit),'local_matching_slots':len(confirmed),'experimental_changes':{str(j):{'baseline':vals[j][0],'candidate':v,'source_note':vals[j][1]} for j,v in uncertain.items()},'unresolved_external_slots':len(rows)-len(confirmed)-len(uncertain),'warning':'Local anchor matches do not establish full executable compatibility. Only the two reviewed differing candidates are used in experimental mode; all unresolved values keep the embedded defaults. No hash/size check was bypassed.'}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('exe',type=Path);p.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[1]);a=p.parse_args();run(a.exe,a.root)
