extends RefCounted
## Animation-only Mixamo-compatible FBX retargeting. No source mesh is retained.
const NAMES=["Hips","LeftUpLeg","LeftLeg","LeftFoot","RightUpLeg","RightLeg","RightFoot","Spine","Spine1","Spine2","Spine2","Neck","Head","LeftShoulder","LeftArm","LeftForeArm","LeftHand","RightShoulder","RightArm","RightForeArm","RightHand"]
const ZUP=Quaternion(Vector3.RIGHT,-PI/2.0)
static func _bone(sk:Skeleton3D,key:String)->int:
	for j in sk.get_bone_count():
		var n:=String(sk.get_bone_name(j)).replace(":","").replace("_","").to_lower()
		if n==key.to_lower() or n=="mixamorig"+key.to_lower():return j
	return -1
static func read(host,path:String,rig:Array,base:PackedFloat32Array)->Dictionary:
	if not ClassDB.class_exists("FBXDocument") or base.size()!=147:return {}
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>64000000:return {}
	file.close()
	var importer=ClassDB.instantiate("FBXDocument")
	var state=ClassDB.instantiate("FBXState")
	if importer.append_from_file(path,state)!=OK:return {}
	var scene:Node=importer.generate_scene(state)
	if scene==null:return {}
	var sk:Skeleton3D
	var player:AnimationPlayer
	var anim_name:=""
	for candidate in scene.find_children("*","Skeleton3D",true,false):
		if _bone(candidate,"Hips")>=0:sk=candidate;break
	for candidate in scene.find_children("*","AnimationPlayer",true,false):
		for name in candidate.get_animation_list():
			if name!="RESET" and candidate.get_animation(name).get_track_count()>0:
				player=candidate;anim_name=name;break
		if player!=null:break
	if sk==null or player==null:scene.free();return {}
	var ids:Array[int]=[]
	for name in NAMES:
		var j:=_bone(sk,name)
		if j<0:scene.free();return {}
		ids.append(j)
	var duration:float=player.get_animation(anim_name).length
	if duration<=0.0 or duration>120.0:scene.free();return {}
	if scene is Node3D:scene.hide()
	host.get_tree().root.add_child(scene)
	player.play(anim_name);player.seek(0.0,true);sk.force_update_all_bone_transforms()
	var source_zero:Vector3=sk.get_bone_global_pose(ids[0]).origin
	var rest:Array[Quaternion]=[]
	for i in 21:
		var rr:Array=rig[i].frame.rot
		rest.append(Quaternion(rr[0],rr[1],rr[2],rr[3]).normalized())
	var orientation:Quaternion=host.recovery._q(base,0)*rest[0].inverse()
	# Preserve the current character heading, not its temporary lean.
	var forward:Vector3=orientation*Vector3(0,1,0)
	var yaw:=Quaternion(Vector3.BACK,atan2(-forward.x,forward.y))
	var source_leg:float=sk.get_bone_global_rest(ids[1]).origin.distance_to(sk.get_bone_global_rest(ids[2]).origin)+sk.get_bone_global_rest(ids[2]).origin.distance_to(sk.get_bone_global_rest(ids[3]).origin)
	var native_leg:float=host.recovery._p(base,1).distance_to(host.recovery._p(base,2))+host.recovery._p(base,2).distance_to(host.recovery._p(base,3))
	var ratio:=native_leg/maxf(.001,source_leg)
	var count:=ceili(duration*30.0)+1
	var frames:Array=[]
	for step in count:
		var t:=minf(duration,float(step)/30.0)
		player.seek(t,true);sk.force_update_all_bone_transforms()
		var out:=PackedFloat32Array()
		for i in 21:
			var source:Transform3D=sk.get_bone_global_pose(ids[i])
			var bind:Transform3D=sk.get_bone_global_rest(ids[i])
			var rotation:Quaternion=(source.basis.orthonormalized()*bind.basis.orthonormalized().inverse()).get_rotation_quaternion()
			var q:Quaternion=(yaw*ZUP.inverse()*rotation*ZUP*rest[i]).normalized()
			var pos:Vector3=host.recovery._p(base,0)+yaw*(ZUP.inverse()*(source.origin-source_zero))*ratio
			if i>0:
				var parent:int=rig[i].parent
				var ap:Array=rig[i].anchor_parent;var ac:Array=rig[i].anchor
				pos=host.recovery._p(out,parent)+host.recovery._q(out,parent)*Vector3(ap[0],ap[1],ap[2])-q*Vector3(ac[0],ac[1],ac[2])
			host.recovery._put(out,pos,q)
		frames.append({"t":t,"value":out})
	scene.queue_free()
	return {"duration":duration,"frames":frames}
