extends "res://scripts/fred_skin.gd"

const MODEL = "Modern Fred"
const SAVE = "user://modern_fred.cfg"
const OPTIONS = {
	"Eye height":[0,-18,18,1],"Eye spacing":[0,-12,12,1],
	"Head size":[100,85,115,1],"Torso width":[100,88,112,1],
	"Shoulder width":[100,85,115,1],"Forward lean":[4,0,14,1],
	"Arm spread":[9,3,22,1],"Breathing":[100,0,160,5]}
var settings:Dictionary={}
var weights:=PackedFloat32Array()
var rest:Array=[]
var anchor:Array=[]
var own:Array=[]
var parents:Array=[]
var basis_map:Array=[]

func authorized()->bool:
	return host.lan!=null and host.lan.social!=null and host.lan.social.credential!=null

func ready_meshes()->bool:
	if meshes.size()==21 and eye_meshes.size()==2:return true
	var scene:=load("res://assets/skins/modern_fred.glb") as PackedScene
	if scene==null:return false
	var root:=scene.instantiate()
	meshes.clear();eye_meshes.clear();_collect(root)
	for i in 21:
		var node=root.find_child("Body_%02d"%i,true,false)
		if node==null:root.free();return false
		basis_map.append(node.transform.basis)
	root.free()
	var config:=ConfigFile.new()
	if authorized():config.load(SAVE)
	for key in OPTIONS:
		var o:Array=OPTIONS[key]
		settings[key]=clampf(float(config.get_value("fit",key,o[0])),o[1],o[2])
	weights.resize(21)
	for i in 21:
		var d:Dictionary=host.rig[i]
		var q:Array=d.frame.rot
		rest.append(Quaternion(q[0],q[1],q[2],q[3]).normalized())
		var v:Array=d.anchor_parent if i>0 else [0,0,0]
		anchor.append(Vector3(v[0],v[1],v[2]))
		v=d.anchor if i>0 else [0,0,0]
		own.append(Vector3(v[0],v[1],v[2]))
		parents.append(int(d.parent) if i>0 else -1)
		if i>=7:weights[i]=.55 if i<13 else .72
	return eye_meshes.size()==2

# Transform the authored mesh from its standing coordinates to the native segment axes.
func alignment(i:int)->Basis:
	var q:Quaternion=rest[i]
	var up:=Vector3.UP if (q*Vector3.UP).z>=0 else Vector3.DOWN
	var forward:=q.inverse()*Vector3(0,-1,0)
	forward=forward.slide(up).normalized()
	return Basis(forward.cross(up).normalized(),up,-forward)

func mesh_for(i:int,d:Dictionary)->Mesh:
	var ratio:=_size(d)/_size(host.rig[i])
	var scale_by:=Vector3.ONE
	if i==12:scale_by*=settings["Head size"]*.01
	if i in [0,7,8,9,10]:scale_by.x=settings["Torso width"]*.01
	if i in [13,17]:scale_by.x=settings["Shoulder width"]*.01
	var key:=str(i,"/",ratio,"/",scale_by)
	if scaled.has(key):return scaled[key]
	var b:Basis=basis_map[i]
	var local:=b.inverse()
	if i in [3,6,11,12,16,20]:local=alignment(i)
	var xf:Basis=local*Basis.from_scale(scale_by)*b
	xf=xf.scaled(ratio)
	var normal:=xf.inverse().transposed()
	var m:=ArrayMesh.new()
	var a:Array=meshes[i].surface_get_arrays(0)
	var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	for j in vertices.size():
		vertices[j]=xf*vertices[j]
		normals[j]=(normal*normals[j]).normalized()
	a[Mesh.ARRAY_VERTEX]=vertices;a[Mesh.ARRAY_NORMAL]=normals
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	if scaled.size()>256:scaled.clear()
	scaled[key]=m
	return m

