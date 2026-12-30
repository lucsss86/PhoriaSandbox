extends RefCounted
## Data-only Source 1 importer. Never mounts addon scripts or executes asset code.
const LIMIT=128*1024*1024
const VERT_LIMIT=100000
const AXIS=Basis(Vector3(0,0,-1),Vector3(-1,0,0),Vector3(0,1,0))
const UNIT=.0254
var error:=""
var warnings:Array[String]=[]
var material_root:String=""
var files:Dictionary={}
var models:Array[String]=[]
static func within(b:PackedByteArray,o:int,n:int)->bool:
 return o>=0 and n>=0 and o<=b.size() and n<=b.size()-o
static func string_at(b:PackedByteArray,o:int,limit:int=4096)->String:
 if not within(b,o,1):return ""
 var e:=o
 while e<b.size() and e-o<limit and b[e]!=0:e+=1
 if e==b.size() or e-o==limit:return ""
 return b.slice(o,e).get_string_from_utf8()
static func path_safe(p:String)->bool:
 if p.is_empty() or p.begins_with("/") or ":" in p or "\\" in p:return false
 for part in p.split("/"):
  if part in ["",".",".."]:return false
 return true
func fail(s:String)->Dictionary:
 error=s
 return {}
func open_archive(b:PackedByteArray)->bool:
 files.clear();models.clear();error="";material_root=""
 if b.size()>LIMIT or not within(b,0,22) or b.slice(0,4).get_string_from_ascii()!="GMAD" or b[4] not in [1,2,3]:
  error="Invalid or oversized GMA archive";return false
 var p:=21
 if b[4]>1:
  while within(b,p,1) and b[p]!=0:
   var s:=string_at(b,p)
   if s.is_empty():error="Invalid GMA required content";return false
   p+=s.to_utf8_buffer().size()+1
  p+=1
 for i in 3:
  if not within(b,p,1):error="Truncated GMA header";return false
  var s:=string_at(b,p,1024*1024)
  if s.is_empty() and b[p]!=0:error="Invalid GMA header string";return false
  p+=s.to_utf8_buffer().size()+1
 p+=4
 var entries:Array=[]
 var terminated:=false
 var seen:Dictionary={}
 while within(b,p,4):
  var id:=b.decode_u32(p);p+=4
  if id==0:terminated=true;break
  var raw_path:=string_at(b,p);var path:=raw_path.to_lower()
  if not path_safe(path) or seen.has(path):error="Unsafe or duplicate GMA path";return false
  seen[path]=true;p+=raw_path.to_utf8_buffer().size()+1
  if not within(b,p,12):error="Truncated GMA file table";return false
  var size:=b.decode_u64(p);p+=12
  if size<0 or size>LIMIT or entries.size()>=20000:error="GMA entry limit exceeded";return false
  entries.append([path,size])
 if not terminated:error="Missing GMA table terminator";return false
 for entry in entries:
  if not within(b,p,entry[1]):files.clear();error="Truncated GMA payload";return false
  var path:String=entry[0]
  if path.get_extension() in ["mdl","vvd","vtx","vmt","vtf","phy","ani"]:
   files[path]=b.slice(p,p+entry[1])
  p+=entry[1]
 for path in files:
  if path.ends_with(".mdl") and files.has(path.get_basename()+".vvd") and not _vtx(path.get_basename()).is_empty():models.append(path)
 models.sort()
 if models.is_empty():error="No complete MDL/VVD/VTX model sets found";return false
 return true
func _vtx(stem:String)->PackedByteArray:
 for ext in [".dx90.vtx",".vtx",".dx80.vtx",".sw.vtx"]:
  if files.has(stem+ext):return files[stem+ext]
 return PackedByteArray()
