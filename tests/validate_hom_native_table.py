"""Real packaged Hall of Meat table, native threshold and propagation comparison."""
import ctypes as C, json, math, random
from pathlib import Path
root=Path(__file__).resolve().parents[1];L=C.CDLL(str(root/'bin/linux/libdelirium_room.so'));F=C.c_float;I=C.c_int;P=C.c_void_p;V=C.POINTER(F)
L.nm_hom_create.argtypes=[V,I];L.nm_hom_create.restype=P
L.nm_hom_step.argtypes=[P,V,I,F,V,I];L.nm_hom_step.restype=I
L.nm_hom_destroy.argtypes=[P];L.nm_hom_destroy.restype=None
rows=json.loads((root/'assets/skate3/hom-scoring.json').read_text())['bones'];table=[]
for r in rows:
    links=r['links'];table.extend([v for i in range(4) for v in (links[i] if i<len(links) else [-1,0])]);table.extend([v for pair in r['injury'] for v in pair])
h=L.nm_hom_create((F*500)(*table),500);assert h
parts=[12,11,16,15,14,13,20,19,18,17,10,9,8,7,3,3,2,1,6,6,5,4,0,12,0];out=(F*50)();s=[0.]*25;peaks=[0.]*25
rnd=random.Random(903);seen=set();maximum=0.
def hurt(r,d,source=-1,depth=0):
    if depth>25 or d<=.1:return
    s[r]+=d;peaks[r]=max(peaks[r],s[r])
    for n,f in rows[r]['links']:
        if n!=source and d*f>.1:hurt(n,d*f,r,depth+1)
try:
    for i in range(180):
        hits=[0.]*21
        if i%4==0:hits[rnd.randrange(21)]=rnd.uniform(2,22)
        assert L.nm_hom_step(h,(F*21)(*hits),21,1.2,out,50)==50
        for r,p in enumerate(parts):
            if r not in [14,18,23,24]:hurt(r,hits[p]*1.2)
        s=[x*.8 for x in s]
        for r,row in enumerate(rows):
            level=next((k for k in range(5,-1,-1) if row['injury'][k][1]>0 and peaks[r]>row['injury'][k][1]),-1)
            assert out[r]==level,(i,r,out[r],level)
            maximum=max(maximum,abs(out[25+r]-peaks[r]));assert math.isclose(out[25+r],peaks[r],rel_tol=2e-6,abs_tol=1e-5)
            seen.add(level)
    assert seen.intersection({2,3}) and seen.intersection({4,5}),seen
    assert L.nm_hom_step(h,(F*21)(*([-1]*21)),21,1.2,out,50)==-1
    print(json.dumps({'real_regions':25,'comparison_frames':180,'levels_seen':sorted(seen),'max_peak_error':maximum,'invalid_input_rejected':True},indent=2))
finally:L.nm_hom_destroy(h)
