"""Decode actual Skate 3 scoring_wipeouts data using Delirium room hom_bones/hom_graphs layout."""
import json, struct
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
p=ROOT/'assets/skate3/private/stock/skater-collections.json'
key='Hash_1F9B5EA147CBEEE9'
rows=[x for x in json.loads(p.read_text())['collections'] if x['class']=='Hash_9E4C471BC6EAB615' and x['key']=='default' and key in x['fields']]
assert len(rows)==1
fields=rows[0]['fields']
raw=bytes.fromhex(fields[key]['data']);assert len(raw)==25*84
u=lambda i: struct.unpack_from('>i',raw,i*4)[0]
f=lambda i: struct.unpack_from('>f',raw,i*4)[0]
bones=[]
for r in range(25):
    o=r*21
    bones.append({'links':[[u(o+1+l*2),f(o+2+l*2)] for l in range(4) if 0<=u(o+1+l*2)<25], 'injury':[[u(o+9+k*2),f(o+10+k*2)] for k in range(6)]})
graphs={}
for name,k in dict(air='2451424AD330B08F',speed='B2A997F8579B1998',drop='A9B81D5BF44762E4',tumble='6CD9F0CD7675949C',flips='1D49983B40C59E5A',spins='36274FBAE087E832').items():
    v=struct.unpack('>20f',bytes.fromhex(fields['Hash_'+k]['data']))
    graphs[name]=[v[4:12],v[12:20]]
(ROOT/'assets/skate3/hom-scoring.json').write_text(json.dumps({'bones':bones,'graphs':graphs},separators=(',',':'))+'\n')