func open_file(path:String)->bool:
 if path.get_extension().to_lower()=="zip":return open_zip(path)
 if path.get_extension().to_lower()=="gma":
  var f:=FileAccess.open(path,FileAccess.READ)
  if f==null or f.get_length()>LIMIT:error="GMA exceeds 128 MB or cannot be opened";return false
  return open_archive(f.get_buffer(f.get_length()))
 files.clear();models.clear();material_root=""
 var stem:=path.get_basename()
 for ext in [".mdl",".vvd",".dx90.vtx",".vtx",".dx80.vtx",".sw.vtx",".phy",".ani"]:
  var f:=FileAccess.open(stem+ext,FileAccess.READ)
  if f!=null and f.get_length()<=LIMIT:files["model"+ext]=f.get_buffer(f.get_length())
 if not files.has("model.mdl") or not files.has("model.vvd") or _vtx("model").is_empty():
  error="Keep the matching MDL, VVD and DX90.VTX together";return false
 models.append("model.mdl")
 # Locate a conventional Source game/addon root, if present.
 var dir:=path.get_base_dir()
 for i in 12:
  if DirAccess.dir_exists_absolute(dir.path_join("materials")):
   material_root=dir;break
  var parent:=dir.get_base_dir()
  if parent==dir:break
  dir=parent
 return true
func open_zip(path:String)->bool:
 files.clear();models.clear();error="";material_root=""
 var f:=FileAccess.open(path,FileAccess.READ)
 if f==null or f.get_length()>LIMIT:error="ZIP exceeds 128 MB or cannot be opened";return false
 var b:=f.get_buffer(f.get_length());f.close()
 var end:=-1
 for at in range(b.size()-22,maxi(-1,b.size()-65558),-1):
  if b.decode_u32(at)==0x06054b50 and at+22+b.decode_u16(at+20)==b.size():end=at;break
 if end<0:error="Invalid ZIP directory";return false
 var count:=b.decode_u16(end+10);var at:=b.decode_u32(end+16);var total:int=0
 if count>20000 or b.decode_u16(end+4)!=0 or b.decode_u16(end+6)!=0:error="Unsupported ZIP layout";return false
 var selected:Dictionary={};var seen:Dictionary={}
 for i in count:
  if not within(b,at,46) or b.decode_u32(at)!=0x02014b50:error="Invalid ZIP entry";return false
  var size:=b.decode_u32(at+24);var n:=b.decode_u16(at+28);var e:=b.decode_u16(at+30);var c:=b.decode_u16(at+32)
  if not within(b,at+46,n+e+c):error="Truncated ZIP entry";return false
  var name:=b.slice(at+46,at+46+n).get_string_from_utf8();at+=46+n+e+c
  if name.ends_with("/"):continue
  if not path_safe(name) or seen.has(name.to_lower()):error="Unsafe or duplicate ZIP entry";return false
  seen[name.to_lower()]=true
  if name.get_extension().to_lower() not in ["mdl","vvd","vtx","vmt","vtf","phy","ani"]:continue
  total+=size
  if total>LIMIT or size>LIMIT:error="ZIP model data exceeds 128 MB";return false
  selected[name]=size
 var zip:=ZIPReader.new()
 if zip.open(path)!=OK:error="Cannot open ZIP";return false
 for name in selected:
  var payload:=zip.read_file(name)
  if payload.size()!=selected[name]:
   zip.close();files.clear();error="ZIP entry size mismatch";return false
  files[name.to_lower()]=payload
 zip.close()
 for name in files:
  if name.ends_with(".mdl") and files.has(name.get_basename()+".vvd") and not _vtx(name.get_basename()).is_empty():models.append(name)
 models.sort()
 if models.is_empty():error="No complete Source model sets in ZIP";return false
 return true
func _asset(path:String)->PackedByteArray:
 if files.has(path):return files[path]
 if material_root.is_empty() or not path_safe(path) or not path.begins_with("materials/"):return PackedByteArray()
 var f:=FileAccess.open(material_root.path_join(path),FileAccess.READ)
 if f==null or f.get_length()>16*1024*1024:return PackedByteArray()
 return f.get_buffer(f.get_length())
