"""Bake the supplied Pauly GLBs into rigid-section source packets for bake_pauly.gd."""
import io, json, struct, sys, zipfile
from pathlib import Path
import numpy as np
pack=zipfile.ZipFile(sys.argv[1])
out=Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True)
names={'action-figure':'action_figure','action-figure-slim':'action_figure_slim','tubby':'tubby','athlete-v1':'athlete','slim':'slim','pauly':'base'}
mapping={'LowerTorso':0,'UpperTorso':10,'Head':12,'UpperArm.L':14,'LowerArm.L':15,'Hand.L':16,'UpperArm.R':18,'LowerArm.R':19,'Hand.R':20,'UpperLeg.L':1,'LowerLeg.L':2,'UpperLeg.R':4,'LowerLeg.R':5}
for archive in pack.namelist():
 key=names[archive.removeprefix('polytoria-avatar-v3-').removesuffix('.zip')]
 inner=zipfile.ZipFile(io.BytesIO(pack.read(archive)))
 raw=inner.read(next(n for n in inner.namelist() if n.endswith('.glb')))
 length=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+length]);binary=raw[length+28:]
 def arr(i):
  a=j['accessors'][i];v=j['bufferViews'][a['bufferView']]
  return np.frombuffer(binary,dtype={5126:'<f4',5121:'u1',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*{'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
 joint_names=[j['nodes'][i]['name'] for i in j['skins'][0]['joints']]
 points={name:np.linalg.inv(a.reshape(4,4).T)[:3,3] for name,a in zip(joint_names,arr(j['skins'][0]['inverseBindMatrices']))}
 root=points['LowerTorso'];upper=points['UpperTorso'];head=points['Head'];shoulder=(points['UpperArm.L']+points['UpperArm.R'])*.5
 bones=[root,points['UpperLeg.L'],points['LowerLeg.L'],np.array([.92,.6,0]),points['UpperLeg.R'],points['LowerLeg.R'],np.array([-.92,.6,0]),root*.70+upper*.30,upper,upper*.5+shoulder*.5,shoulder*.82+upper*.18,head*.55+shoulder*.45,head,shoulder*.85+points['UpperArm.L']*.15,points['UpperArm.L'],points['LowerArm.L'],points['Hand.L'],shoulder*.85+points['UpperArm.R']*.15,points['UpperArm.R'],points['LowerArm.R'],points['Hand.R']]
 scale=1.78/12.16
 def pos(p):return (p*scale).round(7).tolist()
 surfaces={k:{'v':[],'n':[],'uv':[],'bone':[]} for k in ('head','white','torso')}
 for mesh in j['meshes']:
  for p in mesh['primitives']:
   a=p['attributes'];v=arr(a['POSITION']);normal=arr(a['NORMAL']);uv=arr(a['TEXCOORD_0']);ids=arr(a['JOINTS_0']);w=arr(a['WEIGHTS_0'])
   target=surfaces['head' if mesh['name']=='Head' else 'torso' if mesh['name']=='Torso' else 'white']
   for tri in arr(p['indices']).reshape(-1,3):
    scores=np.zeros(21)
    for i in tri:
     for n,weight in zip(ids[i],w[i]):
      name=joint_names[n].split('.001')[0]
      if name in mapping:scores[mapping[name]]+=weight
    bone=int(scores.argmax())
    # Foot geometry belongs to the foot body; the ankle is an invisible connection.
    if bone in (2,5) and v[tri,1].mean()<.65:bone+=1
    # GLTF triangles are CCW; Godot mesh front faces are clockwise.
    for i in tri[[0,2,1]]:
     target['v'].append(pos(v[i]));target['n'].append(normal[i].tolist());target['uv'].append(uv[i].tolist());target['bone'].append(bone)
 # Preserve the original embedded face texture exactly; other materials untextured.
 im=j['images'][j['textures'][j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]
 view=j['bufferViews'][im['bufferView']];start=view.get('byteOffset',0)
 (out/'face.png').write_bytes(binary[start:start+view['byteLength']])
 (out/(key+'.json')).write_text(json.dumps({'bones':[pos(p) for p in bones],'surfaces':surfaces},separators=(',',':')))
 print(key,[(k,len(v['v'])//3) for k,v in surfaces.items()])
