extends RefCounted
## The user-supplied Morpheme binary owns its private PhysX scene only.
## Semantic mapping and rest-frame offsets bridge the two different rigs.
## Only advisory flags and incoming muscle targets go back to Delirium.
const ZUP:=Quaternion(Vector3.RIGHT,-PI/2.0)
const SOURCE_NAMES:Dictionary={"hips":0,"pelvis":0,"lefthip":1,"leftthigh":1,"leftknee":2,"leftcalf":2,"leftankle":3,"leftfoot":3,"righthip":4,"rightthigh":4,"rightknee":5,"rightcalf":5,"rightankle":6,"rightfoot":6,"spine":7,"spine1":7,"spine2":9,"spine3":10,"neck":11,"head":12,"leftclavicle":13,"leftshoulder":14,"leftupperarm":14,"leftelbow":15,"leftforearm":15,"leftwrist":16,"lefthand":16,"rightclavicle":17,"rightshoulder":18,"rightupperarm":18,"rightelbow":19,"rightforearm":19,"rightwrist":20,"righthand":20}
const ASSETS=["Network_EuphoriaAndAnimation.nmb","00003_Neutral_Pose_untitled_a24ec3fb.qsa","01001_StandingIdle_untitled_c93ed88e.qsa","01002_Walk_untitled_71cf1f83.qsa","01003_WalkBankingHardLeft_unt_6057bb86.qsa","01004_WalkBankingHardRight_un_110b22d1.qsa","01005_Jog_untitled_758b58fc.qsa","01006_JogBankingHardLeft_unti_d9b8408c.qsa","01007_JogBankingHardRight_unt_a4a3022d.qsa","01008_Run_untitled_a6fa6064.qsa","01009_RunBankingHardLeft_unti_d88ac2ff.qsa","01010_RunBankingHardRight_unt_745a6f74.qsa","03001_StandingIdleToWalkLeft__eadeb94c.qsa","03011_StandingIdleToJogLeft_u_d945adfd.qsa","03021_StandingIdleToRunLeft_u_1100ff2c.qsa","03036_LyingDownBackToStanding_6d75cc2c.qsa","03037_LyingDownFrontToStandin_879f4daf.qsa"]
var runtime
var rig:Array
var enabled:=false
var use_recovery:=true
var status:="Advisor off"
var support:int=0
var margin:float=0.0
var source_rest:PackedFloat32Array
var map:Array[int]=[]
var reverse:Dictionary={}
var rest_q:Array[Quaternion]=[]
var source_p:Array[Vector3]=[]
var source_q:Array[Quaternion]=[]
var source_parent:Array[int]=[]
var prop_ids:Dictionary={}
var rec_id:int=-1
var rec_age:float=0.0
var attempted_id:int=-1
var rec_data:PackedFloat32Array
var calibrated:=false
var bias:Vector3=Vector3.ZERO
func _init(engine,definition:Array)->void:
	runtime=engine;rig=definition
	for p in rig:
		var q:Array=p["frame"]["rot"]
		rest_q.append((ZUP*Quaternion(q[0],q[1],q[2],q[3])).normalized())
func start()->bool:
	if enabled:return true
	var path:="user://morpheme_native"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	for filename in ASSETS:
		var bytes:=FileAccess.get_file_as_bytes("res://assets/euphoria/"+filename)
		if bytes.is_empty():status="Native asset missing: "+filename;return false
		var f:=FileAccess.open(path+"/"+filename,FileAccess.WRITE)
		if f==null:status="Cannot extract native animation assets";return false
		f.store_buffer(bytes);f.close()
	if not runtime.advisor_start(ProjectSettings.globalize_path(path)):
		status="Morpheme startup failed: "+str(runtime.last_error());return false
	source_rest=runtime.advisor_frames()
	var names:PackedStringArray=str(runtime.advisor_names()).split("\n",false)
	if source_rest.size()!=names.size()*8 or names.size()<10 or names.size()>40:
		runtime.advisor_stop();status="Morpheme rig layout unsupported";return false
	map.clear();reverse.clear();source_p.clear();source_q.clear();source_parent.clear()
	for i in range(names.size()):
		var clean:String=names[i].to_lower().replace("_","").replace(" ","").replace("char","")
		var m:int=int(SOURCE_NAMES.get(clean,-1))
		map.append(m)
		if m>=0 and not reverse.has(m):reverse[m]=i
		var j:int=i*8
		source_p.append(Vector3(source_rest[j],source_rest[j+1],source_rest[j+2]))
		source_q.append(Quaternion(source_rest[j+3],source_rest[j+4],source_rest[j+5],source_rest[j+6]).normalized())
		source_parent.append(int(source_rest[j+7]))
	if not reverse.has(0) or not reverse.has(12) or reverse.size()<15:
		runtime.advisor_stop();status="Morpheme mapping incomplete: %d/21"%reverse.size();return false
	source_vertical_offset=source_p[int(reverse[0])].y-float(rig[0]["frame"]["pos"][2])
	enabled=true;calibrated=true;rec_id=-1;attempted_id=-1
	status="Native Morpheme active • %d/21 mapped parts"%reverse.size()
	return true