static func vec(b:PackedByteArray,o:int)->Vector3:
 return Vector3(b.decode_float(o),b.decode_float(o+4),b.decode_float(o+8))
func metadata(path:String)->Dictionary:
 var m:PackedByteArray=files.get(path,PackedByteArray())
 if not within(m,0,240) or m.slice(0,4).get_string_from_ascii()!="IDST" or m.decode_s32(4)<44 or m.decode_s32(4)>49:return fail("Unsupported MDL header (expected Source 1 v44–49)")
 var n:=m.decode_s32(232);var at:=m.decode_s32(236)
 if n<1 or n>128 or not within(m,at,n*16):return fail("Invalid MDL bodyparts")
 var groups:Array=[]
 for i in n:
  var p:=at+i*16;var count:=m.decode_s32(p+4);var base:=p+m.decode_s32(p+12)
  if count<1 or count>128 or not within(m,base,count*148):return fail("Invalid MDL bodygroup models")
  var choices:Array=[]
  for j in count:choices.append(string_at(m,base+j*148,64))
  groups.append({"name":string_at(m,p+m.decode_s32(p)),"choices":choices})
 return {"bodygroups":groups,"skins":clampi(m.decode_s32(224),1,128),"animations":maxi(0,m.decode_s32(180)),"has_phy":files.has(path.get_basename()+".phy")}
