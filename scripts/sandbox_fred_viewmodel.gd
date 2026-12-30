extends Node3D
const VM=preload("res://scripts/camera_viewmodel.gd")
const Weapon=preload("res://scripts/floating_weapon.gd")
const FACING=Basis(Vector3.UP,PI)
var arms:Dictionary={}
func setup(player)->void:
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
		# Camera-local guard, anticipation, extension and recovery.
		# Keep the opposite hand in guard and let the existing IK preserve limb lengths.
		right=Vector3(.19,-.23,-.24)
		left=Vector3(-.19,-.23,-.24)
		if active and player.action_name in ["punch","punch_left"]:
			var t:float=clampf(player.action_age/maxf(player.action_length,.001),0.0,1.0)
			var is_left:bool=player.action_name=="punch_left"
			var side:float=-1.0 if is_left else 1.0
			var guard:=left if is_left else right
			var wind:=guard+Vector3(side*.055,-.025,.095)
			var impact:=Vector3(side*.035,-.12,-.57)
			var fist:Vector3
			if t<.20:
				fist=guard.lerp(wind,smoothstep(0.0,.20,t))
			elif t<.48:
				fist=wind.lerp(impact,smoothstep(.20,.48,t))
			else:
				fist=impact.lerp(guard,smoothstep(.48,1.0,t))
			var extension:float=smoothstep(.20,.48,t)*(1.0-smoothstep(.48,1.0,t))
			if is_left:
				left=fist;right+=Vector3(.025,-.015,.045)*extension
			else:
				right=fist;left+=Vector3(-.025,-.015,.045)*extension
			# Small shoulder roll; the weapon and Physgun paths are unaffected.
			transform=transform*Transform3D(Basis(Vector3.FORWARD,side*.035*extension),Vector3(-side*.018,0,-.025)*extension)
	elif active and player.action_name=="reload":
		left+=(FACING*(poses[16].origin-neutral[16].origin)).limit_length(.20)
	# Shoulder sockets are screen-local; recoil and walking bounce remain shared.
	grip_arm(player,poses,18,Vector3(.22,-.22,.27),right,Vector3(.8,-1,.1))
	grip_arm(player,poses,14,Vector3(-.38,-.22,.24),left,Vector3(-.8,-1,.1))