func stop()->void:
	if enabled:runtime.advisor_stop()
	enabled=false;calibrated=false;slots.clear();audits.clear();targets.clear();held_last.clear();release_pending.clear();last_sync.clear();gaze_active.clear();gaze_points.clear();mirror_failures.clear();authority.clear();native_targets.clear();recovery_requested.clear();prop_ids.clear();rec_id=-1;rec_data=PackedFloat32Array();status="Advisor off"
func clear_props()->void:
	if enabled:
		for k in prop_ids:runtime.advisor_prop_remove(prop_ids[k])
	prop_ids.clear()
func _godot_pos(f:PackedFloat32Array,i:int)->Vector3:
	return Vector3(f[i*7],f[i*7+2],-f[i*7+1])
func _godot_rot(f:PackedFloat32Array,i:int)->Quaternion:
	return (ZUP*Quaternion(f[i*7+3],f[i*7+4],f[i*7+5],f[i*7+6])).normalized()
# Each actor has its own persistent Morpheme network. The proxy scene uses the
# same global coordinate space as Godot; Delirium alone owns visible bodies.
var slots:Dictionary={}
var audits:Dictionary={}
var targets:Dictionary={}
var held_last:Dictionary={}
var release_pending:Dictionary={}
var last_sync:Dictionary={}
var source_vertical_offset:float=0.0
var tick_count:int=0
var budget:int=4
var gaze_enabled:=true
var gaze_active:Dictionary={}
var gaze_points:Dictionary={}
var mirror_failures:Dictionary={}
var authority:Dictionary={}
var native_targets:Dictionary={}
var recovery_requested:Dictionary={}
var recovery_enabled:=true
func _slot(id:int)->int:
	if slots.has(id):return int(slots[id])
	if slots.size()>=budget:return -1
	var slot:int=0 if not slots.values().has(0) else runtime.advisor_spawn(runtime.center(id))
	if slot<0:return -1
	slots[id]=slot
	runtime.advisor_select(slot)
	runtime.advisor_held(0)
	return slot
func remove_actor(id:int)->void:
	if slots.has(id) and enabled:
		var slot:int=slots[id]
		if slot>0:runtime.advisor_remove_actor(slot)
		elif runtime.advisor_select(slot):runtime.advisor_held(1)
	slots.erase(id);audits.erase(id);targets.erase(id);held_last.erase(id);release_pending.erase(id);last_sync.erase(id);gaze_active.erase(id);gaze_points.erase(id);mirror_failures.erase(id);authority.erase(id);native_targets.erase(id);recovery_requested.erase(id)
func _mirror(id:int)->bool:
	var frames:PackedFloat32Array=runtime.part_frames(id)
	if frames.size()!=rig.size()*7:return false
	var motion:PackedFloat32Array=runtime.part_motion(id)
	var data:=PackedFloat32Array()
	var positions:Array[Vector3]=[];var rotations:Array[Quaternion]=[]
	var root:Vector3=_godot_pos(frames,0)
	# Calibrate the pelvis height from the real rigs, not a new standing pose.
	root.y+=source_vertical_offset
	for i in range(map.size()):
		var m:int=map[i];var p:int=source_parent[i]
		var q:Quaternion=source_q[i]
		if m>=0:q=(_godot_rot(frames,m)*rest_q[m].inverse()*source_q[i]).normalized()
		elif p>=0 and p<i:q=(rotations[p]*source_q[p].inverse()*q).normalized()
		var at:Vector3=root if p<0 or p>=i else positions[p]+rotations[p]*(source_q[p].inverse()*(source_p[i]-source_p[p]))
		positions.append(at);rotations.append(q)
		var v:Vector3=runtime.velocity(id)
		var w:=Vector3.ZERO
		if m>=0 and motion.size()==rig.size()*6:
			var j:=m*6
			v=Vector3(motion[j],motion[j+2],-motion[j+1]);w=Vector3(motion[j+3],motion[j+5],-motion[j+4])
		data.append_array(PackedFloat32Array([at.x,at.y,at.z,q.x,q.y,q.z,q.w,v.x,v.y,v.z,w.x,w.y,w.z]))
	return int(runtime.advisor_place(data))>0