func convert(path:String,choices:Array=[],skin_index:int=0)->Dictionary:
 error="";warnings.clear()
 var meta:=metadata(path)
 if meta.is_empty():return {}
 var m:PackedByteArray=files[path];var stem:=path.get_basename()
 var v:PackedByteArray=files.get(stem+".vvd",PackedByteArray());var x:=_vtx(stem)
 if not within(v,0,64) or not within(x,0,36) or v.slice(0,4).get_string_from_ascii()!="IDSV" or v.decode_s32(4)!=4 or x.decode_s32(0)!=7:return fail("Unsupported VVD or VTX version")
 if m.decode_u32(8)!=v.decode_u32(8) or m.decode_u32(8)!=x.decode_u32(16):return fail("Source companion checksums do not match")
 var nv:=v.decode_s32(16);var vert:=v.decode_s32(56)
 if nv<1 or nv>VERT_LIMIT or not within(v,vert,nv*48):return fail("Invalid or oversized VVD vertices")
 var lookup:=PackedInt32Array()
 var fix:=v.decode_s32(48);var fix_at:=v.decode_s32(52)
 if fix<0 or fix>VERT_LIMIT or not within(v,fix_at,fix*12):return fail("Invalid VVD fixups")
 if fix>0:
  for i in fix:
   var a:=fix_at+i*12;var start:=v.decode_s32(a+4);var count:=v.decode_s32(a+8)
   if start<0 or count<0 or start+count>nv or lookup.size()+count>nv:return fail("Invalid VVD fixup range")
   for j in count:lookup.append(start+j)
 else:
  for i in nv:lookup.append(i)
 var count:=m.decode_s32(156);var bone_at:=m.decode_s32(160)
 if count<0 or count>1024 or not within(m,bone_at,count*216):return fail("Invalid MDL skeleton")
 var scene:=Node3D.new();scene.name="SourceModel"
 var sk:=Skeleton3D.new();sk.name="Skeleton3D";scene.add_child(sk);sk.owner=scene
 for i in count:
  var p:=bone_at+i*216;var parent:=m.decode_s32(p+4)
  var name:=string_at(m,p+m.decode_s32(p)).replace(":","_").replace("/","_")
  if name.is_empty() or sk.find_bone(name)>=0:name="bone_"+str(i)
  if m.decode_s32(p+164)==5:name+="__phoria_jiggle"
  var q:=Quaternion(m.decode_float(p+44),m.decode_float(p+48),m.decode_float(p+52),m.decode_float(p+56))
  var pos:=vec(m,p+32)
  if parent>=i or parent< -1 or not pos.is_finite() or not q.is_finite() or q.length_squared()<.001:
   scene.free();return fail("Invalid Source bone hierarchy/rest pose")
  sk.add_bone(name);sk.set_bone_parent(i,parent)
  sk.set_bone_rest(i,Transform3D(AXIS*Basis(q.normalized())*AXIS.inverse(),AXIS*pos*UNIT))
 var skin:Skin=sk.create_skin_from_rest_transforms() if count>0 else null
 var mesh:=ArrayMesh.new();var emitted_vertices:=0
 var parts:=m.decode_s32(232);var mp:=m.decode_s32(236);var xp:=x.decode_s32(32)
 if x.decode_s32(28)!=parts or not within(x,xp,parts*8):
  scene.free();return fail("VTX bodypart mismatch")
 for i in parts:
  var mb:=mp+i*16;var xb:=xp+i*8;var model_count:=m.decode_s32(mb+4)
  var choice:=clampi(int(choices[i]) if i<choices.size() else 0,0,model_count-1)
  var mm:=mb+m.decode_s32(mb+12)+choice*148
  var xm:=xb+x.decode_s32(xb+4)+choice*8
  if x.decode_s32(xb)!=model_count or not within(x,xm,8):
   scene.free();return fail("VTX model mismatch")
  var ml:=xm+x.decode_s32(xm+4)
  if not within(x,ml,12) or x.decode_s32(xm)<1:
   scene.free();return fail("Missing LOD0")
  var meshes:=m.decode_s32(mm+72);var mmesh:=mm+m.decode_s32(mm+76);var xmesh:=ml+x.decode_s32(ml+4)
  if meshes<0 or meshes>512 or not within(m,mmesh,meshes*116) or not within(x,xmesh,meshes*9) or x.decode_s32(ml)!=meshes:
   scene.free();return fail("Invalid Source mesh table")
  for j in meshes:
   var a:=mmesh+j*116;var b:=xmesh+j*9
   var first:=m.decode_s32(mm+84)/48+m.decode_s32(a+12);var vc:=m.decode_s32(a+8)
   if vc<0 or first<0 or first+vc>lookup.size():
    scene.free();return fail("Invalid Source vertex range")
   if vc==0:continue
   emitted_vertices+=vc
   if emitted_vertices>VERT_LIMIT:scene.free();return fail("Source model exceeds vertex limit")
   var indices:=_indices(x,b,vc)
   if indices.is_empty():
    scene.free();return fail("Unsupported or invalid VTX strip groups")
   var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
   var positions:=PackedVector3Array();var normals:=PackedVector3Array();var uv:=PackedVector2Array()
   var ids:=PackedInt32Array();var weights:=PackedFloat32Array()
   for k in vc:
    var p:=vert+lookup[first+k]*48
    var position:=AXIS*vec(v,p+16)*UNIT;var normal:=AXIS*vec(v,p+28)
    if not position.is_finite() or not normal.is_finite():
     scene.free();return fail("Non-finite Source mesh vertex")
    positions.append(position);normals.append(normal.normalized());uv.append(Vector2(v.decode_float(p+40),v.decode_float(p+44)))
    if count>0:
     var total:=0.;var bone_count:=clampi(v[p+15],0,3)
     var local_weights:Array[float]=[0.,0.,0.,0.]
     for l in 4:
      var id:int=v[p+12+l] if l<3 else 0;var w:=v.decode_float(p+l*4) if l<bone_count else 0.
      if not is_finite(w) or w<0 or id>=count:w=0.;id=0
      ids.append(id);local_weights[l]=w;total+=w
     if total<=0.:local_weights[0]=1.;total=1.
     for w in local_weights:weights.append(w/total)
   arrays[Mesh.ARRAY_VERTEX]=positions;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
   if count>0:arrays[Mesh.ARRAY_BONES]=ids;arrays[Mesh.ARRAY_WEIGHTS]=weights
   mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
   mesh.surface_set_material(mesh.get_surface_count()-1,_material(m,m.decode_s32(a),skin_index))
 if mesh.get_surface_count()==0:scene.free();return fail("No visible surfaces in selected bodygroups")
 var mi:=MeshInstance3D.new();mi.name="Model";mi.mesh=mesh;scene.add_child(mi);mi.owner=scene
 if count>0:mi.skeleton=NodePath("../Skeleton3D");mi.skin=skin
 var doc:=GLTFDocument.new();var state:=GLTFState.new()
 if doc.append_from_scene(scene,state)!=OK:scene.free();return fail("Source GLB conversion failed")
 var glb:=doc.generate_buffer(state);scene.free()
 if glb.is_empty():return fail("Source GLB export failed")
 if meta.animations>0:warnings.append("Source animation sequences are not decoded; Phoria uses its own animation controller.")
 if meta.has_phy:warnings.append("PHY constraints are not decoded; Phoria fits its own ragdoll.")
 return {"glb":glb,"metadata":meta,"warnings":warnings.duplicate()}
