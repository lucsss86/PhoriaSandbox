extends Node3D
const VM=preload("res://scripts/camera_viewmodel.gd")
const Weapon=preload("res://scripts/floating_weapon.gd")
const FACING=Basis(Vector3.UP,PI)
var arms:Dictionary={}
var punch_index:Dictionary={}
var punch_data:PackedFloat32Array
func _load_punch_bank()->void:
	var base:="res://assets/animations/fred_sandbox/gtaiv"
	var index:Variant=JSON.parse_string(FileAccess.get_file_as_string(base+".json"))
	if not index is Dictionary:return
	var raw:=FileAccess.get_file_as_bytes(base+".bin").decompress_dynamic(12000000,FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty():return
	punch_index=index
	punch_data.resize(raw.size()/2)
	for i in punch_data.size():punch_data[i]=float(raw.decode_s16(i*2))/(4096.0 if i%7<3 else 32767.0)
func _punch_sample(player,key:String,phase:float)->PackedFloat32Array:
	var clip:Dictionary=punch_index[key]
	var frame:=clampf(phase,0.0,1.0)*float(int(clip.count)-1)
	var a:=int(clip.offset)+floori(frame)*147
	var b:=int(clip.offset)+mini(floori(frame)+1,int(clip.count)-1)*147
	return player.fred.blend(punch_data.slice(a,a+147),punch_data.slice(b,b+147),frame-floorf(frame))
func setup(player)->void:
	_load_punch_bank()
	for i in [14,15,16,18,19,20]:
		var src:MeshInstance3D=player.fred.nodes[i]
		var copy:=MeshInstance3D.new();copy.mesh=src.mesh;copy.material_override=src.material_override;copy.layers=VM.VIEW_LAYER;copy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(copy);arms[i]=copy
func vec(v:Variant)->Vector3:
	return Vector3(v[0],v[1],v[2])
func chain(player,f:PackedFloat32Array)->Array[Transform3D]:
	var result:Array[Transform3D]=[]
	for i in 21:
		var t:=VM.part(f,i)
		if i>0:
			var r:Dictionary=player.fred.rig[i]
			t.origin=result[int(r.parent)]*vec(r.anchor_parent)-t.basis*vec(r.anchor)
		result.append(t)
	return result
func segment(player,i:int,child:int,start:Vector3,end:Vector3,b:Basis)->void:
	var a:=vec(player.fred.rig[i].anchor)
	var axis:=vec(player.fred.rig[child].anchor_parent)-a
	var d:=end-start
	if d.length_squared()<.00001:return
	var basis:=Basis(Quaternion((b*axis).normalized(),d.normalized()))*b
	arms[i].transform=Transform3D(basis,start-basis*a)
func grip_arm(player,poses:Array[Transform3D],upper:int,shoulder:Vector3,grip:Vector3,pole:Vector3)->void:
	var lower:=upper+1;var hand:=upper+2
	var a:=vec(player.fred.rig[upper].anchor)
	var b:=vec(player.fred.rig[lower].anchor_parent)
	var c:=vec(player.fred.rig[lower].anchor)
	var e:=vec(player.fred.rig[hand].anchor_parent)
	var l1:=a.distance_to(b);var l2:=c.distance_to(e)
	var hand_basis:=FACING*poses[hand].basis
	var wrist:=grip+hand_basis*vec(player.fred.rig[hand].anchor)
	var direction:Vector3=(wrist-shoulder).normalized()
	var d:=clampf(wrist.distance_to(shoulder),absf(l1-l2)+.001,l1+l2-.001)
	var along:float=(l1*l1-l2*l2+d*d)/(2*d)
	var bend:Vector3=(pole-direction*pole.dot(direction)).normalized()
	var elbow:=shoulder+direction*along+bend*sqrt(maxf(0,l1*l1-along*along))
	wrist=shoulder+direction*d
	segment(player,upper,lower,shoulder,elbow,FACING*poses[upper].basis)
	segment(player,lower,hand,elbow,wrist,FACING*poses[lower].basis)
	arms[hand].transform=Transform3D(hand_basis,wrist-hand_basis*vec(player.fred.rig[hand].anchor))
func tick(player,tool,item:String,_yaw:float,_pitch:float,dt:float,show_view:bool)->void:
	visible=show_view
	for i in arms:arms[i].visible=item!="Physgun" or i in [15,19]
	for m in tool.phys_forearms:m.visible=not show_view
	if not visible:return
	# Same exact camera-space spring as the original Physgun, no world-camera reprojection.
	transform=tool.transform
	var stance:String=player.hold_type()
	var idle:PackedFloat32Array=player.fred.sample(stance+"/idle",tool.clock)
	var f:=idle
	var active:bool=not player.action_name.is_empty() and player.action_stance==stance
	if active:
		var key:String=stance+"/"+player.action_name
		var progress:float=clampf(player.action_age/maxf(player.action_length,.001),0,1)
		var gesture:PackedFloat32Array=player.fred.sample(key,progress*player.fred.duration(key))
		var weight:=clampf(minf((player.action_age+dt)/.045,(player.action_length-player.action_age)/.075),0,1)
		if item=="Unarmed" and player.action_name in ["punch","punch_left"] and punch_index.has("free/"+player.action_name):
			gesture=_punch_sample(player,"free/"+player.action_name,player.punch_phase(progress))
		f=player.fred.action_pose(idle,gesture,weight)
	var poses:=chain(player,f)
	if item=="Physgun":
		segment(player,19,20,Vector3(.098,-.281,.442),Vector3(.045,-.205,.19),FACING*poses[19].basis)
		segment(player,15,16,Vector3(-.19,-.216,.185),Vector3(-.10,-.10,-.04),FACING*poses[15].basis)
		return
	var neutral:=chain(player,idle)
	# Add a small weapon-specific authored firing impulse to the existing spring,
	# keeping both grips attached instead of independently moving the gun.
	if item=="Gun" and active and player.action_name=="shoot":
		var delta:Vector3=(FACING*(poses[20].origin-neutral[20].origin)).limit_length(.06)
		var q:Quaternion=(FACING*poses[20].basis*(FACING*neutral[20].basis).inverse()).get_rotation_quaternion()
		tool.transform=tool.transform*Transform3D(Basis(Quaternion.IDENTITY.slerp(q,.20)),delta*.55)
		transform=tool.transform
	var right:=Vector3(.02,.025,-.06);var left:=Vector3(-.36,.025,-.06)
	if item=="Gun":
		var grips:Array=Weapon.grip_points(player.weapon_name)
		right=grips[0];left=grips[1]
	elif item=="Toolgun":
		right=Vector3(0,-.135,.08);left=Vector3(-.07,-.08,-.14)
	if item=="Unarmed":
		# The actual two punch gestures drive each fist from its camera-local idle.
		right+=Vector3(0,0,-.11)+(FACING*(poses[20].origin-neutral[20].origin)).limit_length(.34)
		left+=Vector3(0,0,-.11)+(FACING*(poses[16].origin-neutral[16].origin)).limit_length(.34)
	elif active and player.action_name=="reload":
		left+=(FACING*(poses[16].origin-neutral[16].origin)).limit_length(.20)
	# Shoulder sockets are screen-local; recoil and walking bounce remain shared.
	grip_arm(player,poses,18,Vector3(.22,-.22,.27),right,Vector3(.8,-1,.1))
	grip_arm(player,poses,14,Vector3(-.38,-.22,.24),left,Vector3(-.8,-1,.1))