func fit(a:Dictionary)->void:
	for i in 21:
		if not a.nodes[i].has_meta("flow_cut"):a.nodes[i].mesh=mesh_for(i,a.rig[i])
	var factor:float=settings["Head size"]*.01*float(a.rig[12].radius)/float(host.rig[12].radius)
	for j in a.face.size():
		var t:Transform3D=eye_meshes[j].transform
		var pos:=t.origin
		pos.x+=signf(pos.x)*settings["Eye spacing"]*.0005
		pos.y+=settings["Eye height"]*.001
		pos.z+=.42*(absf(pos.x)-absf(t.origin.x))+.13*(absf(pos.y)-absf(t.origin.y))
		var align:=alignment(12)
		a.face[j].transform=Transform3D(align*t.basis.scaled(Vector3.ONE*factor),align*(pos*factor))

func apply(id:int)->void:
	if not ready_meshes():host._set_status("Modern Fred mesh unavailable");return
	var a:Dictionary=host.agents[id]
	a.fred_skin=true;a.root.name="ModernFred_%d"%id
	apply_eyes(id);fit(a)

func panel(parent:Control)->void:
	if not authorized() or not ready_meshes():return
	host._info(parent,"Modern Fred · live fit (local)")
	for key in OPTIONS:
		var row:=HBoxContainer.new();parent.add_child(row)
		var name_label:=Label.new();name_label.text=key;name_label.custom_minimum_size.x=155;row.add_child(name_label)
		var spin:=SpinBox.new();spin.min_value=OPTIONS[key][1];spin.max_value=OPTIONS[key][2];spin.step=OPTIONS[key][3];spin.value=settings[key];row.add_child(spin)
		spin.value_changed.connect(_change.bind(key))
	host._button(parent,"Reset Modern Fred",func():
		if not authorized():return
		for key in OPTIONS:settings[key]=float(OPTIONS[key][0])
		_save();host.catalog._category("Models"))

func _change(value:float,key:String)->void:
	if not authorized():return
	settings[key]=value;_save()

func _save()->void:
	var config:=ConfigFile.new()
	for key in settings:config.set_value("fit",key,settings[key])
	config.save(SAVE)
	for a in host.agents.values():
		if a.get("character_model")==MODEL and a.get("fred_skin",false):fit(a)

func idle(id:int,allowed:bool,busy:bool,time:float,f:PackedFloat32Array)->void:
	var a:Dictionary=host.agents[id]
	if not allowed or f.size()!=147:
		if a.get("modern_idle",false) and not busy:host.creator_mods.Author.stop_idle(host.runtime,id)
		a.modern_idle=false
		return
	if time<float(a.get("modern_next",-1.0)) and float(a.modern_next)-time<.06:return
	a.modern_next=time+.045
	var r=host.recovery
	var side:Vector3=r._p(f,1)-r._p(f,4);side.z=0;side=side.normalized()
	if side.length_squared()<.9:return
	var turn:=Quaternion(Vector3.BACK,atan2(side.y,side.x))
	var breath:float=sin(time*1.68+id)*settings["Breathing"]*.00012
	var lean:float=deg_to_rad(settings["Forward lean"])+breath
	var out:=f.duplicate()
	for i in range(7,21):
		var q:Quaternion=turn*rest[i]
		if i<13:
			var up:Vector3=q*Vector3.UP
			if up.z<0:up=-up
			if i>=11:q=Quaternion(up,Quaternion(side,lean*.7)*Vector3.BACK)*q
			else:q=Quaternion(side,lean*.6)*q
		elif i in [16,20]:
			q=r._q(out,i-1)*rest[i-1].inverse()*rest[i]
		else:
			var axis:Vector3=anchor[i+1]-own[i]
			var lateral:=side*(1.0 if i<17 else -1.0)
			var aim:=lateral-Vector3.BACK*.18
			if i in [14,18]:aim=lateral*tan(deg_to_rad(settings["Arm spread"]))-Vector3.BACK
			if i in [15,19]:aim=lateral*.05+side.cross(Vector3.BACK)*(.15+breath)-Vector3.BACK
			q=Quaternion((q*axis).normalized(),aim.normalized())*q
		var p:int=parents[i]
		var pos:Vector3=r._p(out,p)+r._q(out,p)*anchor[i]-q*own[i]
		r._write(out,i,pos,q.normalized())
	a.modern_idle=host.runtime.stable_combat(id,out,weights,2,.18)>=0
