"""Read the original ABIN type-11 selection spaces and constant clip attributes.
Pure Python offline extractor; no native Skate runtime required.
"""
import json, struct, pathlib, hashlib, math
from bake_offboard_gestures import records,U,F,name
P=pathlib.Path(__file__).resolve().parents[1]; A=P/'assets/offboard'; B=P/'assets/skate3/private/stock/data/anim/OffBoard.abin'

def extract(b, clips):
    spaces={}; attrs={}
    for n,k,codec,p,e in records(b):
        if k==11 and (n.startswith('SS_NB_JUMP_') or n.startswith('NB_') and 'INTO' in n and 'STAND' in n):
            count,po,nc,co=struct.unpack_from('>4I',b,p); stride=U(b,p+co)
            assert 0<count<=10 and stride>=32 and p+po+40*count<=e and p+co+stride*nc<=e
            params=[]; candidates=[]
            for i in range(count):
                at=p+po+i*40; params.append(dict(name=name(b,at),mode=U(b,at+24),weight=F(b,at+28),minimum=F(b,at+32),maximum=F(b,at+36)))
            for i in range(nc):
                at=p+co+i*stride; v=at+U(b,at+28); assert v+count*4<=at+stride
                child=name(b,at+4); assert child in clips, child
                candidates.append(dict(clip=child,values=[F(b,v+j*4) for j in range(count)]))
            spaces[n]=dict(parameters=params,candidates=candidates)
        if k==2 and n in clips:
            at=p+U(b,p+44); row={}
            for i in range(U(b,p+52)&255):
                size=U(b,at); assert size==64 and at+size<=e
                key=name(b,at+12,5); lo,hi,val=[F(b,at+x) for x in (4,8,48)]
                assert all(math.isfinite(x) for x in (lo,hi,val))
                row[key]=dict(start=lo,end=hi,value=val);at+=size
            attrs[n]=row
    return dict(source_sha256=hashlib.sha256(b).hexdigest(),spaces=spaces,attributes=attrs)
if __name__=='__main__':
    clips=json.loads((A/'clips.json').read_text())['clips'];data=extract(B.read_bytes(),clips)
    # Root trajectory is the first SQT channel; use its horizontal displacement for authored transitions.
    raw=(A/'human_poses.f32').read_bytes(); tracks={}
    for n,c in clips.items():
        if n.startswith('NB_') and '_INTO_' in n and c['kind']==2:
            track=[list(struct.unpack_from('<3f',raw,c['offset']+i*1000+28)) for i in range(c['frames'])]
            assert all(math.isfinite(v) for p in track for v in p)
            tracks[n]={'fps':c['fps'],'xz':[[round(p[0],7),round(p[2],7)] for p in track]}
    data['trajectories']=tracks
    (A/'selection_graph.json').write_text(json.dumps(data,separators=(',',':')))
    print(len(data['spaces']),'selection spaces;',sum(len(x['candidates']) for x in data['spaces'].values()),'candidates;',len(data['attributes']),'clip attribute tables')
