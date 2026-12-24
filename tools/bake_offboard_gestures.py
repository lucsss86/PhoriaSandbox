"""Decode original male standing gesture ABIN (DR/Raw) channels for independent offboard mode.
Only the 25 human SQT channels are retained. No Rust/native runtime is required.
"""
import json, struct, pathlib, hashlib
import numpy as np
ROOT=pathlib.Path(__file__).resolve().parents[1]
U=lambda b,o:struct.unpack_from('>I',b,o)[0]
F=lambda b,o:struct.unpack_from('>f',b,o)[0]
def name(b,o,n=6):
    s='';a='0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ_'
    for i in range(n):
        x=U(b,o+i*4)
        for j in range(5,-1,-1):
            d,x=divmod(x,38**j)
            if d:s+=a[d-1]
    return s

def records(b):
    end=U(b,0);at=48
    assert U(b,4)==1 and end<=len(b)
    while at<end:
        sz,k,c=struct.unpack_from('>III',b,at);assert sz>=48 and sz%16==0 and at+sz<=end
        yield name(b,at+16),k,c,at+48,at+sz
        at+=sz
    assert at==end

def decode(b,p,end,frames,table):
    out=np.zeros((frames,25,10),dtype=np.float32);out[:,:,:3]=1;out[:,:,6]=1
    cursor=0
    for i in range(5):
        off=U(b,p+table+4*i)&0xffffff;assert off
        at=p+off;hw,ds,hr,dr=struct.unpack_from('>4I',b,at);n=((hw>>6)&63)+1
        assert hw>>12==32 and cursor+n<=25
        masks=[U(b,at+hr+k*8) for k in range(3)]
        assert all(U(b,at+hr+k*8+4)==0 for k in range(3))
        assert all(m>>n==0 for m in masks)
        stride=struct.unpack_from('>H',b,at+hr+24)[0]
        assert stride==sum(m.bit_count()*size*4 for m,size in zip(masks,[3,4,3])), (i,masks,stride)
        assert ds==stride*frames and at+dr+ds<=end,(i,ds,stride,frames)
        if stride:
            values=np.frombuffer(b,dtype='>f4',count=ds//4,offset=at+dr).reshape(frames,-1)
            pos=0
            for j in range(n):
                for m,size,start in zip(masks,[3,4,3],[0,3,7]):
                    if m>>j&1:out[:,cursor+j,start:start+size]=values[:,pos:pos+size];pos+=size
        cursor+=n
    assert cursor==25 and np.isfinite(out).all()
    assert np.max(np.abs(np.linalg.norm(out[:,:,3:7],axis=2)-1))<.005
    return out

def main():
    d=ROOT/'assets/offboard'; base=json.loads((d/'clips.json').read_text()); bank=(d/'human_poses.f32').read_bytes()
    # Re-running replaces previously appended gestures rather than duplicating them.
    base['clips']={k:v for k,v in base['clips'].items() if not k.startswith('GESTURE_')}
    bank=bank[:max(c['offset']+c['frames']*1000 for c in base['clips'].values())]
    idx=json.loads((d/'index.json').read_text());idx['clips']={k:v for k,v in idx['clips'].items() if not k.startswith('GESTURE_')}
    manifest={};errors={};pieces=[bank];offset=len(bank)
    for f in sorted((ROOT/'assets/skate3/private/stock/data/anim/gesture').glob('cac_male_*.abin')):
        try:
            b=f.read_bytes();rs=list(records(b));h=next(x for x in rs if x[1]==4);p=h[3];n,_,cnt=struct.unpack_from('>HHI',b,p);nb=p+8+8*n+36*cnt
            assert [name(b,nb+20*i,5) for i in range(25)]==base['bones']
            r=next((x for x in rs if x[1]==2),None)
            if r is None:raise ValueError('No animation record; only reference/posture poses')
            assert r[2]==0x4452
            _,_,_,p,end=r;frames=int(F(b,p+36));fps=F(b,p+32)
            assert 1<frames<3000 and fps>0
            a=decode(b,p,end,frames,56)
            ref=next(x for x in rs if x[0]=='CAC_MALE' and x[1]==3)
            local_ref=decode(b,ref[3],ref[4],1,4)[0]
            offboard_ref=np.frombuffer(bank,dtype='<f4',count=250).reshape(25,10)
            # Confirm that the two local reference coordinate frames agree.
            assert np.min(np.abs(np.sum(local_ref[:,3:7]*offboard_ref[:,3:7],axis=1)))>.998
            assert np.max(np.linalg.norm(local_ref[:,7:10]-offboard_ref[:,7:10],axis=1))<.002
            # Gestures are reference-relative deltas, as in OffBoard. Use the source's human
            # rotations and translations without its board, face or finger channels.
            key='GESTURE_'+f.stem.removeprefix('cac_male_').upper()
            raw=a.astype('<f4').tobytes();pieces.append(raw)
            base['clips'][key]={'offset':offset,'frames':frames,'fps':fps,'flags':U(b,p+52),'loop_translation':[0,0,0],'loop_rotation':[0,0,0,1],'kind':2,'source':f.name};offset+=len(raw)
            manifest[key]={'bank':f.name,'record':r[0],'frames':frames,'fps':fps,'sha256':hashlib.sha256(b).hexdigest()}
        except Exception as e:errors[f.name]=str(e)
    (d/'human_poses.f32').write_bytes(b''.join(pieces));(d/'clips.json').write_text(json.dumps(base,indent=2));(d/'gesture_manifest.json').write_text(json.dumps({'clips':manifest,'failed':errors},indent=2))
    print('decoded',len(manifest),'gestures; failures',errors)
    assert manifest
if __name__=='__main__':main()