func _sync_prop(key:int,t:Transform3D,half:Vector3,v:Vector3,mass:float)->void:
	var q:Quaternion=t.basis.get_rotation_quaternion();var p:Vector3=t.origin
	var existing:int=int(prop_ids.get(key,0))
	var r:int=runtime.advisor_prop(PackedFloat32Array([existing,p.x,p.y,p.z,half.x,half.y,half.z,q.x,q.y,q.z,q.w,v.x,v.y,v.z,mass]))
	if existing==0 and r>0:prop_ids[key]=r
func sync_world(props:Array,statics:Array)->void:
	var live:Dictionary={}
	for entry in statics:
		var b:Node3D=entry["node"]
		if not is_instance_valid(b):continue
		var key:int=b.get_instance_id();live[key]=true
		_sync_prop(key,b.global_transform,entry["half"],Vector3.ZERO,0.0)
	for p in props:
		if not is_instance_valid(p):continue
		var key:int=p.get_instance_id();live[key]=true
		_sync_prop(key,p.global_transform,p.get_meta("half"),p.linear_velocity,p.mass)
	for key in prop_ids.keys():
		if not live.has(key):runtime.advisor_prop_remove(prop_ids[key]);prop_ids.erase(key)
func prepare(ids:Array,held:int,props:Array,statics:Array,blocked:Dictionary,movement:Dictionary)->void:
	if not enabled:return
	for id in slots.keys():
		if not ids.has(id):remove_actor(id)
	sync_world(props,statics)
	for id in ids:
		var slot:=_slot(id)
		if slot<0 or not runtime.advisor_select(slot):continue
		var is_held:bool=id==held
		var was:bool=bool(held_last.get(id,false))
		if was and not is_held:release_pending[id]=Time.get_ticks_msec()+6000;recovery_requested.erase(id)
		held_last[id]=is_held
		runtime.advisor_held(1 if is_held or bool(blocked.get(id,false)) else 0)
		# Keep the native network alive between samples. Re-seed its physics only
		# on measured-pose samples, so awareness/brace/step state can persist.
		var needs_sync:bool=not authority.has(id) and _needs_mirror(id,is_held or bool(blocked.get(id,false)))
		if needs_sync and not _mirror(id):
			mirror_failures[id]=true;audits.erase(id);targets.erase(id);native_targets.erase(id);continue
		mirror_failures.erase(id)
		if needs_sync:last_sync[id]=Time.get_ticks_msec()
		var velocity_input:Vector3=movement.get(id,Vector3.ZERO)
		if is_held or bool(blocked.get(id,false)):velocity_input=Vector3.ZERO
		runtime.advisor_move(velocity_input)
		# Native Look behaviour is pointed toward the nearest moving object.
		# SafetyReactions independently examines ALL mirrored props and landings.
		var at:Vector3=runtime.center(id)
		var near:=Vector3.INF;var best:=4.0
		for p in props:
			if not is_instance_valid(p):continue
			var d:float=at.distance_to(p.global_position)
			if d<best and p.linear_velocity.length()>0.35:best=d;near=p.global_position
		var audit:PackedFloat32Array=audits.get(id,PackedFloat32Array())
		if recovery_enabled and (release_pending.has(id) or authority.has(id)) and not is_held and not bool(blocked.get(id,false)) and not recovery_requested.has(id) and audit.size()==16 and audit[2]<0.45 and audit[3]<0.3 and audit[4]<0.4:
			if runtime.advisor_recover()>0:recovery_requested[id]=true
		if audit.size()==16 and audit[2]>0.80:recovery_requested.erase(id)
		if not near.is_finite() and audit.size()==16 and audit[0]>=1 and audit[1]<-0.08:
			var velocity:Vector3=runtime.velocity(id)
			velocity.y=0.0
			if velocity.length()>0.10:near=at+velocity.normalized()*1.2+Vector3.DOWN*0.35
		gaze_active[id]=gaze_enabled and near.is_finite() and not is_held
		if gaze_active[id]:
			gaze_points[id]=near
			runtime.advisor_observe(near)
		else:gaze_points.erase(id)
