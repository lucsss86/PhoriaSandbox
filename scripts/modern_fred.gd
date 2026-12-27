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
var pivots:Array=[]
var wilma:bool
func _init(studio,second:bool=false):
	super(studio)
	wilma=second

func authorized()->bool:
	return host.lan!=null and host.lan.social!=null and host.lan.social.credential!=null

func ready_meshes()->bool:
	if meshes.size()==21 and eye_meshes.size()==2:return true
	var scene:=load("res://assets/skins/modern_wilma.glb" if wilma else "res://assets/skins/modern_fred.glb") as PackedScene
	if scene==null:return false
	var root:=scene.instantiate()
	meshes.clear();eye_meshes.clear();_collect(root)
	for i in 21:
		var node=root.find_child("Body_%02d"%i,true,false)
		if node==null:root.free();return false
		pivots.append(node.position)
	root.free()
	var config:=ConfigFile.new()
	if not wilma and authorized():config.load(SAVE)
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

# Fit native volumes in the original body-local axes. The SDK compensates joint anchors.
func spawn_native(at:Vector3,body:String,custom:PackedFloat32Array,ref:Dictionary)->int:
	if not ready_meshes() or not host.runtime.has_method("spawn_bound"):return -1
	var seed:int=randi()
	var probe:int=host.runtime.spawn_body(at,0.0,body,seed,custom)
	if probe<0:return -1
	var f:PackedFloat32Array=host.runtime.part_frames(probe)
	var dims:PackedFloat32Array=host.runtime.body_dimensions(probe)
	host.runtime.remove(probe)
	if f.size()!=147 or dims.size()!=63:return -1
	var original:Array=host.rig.duplicate(true)
	var frames:Array=[]
	var visual:Array=[]
	var edits:=PackedFloat32Array()
	var centers:Array=[]
	for i in 21:
		var j:int=i*7
		frames.append(Transform3D(Basis(Quaternion(f[j+3],f[j+4],f[j+5],f[j+6]).normalized()),Vector3(f[j],f[j+1],f[j+2])))
		var d:Dictionary=original[i]
		var radial:float=dims[i*3+1]/maxf(float(d.radius),.001)
		d.radius=dims[i*3+1];d.half=dims[i*3+2];d.mass=dims[i*3]
		if d.get("boxed")!=null:
			var b:Array=d.boxed;d.boxed=[b[0]*radial,b[1]*radial,b[2]*radial]
	for i in 21:
		var parent:int=maxi(0,parents[i])
		var offset:Vector3=pivots[i]*(_size(original[parent])/_size(host.rig[parent]))
		if i in [13,17]:offset*=settings["Shoulder width"]*.01
		var base:Transform3D=frames[i]
		var origin:Vector3=base*offset if i==0 else visual[parent]*offset
		visual.append(Transform3D(base.basis,origin))
		var bounds:AABB=mesh_for(i,original[i]).get_aabb()
		var center:Vector3=base.affine_inverse()*(origin+base.basis*bounds.get_center())
		center=center.clamp(Vector3.ONE*-.5,Vector3.ONE*.5)

		var size:Vector3=_size(original[i])
		var radial:float
		var axial:float=clampf(bounds.size.y/maxf(size.y,.001),.35,2.5)
		# Preserve native sole height for balance. Fit transverse dimensions
		# with one shared scale, as required by the SDK primitive API.
		radial=clampf(sqrt(bounds.size.x*bounds.size.z/(size.x*size.z)),.35,2.5)
		if i in [3,6]:
			axial=1.0
			radial=clampf(radial,1.0,1.10)
			center=Vector3.ZERO
		elif body!="Average" or i in [1,2,4,5]:
			center=center.limit_length(minf(.015,size.length()*.04))
		if not wilma and i not in [3,6]:center=bounds.get_center().limit_length(minf(.04,size.length()*.12))
		centers.append(center)
		edits.append_array(PackedFloat32Array([center.x,center.y,center.z,radial,axial]))
	var id:int=host.runtime.spawn_bound(at,body,seed,custom,PackedFloat32Array(),77.0,edits)
	if id>=0:
		ref["modern_visual_rig"]=original
		ref["modern_centers"]=centers
		ref["pose_frames"]=f
		ref["pose_dims"]=dims
		ref["collider_edits"]=[]
		for i in 21:ref.collider_edits.append(edits.slice(i*5,i*5+5))
	return id