func _indices(x:PackedByteArray,b:int,vc:int)->PackedInt32Array:
 var groups:=x.decode_s32(b);var start:=b+x.decode_s32(b+4)
 if groups<1 or groups>1024:return PackedInt32Array()
 for stride in [25,33]:
  var result:=PackedInt32Array();var valid:=true
  if not within(x,start,groups*stride):continue
  for g in groups:
   var at:int=start+g*stride;var vn:=x.decode_s32(at);var vo:=at+x.decode_s32(at+4);var ni:=x.decode_s32(at+8);var io:=at+x.decode_s32(at+12);var ns:=x.decode_s32(at+16);var so:=at+x.decode_s32(at+20)
   if vn<1 or vn>VERT_LIMIT or ni<3 or ni>600000 or ns<1 or ns>20000 or not within(x,vo,vn*9) or not within(x,io,ni*2) or not within(x,so,ns*(27 if stride==25 else 35)):
    valid=false;break
   var ids:=PackedInt32Array()
   for k in ni:
    var id:=x.decode_u16(io+k*2)
    if id>=vn:valid=false;break
    var mapped:=x.decode_u16(vo+id*9+4)
    if mapped>=vc:valid=false;break
    ids.append(mapped)
   if not valid:break
   for k in ns:
    var s:int=so+k*(27 if stride==25 else 35);var n:=x.decode_s32(s);var offset:=x.decode_s32(s+4);var flag:=x[s+18]
    if n<3 or offset<0 or offset+n>ids.size():valid=false;break
    if flag&1:
     if n%3!=0:valid=false;break
     for z in range(offset,offset+n,3):result.append_array(PackedInt32Array([ids[z],ids[z+1],ids[z+2]]))
    elif flag&2:
     for z in range(n-2):
      var p:=ids[offset+z];var q:=ids[offset+z+1];var r:=ids[offset+z+2]
      if p==q or q==r or p==r:continue
      result.append_array(PackedInt32Array([q,p,r] if z%2 else [p,q,r]))
    else:valid=false;break
   if not valid:break
  if valid and not result.is_empty():return result
 return PackedInt32Array()