func advance(ids:Array,readback:bool)->void:
	if not enabled:return
	# Advance the shared scene once, rather than stepping once per Homer.
	if not runtime.advisor_tick(2):
		status="Morpheme native step failed";audits.clear();targets.clear();native_targets.clear();return
	if not readback:return
	for id in ids:
		if mirror_failures.has(id) or not slots.has(id) or not runtime.advisor_select(int(slots[id])):continue
		var audit:PackedFloat32Array=runtime.advisor_audit()
		if audit.size()!=16:
			audits.erase(id);targets.erase(id);native_targets.erase(id);continue
		audits[id]=audit
		var pose:PackedFloat32Array=runtime.advisor_frames()
		var target:=_retarget(id,pose,false)
		var full_target:=_retarget(id,pose,true)
		if full_target.size()==rig.size()*7:native_targets[id]=full_target
		else:native_targets.erase(id)
		if not target.is_empty():targets[id]=target
		else:targets.erase(id)
func sample(id:int)->PackedFloat32Array:
	var a:PackedFloat32Array=audits.get(id,PackedFloat32Array())
	if a.size()==16:
		support=int(a[0]);margin=a[1]
		status="Morpheme • %d actors | support %d | margin %.2f | native flags %d"%[slots.size(),support,margin,int(a[7])]
	return a
func target_for(id:int)->PackedFloat32Array:
	return targets.get(id,PackedFloat32Array())
func _retarget(id:int,pose:PackedFloat32Array,full:bool)->PackedFloat32Array:
	if pose.size()!=map.size()*8:return PackedFloat32Array()
	var frame:PackedFloat32Array=runtime.part_frames(id)
	if frame.size()!=rig.size()*7:return PackedFloat32Array()
	var output:=PackedFloat32Array();var positions:Array[Vector3]=[];var rotations:Array[Quaternion]=[]
	var j:int=int(reverse[0])*8
	var root:=Vector3(pose[j],pose[j+1]-source_vertical_offset,pose[j+2])
	if not root.is_finite() or root.distance_to(_godot_pos(frame,0))>0.8:return PackedFloat32Array()
	# Only orientations are transferred; all positions are reconstructed with
	# Delirium's anchors. No proxy teleport or second physical body is visible.
	for i in range(rig.size()):
		var q:Quaternion=_godot_rot(frame,i)
		if reverse.has(i):
			var k:int=int(reverse[i])*8
			var src:=Quaternion(pose[k+3],pose[k+4],pose[k+5],pose[k+6])
			if not src.is_finite() or src.length_squared()<0.1:return PackedFloat32Array()
			q=(src.normalized()*source_q[int(reverse[i])].inverse()*rest_q[i]).normalized()
		if i==8:
			q=(ZUP*rotations[7]*rest_q[7].inverse()*rest_q[i]).normalized()
		var native_q:Quaternion=(ZUP.inverse()*q).normalized()
		rotations.append(native_q)
		var pos:Vector3
		if i==0:pos=Vector3(root.x,-root.z,root.y) if full else Vector3(frame[0],frame[1],frame[2])
		else:
			var item:Dictionary=rig[i];var parent:int=int(item["parent"])
			var a:Array=item["anchor_parent"];var b:Array=item["anchor"]
			pos=positions[parent]+rotations[parent]*Vector3(a[0],a[1],a[2])-native_q*Vector3(b[0],b[1],b[2])
		positions.append(pos)
		output.append_array(PackedFloat32Array([pos.x,pos.y,pos.z,native_q.x,native_q.y,native_q.z,native_q.w]))
	return output

func _needs_mirror(id:int,force:bool)->bool:
	if force or not last_sync.has(id) or mirror_failures.has(id):return true
	if Time.get_ticks_msec()-int(last_sync[id])>=250:return true
	var f:PackedFloat32Array=runtime.part_frames(id)
	var pose:PackedFloat32Array=runtime.advisor_frames()
	if f.size()!=rig.size()*7 or pose.size()!=map.size()*8:return true
	var j:int=int(reverse[0])*8
	var root:=Vector3(pose[j],pose[j+1]-source_vertical_offset,pose[j+2])
	if root.distance_to(_godot_pos(f,0))>0.22:return true
	var q:=Quaternion(pose[j+3],pose[j+4],pose[j+5],pose[j+6]).normalized()
	var expected:Quaternion=(_godot_rot(f,0)*rest_q[0].inverse()*source_q[int(reverse[0])]).normalized()
	return absf(q.dot(expected))<0.96