# Each pivot is expressed in the parent body frame, preserving each source limb length.
func pose(a:Dictionary,id:int)->void:
	var nodes:Array=a.nodes
	# Native and rendered bodies share a stable bind; do not move colliders
	# independently of the rigid bodies on each simulation frame.
	if not wilma:
		for i in 21:
			if not host.runtime.is_severed(id,i) and a.has("modern_centers"):
				nodes[i].position-=nodes[i].basis*a.modern_centers[i]
		return
	var offsets:Array=a.modern_offsets
	var native_frames:Array=[]
	if a.get("moving_primitives",false):
		for node in nodes:native_frames.append(node.transform)
	# Reconstruct original body origins before applying the existing visual chain.
	if a.has("modern_centers"):
		for i in 21:
			if not host.runtime.is_severed(id,i):nodes[i].position-=nodes[i].basis*a.modern_centers[i]
	var base:Transform3D=nodes[0].transform
	nodes[0].position=base*offsets[0]
	for i in range(1,21):
		if host.runtime.is_severed(id,i):continue
		var parent:Transform3D=nodes[parents[i]].transform
		nodes[i].position=parent*offsets[i]
	# Ease in the reference stance only while the native idle owns it.
	# Rotate the remaining chain around each joint, preserving segment lengths.
	if not wilma:
		var ready:bool=a.get("modern_idle",false) and host.runtime.is_balancing(id) and not host.runtime.is_fallen(id)
		var blend:=move_toward(float(a.get("stance_weight",0)),1.0 if ready else 0.0,.075 if ready else .2)
		a.stance_weight=blend
		if blend>0.0:
			var side:Vector3=(nodes[13].position-nodes[17].position).slide(Vector3.UP).normalized()
			var forward:=side.cross(Vector3.UP)
			var unit:float=_size(a.modern_visual_rig[10]).y/_size(host.rig[10]).y
			for i in range(9,21):
				if host.runtime.is_severed(id,i):continue
				var advance:=.012 if i==9 else (.062 if i in [11,12] else .038)
				nodes[i].position+=forward*advance*unit*blend
			for shoulder in [13,17]:
				if host.runtime.is_severed(id,shoulder):continue
				var sign_side:=1.0 if shoulder==13 else -1.0
				for part in range(shoulder,shoulder+3):
					if host.runtime.is_severed(id,part) or host.runtime.is_severed(id,part+1):break
					var pivot:Vector3=nodes[part].position
					var axis:Vector3=(nodes[part+1].position-pivot).normalized()
					var outer:=side*sign_side
					var target:=outer-Vector3.UP*.23
					if part==shoulder+1:target=Vector3.DOWN+outer*.18-forward*.13
					if part==shoulder+2:target=Vector3.DOWN+outer*.09+forward*.36
					if axis.length_squared()<.9:continue
					var turn:=Basis(Quaternion.IDENTITY.slerp(Quaternion(axis,target.normalized()),blend*.85))
					for child in range(part,shoulder+4):
						if host.runtime.is_severed(id,child):break
						var t:Transform3D=nodes[child].transform
						nodes[child].transform=Transform3D(turn*t.basis,pivot+turn*(t.origin-pivot))
	if a.get("moving_primitives",false):
		for i in 21:
			if host.runtime.is_severed(id,i):continue
			var body_frame:Transform3D=native_frames[i]
			var center:Vector3=nodes[i].transform*a.primitive_centers[i]
			var local:Vector3=body_frame.affine_inverse()*center
			if a.primitive_bind.support_lock and i in [1,2,3,4,5,6]:local=Vector3.ZERO
			var rotation:Quaternion=(body_frame.basis.inverse()*nodes[i].basis).orthonormalized().get_rotation_quaternion()
			var packet:=PackedFloat32Array([local.x,local.y,local.z,rotation.x,rotation.y,rotation.z,rotation.w])
			if host.runtime.collider_transform(id,i,packet)<0:
				a.collider_error=i
				continue
			a.primitive_offsets[i]=local

func mesh_for(i:int,d:Dictionary)->Mesh:
	var ratio:=_size(d)/_size(host.rig[i])
	var scale_by:=Vector3.ONE
	if i==12:scale_by*=settings["Head size"]*.01
	if i in [0,7,8,9,10]:scale_by.x=settings["Torso width"]*.01
	if i in [13,17]:scale_by.x=settings["Shoulder width"]*.01
	var key:=str(i,"/",ratio,"/",scale_by)
	if scaled.has(key):return scaled[key]
	var xf:=Basis.from_scale(scale_by*ratio)
	var normal:=xf.inverse().transposed()
	var m:=ArrayMesh.new()
	var a:Array=meshes[i].surface_get_arrays(0)
	var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	for j in vertices.size():
		vertices[j]=xf*vertices[j]
		if not wilma and i==10:vertices[j]+=rest[10].inverse()*Vector3(0,-.012,0)
		normals[j]=(normal*normals[j]).normalized()
	a[Mesh.ARRAY_VERTEX]=vertices;a[Mesh.ARRAY_NORMAL]=normals
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	if scaled.size()>256:scaled.clear()
	scaled[key]=m
	return m