func _material(m:PackedByteArray,index:int,skin_index:int)->StandardMaterial3D:
 var mat:=StandardMaterial3D.new();var refs:=m.decode_s32(220);var families:=m.decode_s32(224);var at:=m.decode_s32(228)
 if refs>0 and families>0 and index>=0 and index<refs and within(m,at,refs*families*2):index=m.decode_u16(at+(clampi(skin_index,0,families-1)*refs+index)*2)
 var texcount:=m.decode_s32(204);var texat:=m.decode_s32(208)+index*64
 if index<0 or index>=texcount or not within(m,texat,64):return mat
 var name:=string_at(m,texat+m.decode_s32(texat)).to_lower().replace("\\","/")
 mat.resource_name=name
 var dirs:=m.decode_s32(212);var dir_at:=m.decode_s32(216);var candidates:Array[String]=["materials/"+name+".vmt"]
 if dirs>0 and dirs<128 and within(m,dir_at,dirs*4):
  for i in dirs:
   var dir:=string_at(m,m.decode_s32(dir_at+i*4)).to_lower().replace("\\","/")
   candidates.append("materials/"+dir.trim_suffix("/").path_join(name)+".vmt")
 for path in candidates:
  var vmt:=_asset(path)
  if vmt.is_empty():continue
  var re:=RegEx.new();re.compile('(?i)"?\\$basetexture"?\\s+"?([^"\\s}]+)')
  var match_result:=re.search(vmt.get_string_from_utf8())
  if match_result==null:continue
  var texname:=match_result.get_string(1).to_lower().replace("\\","/")
  var tex:=_vtf(_asset("materials/"+texname+".vtf"))
  if tex!=null:
   mat.albedo_texture=ImageTexture.create_from_image(tex)
   var lower:=vmt.get_string_from_utf8().to_lower()
   if "$translucent" in lower or "$alphatest" in lower:mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;mat.alpha_scissor_threshold=.5
   return mat
 if not name.is_empty() and not "Some Source textures could not be decoded." in warnings:warnings.append("Some Source textures could not be decoded.")
 return mat
func _vtf(b:PackedByteArray)->Image:
 if not within(b,0,64) or b.slice(0,3).get_string_from_ascii()!="VTF" or b[3]!=0:return null
 var major:=b.decode_s32(4);var minor:=b.decode_s32(8);var header:=b.decode_s32(12)
 var w:=b.decode_u16(16);var h:=b.decode_u16(18);var frames:=b.decode_u16(24);var fmt:=b.decode_s32(52);var levels:=b[56]
 if major!=7 or minor>5 or w<1 or h<1 or w>4096 or h>4096 or frames!=1 or levels<1 or levels>16 or b.decode_u32(20)&0x4000:return null
 var format:int=Image.FORMAT_RGBA8;var block:=0;var channels:=4
 match fmt:
  0,12,15:pass
  2,3:format=Image.FORMAT_RGB8;channels=3
  13:format=Image.FORMAT_DXT1;block=8
  14:format=Image.FORMAT_DXT3;block=16
  _:return null
 if fmt==15:format=Image.FORMAT_DXT5;block=16
 var pos:=header
 if minor>=3 and within(b,0,80):
  var resources:=b.decode_u32(68)
  if resources>64 or not within(b,80,resources*8):return null
  for i in resources:
   var p:=80+i*8
   if b[p]==0x30 and b[p+1]==0 and b[p+2]==0:pos=b.decode_u32(p+4)
 else:
  if b[61]>0 and b[62]>0:pos+=maxi(1,(b[61]+3)/4)*maxi(1,(b[62]+3)/4)*8
 for i in range(levels-1,0,-1):
  var mw:=maxi(1,w>>i);var mh:=maxi(1,h>>i)
  pos+=(maxi(1,(mw+3)/4)*maxi(1,(mh+3)/4)*block) if block>0 else mw*mh*channels
 var size:=(maxi(1,(w+3)/4)*maxi(1,(h+3)/4)*block) if block>0 else w*h*channels
 if not within(b,pos,size):return null
 var pixels:=b.slice(pos,pos+size)
 if fmt in [3,12]:
  for i in range(0,pixels.size(),channels):
   var t:=pixels[i];pixels[i]=pixels[i+2];pixels[i+2]=t
 var img:=Image.create_from_data(w,h,false,format,pixels)
 if img.is_compressed() and img.decompress()!=OK:return null
 return img
