"""Compile the authored board-free locomotion rules from the supplied XML."""
import xml.etree.ElementTree as ET, json, pathlib, hashlib
P=pathlib.Path(__file__).resolve().parents[1]; X=P/'assets/skate3/private/stock/data/state/MotionGraphIncludes'; A=P/'assets/offboard'
root=ET.parse(X/'offboard.xml').getroot(); clips=json.loads((A/'clips.json').read_text())['clips']
cycle={};thin={};start={};stop={}
for e in root.iter('include'):
 file=e.get('filename','').replace('\\','/').split('/')[-1]; a=e.attrib
 if file=='loco.xml':cycle[a['LOCO_STATE']+'_'+a['GROUND_SLOPE']]='NB_'+a['LOCO_ANIM']
 if file=='locothin.xml':thin[a['LOCO_STATE']]='NB_'+a['LOCO_ANIM']
 if file=='intostand.xml':stop[a['LOCO_STATE']]={k:'NB_'+a[k] for k in ['THIN_ANIM','NORM_ANIM','ABRUPT_ANIM']}
for s in root.iter('state'):
 if s.get('name') in ['StandToWalk','StandToRun','StandToSprint']:
  start[s.get('name').removeprefix('StandTo')]={c.get('name'):next(b.get('noBoardAnim') for b in c.findall('behaviour') if b.get('name')=='PlayAnimation') for c in s.findall('state')}
assert len(cycle)==27 and len(thin)==3 and len(start)==3 and len(stop)==3
assert all(k in clips for k in cycle.values()) and all(k in clips for k in thin.values()) and all(v in clips for x in start.values() for v in x.values())
(A/'ground_graph.json').write_text(json.dumps({'cycles':cycle,'thin':thin,'starts':start,'stops':stop,'source_sha256':hashlib.sha256((X/'offboard.xml').read_bytes()).hexdigest(),'coverage':'No-board ground locomotion includes; not full graph interpreter'},indent=2))
print('27 slope cycles, 3 thin cycles, 6 starts, 9 stop family rules compiled')