func fit(a:Dictionary)->void:
	var offsets:Array=[]
	var visual_rig:Array=a.get("modern_visual_rig",a.rig)
	for i in 21:
		if not a.nodes[i].has_meta("flow_cut"):a.nodes[i].mesh=mesh_for(i,visual_rig[i])
		var p:int=maxi(0,parents[i])
		var ratio:=_size(visual_rig[p])/_size(host.rig[p])
		var offset:Vector3=pivots[i]*ratio
		if i in [13,17]:offset*=settings["Shoulder width"]*.01
		offsets.append(offset)
	a.modern_offsets=offsets
	a.moving_primitives=false
	a.primitive_centers=[]
	a.primitive_offsets=[]
	for node in a.nodes:
		a.primitive_centers.append(node.mesh.get_aabb().get_center())
		a.primitive_offsets.append(Vector3.ZERO)
	if a.moving_primitives:
		if not a.has("primitive_bind"):a.primitive_bind={}
		# Broad or short-leg presets need native support points.
		a.primitive_bind.support_lock=a.body in ["Brawler","Bruiser"]
		a.primitive_bind.centers=a.primitive_centers
		a.primitive_bind.pivots=offsets
	var factor:float=settings["Head size"]*.01*float(visual_rig[12].radius)/float(host.rig[12].radius)
	for j in a.face.size():
		var side:=1.0 if j==0 else -1.0
		var delta:=Vector3(side*(float(settings["Eye spacing"])*.0005),float(settings["Eye height"])*.001-(0.005 if not wilma else 0.0),0)
		a.face[j].transform=Transform3D(Basis.from_scale(Vector3.ONE*factor),rest[12].inverse()*Vector3(delta.x,0,delta.y)*factor)

func apply(id:int)->void:
	if not ready_meshes():host._set_status("Modern character mesh unavailable");return
	var a:Dictionary=host.agents[id]
	a.fred_skin=true
	a.modern_profile=self
	a.root.name=("ModernWilma_" if wilma else "ModernFred_")+str(id)
	apply_eyes(id)
	fit(a)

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
	var idle_settings:Dictionary=settings
	if wilma and host.modern_fred!=null:
		idle_settings=host.modern_fred.settings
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
	var breath:float=sin(time*1.68+id)*idle_settings["Breathing"]*.00012
	var lean:float=deg_to_rad(idle_settings["Forward lean"])+breath
	var out:=f.duplicate()
	for i in range(7,21):
		var q:Quaternion=turn*rest[i]
		if i<13:
			var up:Vector3=q*Vector3.UP
			if up.z<0:up=-up
			if i>=11:q=Quaternion(up,Quaternion(side,lean*.7)*Vector3.BACK)*q
			else:q=Quaternion(side,lean*.6-(deg_to_rad(5.0) if not wilma and i==10 else 0.0))*q
		elif i in [16,20]:
			q=r._q(out,i-1)*rest[i-1].inverse()*rest[i]
		else:
			var axis:Vector3=anchor[i+1]-own[i]
			var lateral:=side*(1.0 if i<17 else -1.0)
			var aim:=lateral-Vector3.BACK*(.18 if wilma else .32)
			if i in [14,18]:aim=lateral*tan(deg_to_rad(idle_settings["Arm spread"]))-Vector3.BACK
			if i in [15,19]:aim=lateral*.05+side.cross(Vector3.BACK)*(.15+breath)-Vector3.BACK
			if not wilma:
				var backward:Vector3=-side.cross(Vector3.BACK)
				if i in [13,17]:aim-=Vector3.BACK*.38;aim+=backward*.095
				else:aim+=backward*.15
			q=Quaternion((q*axis).normalized(),aim.normalized())*q
		var p:int=parents[i]
		var pos:Vector3=r._p(out,p)+r._q(out,p)*anchor[i]-q*own[i]
		if not wilma and i==10:pos+=Vector3.BACK*.004+side.cross(Vector3.BACK)*.012
		r._write(out,i,pos,q.normalized())
	a.modern_idle=host.runtime.stable_combat(id,out,weights,2,.18)>=0
