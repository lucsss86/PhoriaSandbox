extends RefCounted
## Actor-specific recovery and animation handoff for the 21-part rig.
var runtime
var player_view_owner
var view_clip_headings:Dictionary={}
var rig: Array
var clips: Dictionary = {}
# Exact f32 frame cache; metadata stays resident, frames load only on demand.
const FRAME_WORDS:int=147
const CACHE_CLIPS:int=24
const Locomotion=preload("res://scripts/homer_locomotion.gd")
var clip_bank:FileAccess
var frame_cache:Dictionary={}
var frame_lru:Array[String]=[]
var states: Dictionary = {}
var still: Dictionary = {}
var cooldown: Dictionary = {}
var completed_rise:Dictionary={}
var shot_reactions: Dictionary = {}
var blunt_reactions:Dictionary={}
var gait := "walk"
var animated_idle := false
var enabled := true
var world: World3D
var profiles: Dictionary = {}
var actor_rigs:Dictionary={}
var male_asset_rotations:Array[Quaternion]=[]
var wilma_idle_clip:Dictionary={}
var action_states: Dictionary = {}
var aim_states:Dictionary={}
var frozen: Dictionary = {}
var last_states:Dictionary = {}
var native_reaction_hold:Dictionary={}
var clearance_shapes:Dictionary={}
var clearance_query:=PhysicsShapeQueryParameters3D.new()
var assistance := 1.80 # finite body-weight assistance, never a position override
const N := 21
const DIRECT=preload("res://scripts/fred_direct_pose.gd")
var npc_bank
var npc_stable:Dictionary={}
func npc_sample(profile:String,key:String,phase:float)->PackedFloat32Array:
	if npc_bank==null:
		npc_bank=DIRECT.new()
		if not npc_bank.load_bank(rig,profile):npc_bank=null;return PackedFloat32Array()
	if not npc_bank.idx.has(key):return PackedFloat32Array()
	return npc_bank.sample(key,clampf(phase,0,1)*npc_bank.duration(key))
func npc_pose_tick(id:int,move:Vector2,heading:float,dt:float,profile:String,run:bool,fighter:bool=false)->bool:
	# Reuse the direct sandbox bank, native actor, and existing handoff packet.
	var f:PackedFloat32Array=runtime.part_frames(id)
	if f.size()!=147:return false
	if not active(id):
		if not runtime.is_balancing(id) or runtime.is_fallen(id) or runtime.velocity(id).length()>.65 or not feet_supported(id,f) or has_cuts(id):
			npc_stable[id]=0.0;return false
		npc_stable[id]=float(npc_stable.get(id,0.0))+dt
		if npc_stable[id]<2.0:return false
		if npc_bank==null:
			npc_bank=DIRECT.new()
			if not npc_bank.load_bank(rig,profile):npc_bank=null;return false
		var yaw:=_body_heading(f)-_body_heading(npc_bank.sample("free/idle",0.0))
		runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
		runtime.task(id,"stop");runtime.animated(id,1)
		states[id]={"kind":"npc_direct","t":0.0,"root":Vector3(_p(f,0).x,_p(f,0).y,_floor(f,id)), "turn":yaw,"prev":f,"lay":f,"blend_t":0.0}
	if states[id].get("kind","")!="npc_direct":return false
	var st:Dictionary=states[id]
	var root:Vector3=st.root
	# Climb uses the same full mantle sequence as the player; physical
	# interruptions can still release the last accepted native pose.
	if st.has("mantle"):
		var m:Dictionary=st.mantle
		m.age=float(m.age)+dt
		var u:float=clampf(float(m.age)/float(m.duration),0,1)
		var at:Vector3=Vector3(m.from).lerp(Vector3(m.to),smoothstep(.44,.92,u))
		at.z=lerpf(float(m.from.z),float(m.to.z),smoothstep(0,.54,u))
		var clip:String=m.clip
		var f_m:PackedFloat32Array=npc_bank.sample(clip,u*npc_bank.duration(clip))
		var target_m:=_connected_pose(id,_placed(f_m,at,Quaternion(Vector3(0,0,1),float(st.turn))))
		target_m=DIRECT.blend(st.prev,target_m,1.0-exp(-dt*18))
		if not _apply(id,target_m,st.prev,dt):cancel(id);return false
		st.prev=target_m;st.root=at
		if u>=1.0:st.erase("mantle")
		return true
	var direction:=Vector3(-sin(heading)*move.y+cos(heading)*move.x,cos(heading)*move.y+sin(heading)*move.x,0.0)
	var pace:float=2.8 if run else 1.05
	var next:=root+direction.limit_length(1.0)*pace*dt
	var space:=world.direct_space_state
	var a:=Vector3(root.x,root.z+.55,-root.y)
	var b:=Vector3(next.x,root.z+.55,-next.y)
	if direction.length()>.1:
		var wall:=space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b+Vector3(direction.x,0,-direction.y).normalized()*.30,1))
		if not wall.is_empty():
			var forward:=Vector3(direction.x,0,-direction.y).normalized()
			var lip:Vector3=wall.position+forward*.42
			var top:=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(lip.x,root.z+1.45,lip.z),Vector3(lip.x,root.z+.40,lip.z),1))
			if not top.is_empty() and top.normal.y>.72 and (not top.collider is RigidBody3D or top.collider.freeze):
				var top_y:float=top.position.y
				var ceiling:=space.intersect_ray(PhysicsRayQueryParameters3D.create(top.position+Vector3.UP*.06,top.position+Vector3.UP*1.75,1))
				if ceiling.is_empty():
					var clip_m:String="als/mantle_low" if top_y-root.z<1.05 else "als/mantle_high"
					st.turn=heading+PI
					st.mantle={"from":root,"to":Vector3(top.position.x,-top.position.z,top_y+.025),"age":0.0,"duration":npc_bank.duration(clip_m)*.85,"clip":clip_m}
					return true
			next=root
	var ground:=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(next.x,root.z+.34,-next.y),Vector3(next.x,root.z-.28,-next.y),1))
	if ground.is_empty() or ground.normal.y<.65:
		cancel(id);return false
	next.z=lerpf(root.z,float(ground.position.y),minf(1,dt*16))
	# Stop before a moving prop reaches the actor; physical response retains momentum.
	if direction.length()>.1:
		st.turn=lerp_angle(float(st.turn),heading+PI,minf(1,dt*7))
	var moving:bool=next.distance_to(root)>.001 and direction.length()>.1
	var suffix:String="N" if move.y>=0 else "S"
	if absf(move.x)>.35:suffix+=("E" if move.x>0 else "W")
	var clip:String=("als/run_" if run else "als/walk_")+suffix
	st.t=float(st.t)+dt*(.58 if moving and not run else 1.0)
	var idle:PackedFloat32Array=npc_bank.sample("free/idle",float(st.t))
	if not fighter and clips.has("idle"):
		var calm:=_sample_actor(id,"idle",fposmod(float(st.t)/maxf(.01,float(clips.idle.duration)),1.0))
		if calm.size()==147:idle=npc_bank.action_pose(idle,calm,1.0)
	var gait_pose:PackedFloat32Array=npc_bank.sample(clip,float(st.t)) if npc_bank.idx.has(clip) else npc_bank.sample("free/walk_N",float(st.t))
	var target:PackedFloat32Array=DIRECT.blend(idle,gait_pose,clampf(move.length(),0,1) if moving else 0.0)
	if st.has("arms"):
		st.arm_age+=dt
		var age:float=st.arm_age
		var weight:=smoothstep(0,.28,age)*(1.0-smoothstep(1.25,1.7,age))
		var kind:String=st.arms
		for upper in [14,18]:
			if upper==14 and kind in ["Wave","Gesture","Hand mouth"]:continue
			var side:=1.0 if upper==18 else -1.0
			var reach:=Vector3(side*.38,.8,.12)
			match kind:
				"Wave":reach=Vector3(side*.65+.28*sin(age*14),.3,.85)
				"Hands up","Celebrate":reach=Vector3(side*.6,.2,1)
				"Hands head":reach=Vector3(-side*.32,.16,1)
				"Hand mouth","Hands mouth","Box guard":reach=Vector3(-side*.46,.65,.68)
				"Cross arms":reach=Vector3(-side,.38,-.24)
				"Shrug":reach=Vector3(side,.35,.18)
			for part in [upper,upper+1]:
				var aim:=reach if part==upper+1 else Vector3(side*.45,.5,reach.z-.65)
				var axis:=(_p(target,part+1)-_p(target,part)).normalized()
				if axis.is_zero_approx():continue
				var rot:=Quaternion.IDENTITY.slerp(Quaternion(axis,aim.normalized()),weight)
				for joint in range(part,upper+3):
					var q:=rot*_q(target,joint)
					var pos:=_p(target,part)+rot*(_p(target,joint)-_p(target,part))
					for k in 3:target[joint*7+k]=pos[k]
					for k in 4:target[joint*7+3+k]=[q.x,q.y,q.z,q.w][k]
		if age>=1.7:st.erase("arms")
	# Reconnect arm centers to their sockets after rotating the gesture.
	for joint in range(13,21):
		var parent:int=rig[joint].parent
		var center:=_p(target,parent)+_q(target,parent)*_vec(rig[joint].anchor_parent)-_q(target,joint)*_vec(rig[joint].anchor)
		for k in 3:target[joint*7+k]=center[k]
	var turn:=Quaternion(Vector3(0,0,1),float(st.turn))
	target=_ground_clip(_connected_pose(id,_placed(target,next,turn)),next.z,id)
	if not _retargeted(id):target=_foot_ik(target,next.z,world)
	st.blend_t=float(st.blend_t)+dt
	target=DIRECT.blend(st.prev,target,1.0-exp(-dt*12))
	if not _apply(id,target,st.prev,dt):cancel(id);return false
	st.prev=target;st.root=next
	return true
func npc_release(id:int)->void:
	npc_stable[id]=0.0
	if states.get(id,{}).get("kind","")=="npc_direct":cancel(id)

func _init(engine, definition:Array, gta1040:bool=false) -> void:
	runtime=engine
	rig=definition
	var authored:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/animations/wilma-idle.json"))
	if authored is Dictionary and authored.get("frames",[]).size()>1:wilma_idle_clip=authored
	var clip_path: String = "res://assets/animations/clips-gta1040.json" if gta1040 else "res://assets/animations/clips.json"
	var base:String=clip_path.trim_suffix(".json")
	var index:Variant=JSON.parse_string(FileAccess.get_file_as_string(base+".index.json"))
	if index is Dictionary and int(index.get("version",0))==1 and int(index.get("stride",0))==FRAME_WORDS:
		var bank:FileAccess=FileAccess.open(base+".packed.dat",FileAccess.READ)
		if bank!=null and bank.get_length()==int(index.get("byte_count",-1)) and index.get("clips") is Dictionary:
			var valid:bool=true
			for entry in index["clips"].values():
				var at:int=int(entry.get("offset",-1));var count:int=int(entry.get("frame_count",0))
				if at<0 or count<=0 or at+count*FRAME_WORDS*4>bank.get_length():valid=false;break
			if valid:
				clip_bank=bank;clips=index["clips"]
				if not wilma_idle_clip.is_empty():clips["wilma_idle"]=wilma_idle_clip
				return
	# Original assets retained as a compatibility fallback.
	var parsed:Variant=JSON.parse_string(preload("res://scripts/lossless_asset.gd").text(clip_path))
	if parsed is Dictionary:clips=parsed
	if not wilma_idle_clip.is_empty():clips["wilma_idle"]=wilma_idle_clip
func _packed_clip(name:String)->PackedFloat32Array:
	if frame_cache.has(name):
		if frame_lru.is_empty() or frame_lru.back()!=name:frame_lru.erase(name);frame_lru.append(name)
		return frame_cache[name]
	var entry:Dictionary=clips[name]
	clip_bank.seek(int(entry["offset"]))
	var count:int=int(entry["frame_count"])*FRAME_WORDS
	var bytes:PackedByteArray=clip_bank.get_buffer(count*4)
	if bytes.size()!=count*4:return PackedFloat32Array()
	var frames:PackedFloat32Array=bytes.to_float32_array()
	frame_cache[name]=frames;frame_lru.append(name)
	if frame_lru.size()>CACHE_CLIPS:frame_cache.erase(frame_lru.pop_front())
	return frames
func active(id:int) -> bool:
	return states.has(id)
func rising(id:int) -> bool:
	return active(id) and states[id]["kind"]=="rise"
func _p(f:PackedFloat32Array,i:int)->Vector3:
	return Vector3(f[i*7],f[i*7+1],f[i*7+2])
func _q(f:PackedFloat32Array,i:int)->Quaternion:
	return Quaternion(f[i*7+3],f[i*7+4],f[i*7+5],f[i*7+6]).normalized()
func _put(f:PackedFloat32Array,p:Vector3,q:Quaternion)->void:
	f.append_array(PackedFloat32Array([p.x,p.y,p.z,q.x,q.y,q.z,q.w]))
func _sample(name:String,phase:float)->PackedFloat32Array:
	var a:PackedFloat32Array
	var b:PackedFloat32Array
	var a_offset:int=0;var b_offset:int=0
	var x:float
	if clip_bank!=null and clips[name].has("frame_count"):
		var count:int=int(clips[name]["frame_count"])
		x=clampf(phase,0,1)*(count-1)
		var packed:PackedFloat32Array=_packed_clip(name)
		if packed.size()!=count*FRAME_WORDS:return PackedFloat32Array()
		# Packed arrays are shared for reading: avoid two frame slices each sample.
		a=packed;b=packed
		a_offset=floori(x)*N;b_offset=mini(floori(x)+1,count-1)*N
	else:
		var frames:Array=clips[name]["frames"]
		x=clampf(phase,0,1)*(frames.size()-1)
		a=PackedFloat32Array(frames[floori(x)])
		b=PackedFloat32Array(frames[mini(floori(x)+1,frames.size()-1)])
	var f:=PackedFloat32Array();f.resize(FRAME_WORDS)
	var fraction:float=fmod(x,1.0)
	for i in range(N):
		_write(f,i,_p(a,a_offset+i).lerp(_p(b,b_offset+i),fraction),_q(a,a_offset+i).slerp(_q(b,b_offset+i),fraction).normalized())
	return f
# Retarget only shared male clips. Live poses and native transform packets already
# use the actor's geometry, so they only need a joint-consistency check.
func _wilma(id:int)->bool:
	var local:Array=actor_rigs.get(id,[])
	return local.size()==N and local[0].get("model_slot", "")=="wilma"
func _vec(v:Array)->Vector3:
	return Vector3(float(v[0]),float(v[1]),float(v[2]))
func _asset_quat(frame:Array)->Quaternion:
	var m:=Basis(_vec(frame[0]),_vec(frame[1]),_vec(frame[2])).transposed()
	return (Basis(Quaternion(Vector3.BACK,PI))*m).get_rotation_quaternion().normalized()
func _load_male_asset_rotations()->bool:
	if male_asset_rotations.size()==N:return true
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/homer-gta1040.json"))
	if not data is Dictionary or data.get("parts",[]).size()!=N:return false
	male_asset_rotations.clear()
	for part in data.parts:male_asset_rotations.append(_asset_quat(part.frame))
	return true
func _fitted(id:int)->bool:
	var local:Array=actor_rigs.get(id,[])
	return local.size()==N and local[0].get("model_slot","")=="fitted"
func _scaled_rig(id:int)->bool:
	var local:Array=actor_rigs.get(id,[])
	if local.size()!=N:return false
	for i in [0,1,4,10,14,18]:
		if _vec(local[i].frame.pos).distance_squared_to(_vec(rig[i].frame.pos))>.000001:return true
	return false
func _retargeted(id:int)->bool:return _wilma(id) or _fitted(id) or _scaled_rig(id)
func _connected_pose(id:int,f:PackedFloat32Array)->PackedFloat32Array:
	if not _retargeted(id) or f.size()!=N*7 or has_cuts(id):return f
	var local:Array=actor_rigs[id]
	var out:=f.duplicate()
	for i in range(1,N):
		var parent:int=local[i]["parent"]
		var rot:=_q(out,i)
		var pos:=_p(out,parent)+_q(out,parent)*_vec(local[i]["anchor_parent"])-rot*_vec(local[i]["anchor"])
		_write(out,i,pos,rot)
	return out
func _sample_actor(id:int,name:String,phase:float)->PackedFloat32Array:
	var feminine:bool=_wilma(id) and name in ["wilma_idle","idle","civilian_idle","bandit_idle","cop_idle"]
	if feminine:name="idle"
	var f:=_sample(name,phase)
	if not _retargeted(id) or f.size()!=N*7 or not _load_male_asset_rotations():return f
	var local:Array=actor_rigs[id]
	var out:=f.duplicate()
	for i in range(N):
		var v:Array=local[i]["frame"]["rot"]
		var neutral:=Quaternion(float(v[0]),float(v[1]),float(v[2]),float(v[3])).normalized()
		var rot:=(_q(f,i)*male_asset_rotations[i].inverse()*neutral).normalized()
		_write(out,i,_p(f,i),rot)
	if feminine and clips.has("wilma_idle"):
		var authored:=_sample("wilma_idle",phase)
		if authored.size()==N*7:
			for i in [14,15,16,18,19,20]:
				_write(out,i,_p(out,i),_q(out,i).slerp(_q(authored,i),0.35).normalized())
	return _connected_pose(id,out)
func wilma_idle_target(id:int,actual:PackedFloat32Array,time:float)->PackedFloat32Array:
	if not _wilma(id) or not clips.has("idle") or actual.size()!=N*7:return PackedFloat32Array()
	var duration:float=float(clips.idle.duration)
	var sample:=_sample_actor(id,"idle",fposmod(time,duration)/duration)
	var turn:=Quaternion(Vector3.BACK,_body_heading(actual)-_body_heading(sample))
	var root:=_p(actual,0)-turn*_p(sample,0)
	return _placed(sample,root,turn)
func _yaw(q:Quaternion)->float:
	var a:Vector3=q*Vector3(0,1,0)
	return atan2(a.y,a.x)
func _body_heading(f:PackedFloat32Array)->float:
	# Same left/right thigh axis as the original Playroom's Side::new.
	var side:=_p(f,4)-_p(f,1)
	return atan2(side.y,side.x)
func _placed(f:PackedFloat32Array,root:Vector3,turn:Quaternion)->PackedFloat32Array:
	var out:=PackedFloat32Array()
	for i in range(N):_put(out,root+turn*_p(f,i),(turn*_q(f,i)).normalized())
	return out
# Predict collider centers for candidate frames without moving the live rig.
func _primitive_pose(id:int,f:PackedFloat32Array)->PackedFloat32Array:
	var defs:Array=actor_rigs.get(id,rig)
	if f.size()!=147 or not defs[0].has("primitive_bind"):return f
	var binding:Dictionary=defs[0].primitive_bind
	var out:=f.duplicate()
	var pivots:=PackedVector3Array();pivots.resize(N)
	for i in N:
		var parent:int=defs[i].parent if i>0 else 0
		var origin:Vector3=pivots[parent] if i>0 else _p(f,0)
		pivots[i]=origin+_q(f,parent)*binding.pivots[i]
		if binding.support_lock and i in [1,2,3,4,5,6]:continue
		var q:=_q(f,i)
		_write(out,i,pivots[i]+q*binding.centers[i],q)
	return out

func _floor(f:PackedFloat32Array,id:int=-1)->float:
	f=_primitive_pose(id,f)
	var geometry:Array=actor_rigs.get(id,rig)
	var low:=INF
	for i in range(N):
		var q:=_q(f,i)
		var p:=_p(f,i)
		var radius:float=float(geometry[i]["radius"])
		var h:float=float(geometry[i]["half"])
		var extent:float=radius+absf((q*Vector3.UP).z)*h
		if geometry[i].get("boxed")!=null:
			var box:Array=geometry[i]["boxed"]
			extent=absf((q*Vector3.RIGHT).z)*float(box[0])+absf((q*Vector3.UP).z)*float(box[1])+absf((q*Vector3.BACK).z)*float(box[2])
		low=minf(low,p.z-extent)
	return low
func _blend_offset(f:PackedFloat32Array,first:PackedFloat32Array,lay:PackedFloat32Array,k:float)->PackedFloat32Array:
	var out:=PackedFloat32Array()
	for i in range(N):
		var pos:=_p(f,i)+(_p(lay,i)-_p(first,i))*k
		var rot:=Quaternion.IDENTITY.slerp(_q(lay,i)*_q(first,i).inverse(),k)*_q(f,i)
		_put(out,pos,rot.normalized())
	return out
func _state_array(f:PackedFloat32Array,previous:PackedFloat32Array,dt:float)->PackedFloat32Array:
	var out:=PackedFloat32Array();out.resize(N*13)
	var has_previous:bool=previous.size()==f.size() and dt>0
	for i in range(N):
		var p:=_p(f,i)
		var q:=_q(f,i)
		var vel:=Vector3.ZERO
		var ang:=Vector3.ZERO
		if has_previous:
			vel=((p-_p(previous,i))/dt).limit_length(12.0)
			var diff:Quaternion=(q*_q(previous,i).inverse()).normalized()
			if diff.w<0.0:diff=Quaternion(-diff.x,-diff.y,-diff.z,-diff.w)
			if absf(diff.w)<0.99999:ang=(diff.get_axis()*diff.get_angle()/dt).limit_length(25.0)
		var at:int=i*13
		out[at]=p.x;out[at+1]=p.y;out[at+2]=p.z
		out[at+3]=q.x;out[at+4]=q.y;out[at+5]=q.z;out[at+6]=q.w
		out[at+7]=vel.x;out[at+8]=vel.y;out[at+9]=vel.z
		out[at+10]=ang.x;out[at+11]=ang.y;out[at+12]=ang.z
	return out
func _handoff_state(id:int,f:PackedFloat32Array,previous:PackedFloat32Array,dt:float)->PackedFloat32Array:
	var pose:PackedFloat32Array=_connected_pose(id,f)
	var before:PackedFloat32Array=_connected_pose(id,previous)
	var state:PackedFloat32Array=_state_array(pose,before,dt)
	# A scrub/teleport is a new placement, not a ballistic launch.
	if before.size()==pose.size() and dt>0.0 and _p(pose,0).distance_to(_p(before,0))>maxf(0.75,dt*24.0):
		for i in range(N):
			for axis in range(7,13):state[i*13+axis]=0.0
	return _safe_handoff_state(state)
func _safe_handoff_state(state:PackedFloat32Array)->PackedFloat32Array:
	if state.size()!=N*13:return PackedFloat32Array()
	var out:PackedFloat32Array=state.duplicate()
	var travel:=Vector3(out[7],out[8],out[9])
	# Preserve coherent run/jump/fall travel, suppress discontinuous limb energy.
	for i in range(N):
		var j:int=i*13
		var v:=Vector3(out[j+7],out[j+8],out[j+9])
		v=travel+(v-travel).limit_length(2.0)
		var spin:=Vector3(out[j+10],out[j+11],out[j+12]).limit_length(6.0)
		out[j+7]=v.x;out[j+8]=v.y;out[j+9]=v.z
		out[j+10]=spin.x;out[j+11]=spin.y;out[j+12]=spin.z
	return out
func _apply(id:int,f:PackedFloat32Array,previous:PackedFloat32Array,dt:float)->bool:
	var connected:PackedFloat32Array=_connected_pose(id,f)
	var before:PackedFloat32Array
	var owner:Dictionary=states.get(id,{})
	# Reuse the exact connected packet already accepted on the last ALS tick.
	# This saves a second fitted-rig traversal (and native cut queries) without
	# caching across different actors, pose owners or a changed previous frame.
	if owner.get("kind","")=="offboard" and owner.get("prev",PackedFloat32Array())==previous and owner.has("als_render_pose"):
		before=owner.als_render_pose
	else:before=_connected_pose(id,previous)
	var state:=_state_array(connected,before,dt)
	var ok:bool=runtime.animation_pose(id,state)>=0
	if ok:
		last_states[id]=state
		# The accepted, connected ALS packet can drive both the native bodies
		# and the visible rig. No second animation/retarget operation is needed.
		if states.has(id) and states[id].get("kind","")=="offboard":
			states[id]["als_render_pose"]=connected
	return ok
func _shift_z(f:PackedFloat32Array,d:float)->PackedFloat32Array:
	for i in range(N): f[i*7+2]+=d
	return f
func _ground(f:PackedFloat32Array)->float:
	var p:=_p(f,0)
	if world!=null:
		var hit:=world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x,p.z+0.3,-p.y),Vector3(p.x,p.z-2.0,-p.y)))
		if not hit.is_empty():return float(hit["position"].y)
	return maxf(0.0,_floor(f))
func _ground_clip(f:PackedFloat32Array,ground:float,id:int=-1)->PackedFloat32Array:
	return _shift_z(f,ground+0.012-_floor(f,id))
func has_cuts(id:int)->bool:
	for i in range(1,N):
		if runtime.is_severed(id,i):return true
	return false
func recovery_clear(id:int,f:PackedFloat32Array)->bool:
	if world==null or f.size()!=N*7:return false
	var local_rig:Array=actor_rigs.get(id,rig)
	f=_primitive_pose(id,f)
	# Probe the interior of each attached body. Ignore superficial floor contact.
	for i in range(N):
		if i>0 and runtime.is_severed(id,i):continue
		var n:Vector3=_p(f,i);var at:=Vector3(n.x,n.z,-n.y)
		var radius:float=maxf(.025,float(local_rig[i]["radius"])*.60)
		if not clearance_shapes.has(radius):
			var cached:=SphereShape3D.new();cached.radius=radius;clearance_shapes[radius]=cached
		var shape:SphereShape3D=clearance_shapes[radius]
		var query:PhysicsShapeQueryParameters3D=clearance_query;query.shape=shape;query.transform=Transform3D(Basis.IDENTITY,at);query.collision_mask=1;query.exclude=[]
		if world.direct_space_state.intersect_shape(query,1).is_empty():continue
		# Filter the supporting floor only after detecting a possible overlap.
		var support:Dictionary=world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.03,at-Vector3.UP*(shape.radius+0.05),1))
		if not support.is_empty() and Vector3(support.normal).y>0.65 and at.y>=Vector3(support.position).y-0.015:
			query.exclude=[support.rid]
		if not world.direct_space_state.intersect_shape(query,1).is_empty():return false
	return true
func _fresh(id:int,f:PackedFloat32Array,prev:PackedFloat32Array,dt:float)->bool:
	if has_cuts(id) or (rising(id) and not recovery_clear(id,f)):
		last_states.erase(id);runtime.animated(id,0);return true
	var ok:bool=runtime.handoff(id,_handoff_state(id,f,prev,dt))>=0
	last_states.erase(id)
	return ok
func _resume_motion(id:int,f:PackedFloat32Array)->bool:
	var state:PackedFloat32Array=last_states.get(id,PackedFloat32Array())
	last_states.erase(id)
	if has_cuts(id) or (rising(id) and not recovery_clear(id,f)):runtime.animated(id,0);return true
	if state.size()==N*13:return runtime.handoff(id,_safe_handoff_state(state))>=0
	return _fresh(id,f,PackedFloat32Array(),0)
# A native contact plus a walkable surface is required; zero velocity at a
# ballistic apex is NOT ground support. The native contact flag alone can also
# mean touching a wall or another body.
func _supported_part(id:int,f:PackedFloat32Array,part:int)->bool:
	if not runtime.contact(id,part) or world==null:return false
	var p:=_p(_primitive_pose(id,f),part)
	var q:=_q(f,part)
	var local_rig:Array=actor_rigs.get(id,rig)
	var extent:float=float(local_rig[part]["radius"])+absf((q*Vector3.UP).z)*float(local_rig[part]["half"])
	if local_rig[part].get("boxed")!=null:
		var box:Array=local_rig[part]["boxed"]
		extent=absf((q*Vector3.RIGHT).z)*float(box[0])+absf((q*Vector3.UP).z)*float(box[1])+absf((q*Vector3.BACK).z)*float(box[2])
	var at:=Vector3(p.x,p.z,-p.y)
	var hit:=world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.035,at-Vector3.UP*(extent+0.11)))
	if hit.is_empty():return false
	var normal:Vector3=hit["normal"]
	return normal.y>0.55
func feet_supported(id:int,f:PackedFloat32Array=PackedFloat32Array())->bool:
	if f.is_empty():f=runtime.part_frames(id)
	return f.size()==N*7 and (_supported_part(id,f,3) or _supported_part(id,f,6))
func _grounded_for_getup(id:int,f:PackedFloat32Array)->bool:
	# A fallen flag on an upright body is not a reason to play a get-up clip.
	if f.size()!=N*7:return false
	var up:Vector3=(_p(f,12)-_p(f,0)).normalized()
	if up.z>0.60:
		# Broad builds can roll into a seated rest with the pelvis on the floor.
		return actor_rigs.get(id,rig)[0].has("primitive_bind") and up.z<.92 and runtime.is_fallen(id) and _supported_part(id,f,0)
	for part in [0,7,8,9,10,12,1,4,13,17,14,18]:
		if _supported_part(id,f,part):return true
	return false
# Baked FBX rotations relative to the final upright frame. Rebuild positions
# from the live joint anchors so one pair of clips covers every body size.
var rise_data:Dictionary={}
func _rise_sample(id:int,name:String,phase:float)->PackedFloat32Array:
	if not rise_data.has(name):
		var raw:=FileAccess.get_file_as_bytes("res://assets/animations/rise_"+name+".dat").to_float32_array()
		if raw.size()!=81*87:return PackedFloat32Array()
		rise_data[name]=raw
	var data:PackedFloat32Array=rise_data[name]
	var x:=clampf(phase,0,1)*80.0
	var a:=floori(x)*87
	var b:=mini(a+87,80*87)
	var u:=x-floorf(x)
	var local:Array=actor_rigs.get(id,rig)
	var out:=PackedFloat32Array()
	var ratio:=float(local[1].half+local[2].half)/maxf(.001,float(rig[1].half+rig[2].half))
	var root:=Vector3(data[a],data[a+1],data[a+2])
	root=root.lerp(Vector3(data[b],data[b+1],data[b+2]),u)*ratio
	for i in N:
		var j:=a+3+i*4
		var k:=b+3+i*4
		var q:=Quaternion(data[j],data[j+1],data[j+2],data[j+3]).normalized().slerp(Quaternion(data[k],data[k+1],data[k+2],data[k+3]).normalized(),u)
		var v:Array=local[i].frame.rot
		q=(q*Quaternion(v[0],v[1],v[2],v[3])).normalized()
		var pos:=root
		if i>0:
			var parent:int=local[i].parent
			pos=_p(out,parent)+_q(out,parent)*_vec(local[i].anchor_parent)-q*_vec(local[i].anchor)
		_put(out,pos,q)
	return out

func _on_plane(f:PackedFloat32Array,origin:Vector3,tilt:Quaternion,id:int)->PackedFloat32Array:
	var level:=_placed(f,tilt.inverse()*(-origin),tilt.inverse())
	return _placed(_ground_clip(level,0,id),origin,tilt)

func begin(id:int)->bool:
	if shot_locked(id):return false
	if action_states.has(id):interrupt_action(id)
	if frozen.has(id) or clips.is_empty() or runtime.is_dead(id) or runtime.is_severed(id,1) or runtime.is_severed(id,4) or runtime.is_severed(id,12):return false
	if rising(id):return true
	var lay:PackedFloat32Array=runtime.part_frames(id)
	if not _grounded_for_getup(id,lay) or not recovery_clear(id,lay):return false
	if has_cuts(id):return runtime.recover(id,1.0)>=0
	if active(id):cancel(id)
	# Choose the nearest authored start pose, including side-lying bodies.
	var name:="front"
	var best:=INF
	var turn:=Quaternion.IDENTITY
	var root:=Vector3.ZERO
	for candidate in ["front","back"]:
		var sample:=_rise_sample(id,candidate,0.0)
		if sample.size()!=147:continue
		var yaw:=_body_heading(lay)-_body_heading(sample)
		var q:=Quaternion(Vector3(0,0,1),yaw)
		var cost:=(_q(lay,0)).angle_to(q*_q(sample,0))+(_q(lay,10)).angle_to(q*_q(sample,10))
		if cost<best:
			best=cost;name=candidate;turn=q;root=_p(lay,0)-q*_p(sample,0)
	if best==INF:return false
	var ground:=_ground(lay)
	var origin:=_p(lay,0);origin.z=ground
	var at:=Vector3(origin.x,ground,-origin.y)
	var hit:=world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.25,at-Vector3.UP*.25,1))
	var normal:Vector3=hit.get("normal",Vector3.UP)
	if normal.y<.68:return false
	var tilt:=Quaternion(Vector3.BACK,Vector3(normal.x,-normal.z,normal.y).normalized())
	root.z=ground
	turn=tilt*turn
	var first:=_on_plane(_placed(_rise_sample(id,name,0.0),root,turn),origin,tilt,id)
	for i in range(5):
		if not recovery_clear(id,_on_plane(_placed(_rise_sample(id,name,float(i)/4.0),root,turn),origin,tilt,id)):return false
	runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
	runtime.task(id,"stop")
	runtime.animated(id,0)
	runtime.native_hazard(id,0,0);runtime.network_enable(id,0);runtime.network_lock(id,0)
	if runtime.recover(id,assistance)<0:
		runtime.network_enable(id,1);return false
	states[id]={"align":0.0,"aligned":false,"kind":"rise","origin":origin,"tilt":tilt,"clip":name,"t":0.0,"root":root,"turn":turn,"lay":lay,"first":first,"prev":lay,"ground":ground}
	return true
func cancel(id:int)->void:
	npc_stable.erase(id)
	completed_rise.erase(id)
	if states.has(id):
		if rising(id):
			# Rise never leaves the native solver. Drop only its motor targets;
			# never teleport or rebuild the actor during interruption.
			runtime.stable_animator(id,PackedFloat32Array(),PackedFloat32Array())
			runtime.pose_target(id,PackedFloat32Array())
			runtime.recover(id,0.0);runtime.animated(id,0);runtime.network_lock(id,0);runtime.network_enable(id,1)
			if not runtime.is_dead(id):
				var actual:PackedFloat32Array=runtime.part_frames(id)
				if actual.size()==N*7 and feet_supported(id,actual) and (_p(actual,12)-_p(actual,0)).normalized().z>0.72:runtime.task(id,"restore balance")
				else:runtime.task(id,"relax")
			states.erase(id);still[id]=0.0;cooldown[id]=0.75;return
		var pose:PackedFloat32Array=runtime.part_frames(id)
		if runtime.is_dead(id) or pose.size()!=N*7 or not _resume_motion(id,pose):
			runtime.animated(id,0)
			if not runtime.is_dead(id):runtime.task(id,"balance")
		states.erase(id)
	still[id]=0.0
	cooldown[id]=0.75
func shot_interrupt(id:int)->void:
	completed_rise.erase(id)
	blunt_reactions.erase(id) # a genuine gunshot restores the full native lock policy
	if shot_locked(id):
		shot_reactions[id]=0.35;return
	# Leave animation mode once, then keep the same native Agent for subsequent shots.
	runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
	if frozen.has(id):freeze(id,false)
	interrupt_action(id)
	if active(id):cancel(id)
	shot_reactions[id]=0.35
	still[id]=0.0
func melee_interrupt(id:int)->void:
	shot_interrupt(id)
	blunt_reactions[id]=true
	shot_reactions[id]=0.08
func cancel_melee_interrupt(id:int)->void:
	if blunt_reactions.has(id):
		blunt_reactions.erase(id);shot_reactions.erase(id)
func shot_locked(id:int)->bool:
	return shot_reactions.has(id)
func erase(id:int)->void:
	npc_stable.erase(id)
	completed_rise.erase(id)
	actor_rigs.erase(id)
	native_reaction_hold.erase(id);aim_states.erase(id)
	states.erase(id);still.erase(id);cooldown.erase(id);shot_reactions.erase(id);blunt_reactions.erase(id);profiles.erase(id);frozen.erase(id);action_states.erase(id);last_states.erase(id)
func settle_shot(id:int,dt:float)->void:
	native_reaction_hold[id]=maxf(0.0,float(native_reaction_hold.get(id,0.0))-dt)
	# Runs for dead, fallen and living actors, independently of animation ownership.
	if not shot_locked(id):return
	if runtime.task_running(id):
		shot_reactions[id]=0.08 if blunt_reactions.has(id) else 0.35;return
	shot_reactions[id]=maxf(0.0,float(shot_reactions[id])-dt)
	if float(shot_reactions[id])>0.0:return
	shot_reactions.erase(id);blunt_reactions.erase(id);cooldown[id]=0.0
	if not runtime.is_dead(id) and not runtime.is_fallen(id) and not runtime.is_balancing(id):runtime.task(id,"balance")
# The clip has an absolute pelvis orientation while PSAnimate drives
# relative joints only. A bounded, balanced impulse couple supplies the
# missing root torque without pinning anything or disabling contacts.
func _rise_root_turn(id:int,actual:PackedFloat32Array,target:PackedFloat32Array,dt:float,rolling:bool=false,part:int=0)->void:
	var error:Quaternion=(_q(target,part)*_q(actual,part).inverse()).normalized()
	if error.w<0.0:error=Quaternion(-error.x,-error.y,-error.z,-error.w)
	var angle:float=error.get_angle()
	var angular:=Vector3.ZERO
	var motion:PackedFloat32Array=runtime.part_motion(id)
	if motion.size()>part*6+5:angular=Vector3(motion[part*6+3],motion[part*6+4],motion[part*6+5])
	var torque:Vector3=-angular*18.0
	if angle>0.001:torque+=error.get_axis()*angle*(220.0 if rolling else 110.0)
	torque=torque.limit_length(260.0 if rolling else 130.0)
	if torque.length_squared()<0.01:return
	var axis:Vector3=torque.normalized()
	var lever:Vector3=axis.cross(Vector3.UP if absf(axis.y)<0.85 else Vector3.RIGHT).normalized()*0.18
	var impulse:Vector3=torque.cross(lever)*(dt/(2.0*lever.length_squared()))
	var p:Vector3=_p(actual,part)
	var a:Vector3=p+lever;var b:Vector3=p-lever
	var j:=Vector3(impulse.x,impulse.z,-impulse.y)
	runtime.impulse(id,part,Vector3(a.x,a.z,-a.y),j)
	runtime.impulse(id,part,Vector3(b.x,b.z,-b.y),-j)

func tick(id:int,dt:float,automatic:bool,held:bool,_override:PackedFloat32Array)->String:
	if completed_rise.has(id):
		completed_rise[id]=maxf(0.0,float(completed_rise[id])-dt)
		if float(completed_rise[id])<=0.0 or held or runtime.is_dead(id):completed_rise.erase(id)
	if shot_locked(id):return ""
	if frozen.has(id) or action_states.has(id):return ""
	cooldown[id]=maxf(0.0,float(cooldown.get(id,0.0))-dt)
	if held or runtime.is_dead(id):
		if active(id):cancel(id)
		return ""
	if rising(id):
		var st:Dictionary=states[id]
		if not st.get("aligned",true):
			var actual_pose:PackedFloat32Array=runtime.part_frames(id)
			if actual_pose.size()!=147 or has_cuts(id):cancel(id);return "Get-up alignment interrupted"
			st.align=float(st.align)+dt
			# Drive local joint rotations physically; no body placement while aligning.
			var weight:=smoothstep(0.0,0.64,float(st.align))
			var weights:=PackedFloat32Array();weights.resize(N)
			for i in range(1,N):weights[i]=weight
			var target:PackedFloat32Array=st.first
			var error:=0.0
			for i in range(1,N):
				var parent:int=actor_rigs.get(id,rig)[i].parent
				error+=(_q(actual_pose,parent).inverse()*_q(actual_pose,i)).angle_to(_q(target,parent).inverse()*_q(target,i))
			if runtime.stable_animator(id,target,weights)<0:
				cancel(id);return "Get-up alignment motor unavailable"
			# Softly align toward the selected FBX first frame. No forced back roll,
			# no lifted pelvis or frozen animation frame pretending to be a roll.
			var root_error:float=_q(actual_pose,0).angle_to(_q(target,0))
			if not recovery_clear(id,target) or runtime.velocity(id).length()>3.0:
				cancel(id);return "Get-up alignment interrupted"
			if runtime.pose_target(id,target)<0:cancel(id);return "Get-up alignment target unavailable"
			_rise_root_turn(id,actual_pose,target,dt*weight)
			if float(st.align)>3.5:
				cancel(id);return "Get-up alignment blocked"

			if float(st.align)>.64 and root_error<0.65 and error/float(N-1)<.55:
				# Re-anchor the entire clip to the settled live pelvis. Preserve yaw
				# and terrain alignment; only then enter the existing clip route.
				var shift:Vector3=_p(actual_pose,0)-_p(target,0);shift.z=0.0
				st.root+=shift;st.origin+=shift
				st.first=_on_plane(_placed(_rise_sample(id,st.clip,0.0),st.root,st.turn),st.origin,st.tilt,id)
				if not recovery_clear(id,st.first):cancel(id);return "Get-up alignment blocked"
				runtime.stable_animator(id,PackedFloat32Array(),PackedFloat32Array());runtime.network_lock(id,0)
				# Keep the original clip and timing, but use finite muscle/root assistance
				# instead of kinematic placement. Fred remains a colliding native actor.
				if runtime.pose_target(id,st.first)<0:cancel(id);return "Get-up muscle motor unavailable"
				st.aligned=true;st.lay=actual_pose;st.prev=actual_pose;st["stable"]=0.0

			return ""
		st["t"]=float(st["t"])+dt
		var t:float=st["t"]
		var source_duration:float=4.63333333333333 if st.clip=="front" else 11.4666666666667
		# Keep the FBX sample clock untouched; cut only the standing/settling tail.
		var duration:float=3.48 if st.clip=="front" else 9.75
		var actual:PackedFloat32Array=runtime.part_frames(id)
		if actual.size()!=147 or (t>.65 and (_p(actual,0).distance_to(_p(st.prev,0))>0.85 or runtime.velocity(id).length()>4.0)):
			cancel(id);return "Get-up interrupted"
		var f:=_on_plane(_placed(_rise_sample(id,st.clip,minf(t,duration)/source_duration),st.root,st.turn),st.origin,st.tilt,id)
		# Playback uses the original baked FBX time and joint targets without
		# procedural stance blending. Keep the native solver enabled for contacts.
		if has_cuts(id) or not recovery_clear(id,f):cancel(id);return "Get-up paused: blocked or injured"
		# Relative-joint motion follows the same authored pose at full fidelity.
		# Root assistance is force limited by the SDK, so other Freds and props
		# can impede, push or topple the rising actor naturally.
		var weights:=PackedFloat32Array();weights.resize(N)
		for i in range(1,N):weights[i]=1.0
		if runtime.stable_animator(id,f,weights)<0 or runtime.pose_target(id,f)<0:
			cancel(id);return "Get-up physical motor failed"
		_rise_root_turn(id,actual,f,dt*(1.65 if st.clip=="front" else 1.0))
		# A finite chest assist follows the authored torso heading, especially during the prone push-up.
		if t>duration*.45:_rise_root_turn(id,actual,f,dt*(1.65 if st.clip=="front" else 0.75),false,10)
		st["prev"]=f
		var up:Vector3=(_p(actual,12)-_p(actual,0)).normalized()
		var supported:bool=feet_supported(id,actual)
		var pelvis:Vector3=_p(actual,0)
		var foot_z:float=minf(_p(actual,3).z,_p(actual,6).z)
		var stable:bool=supported and up.z>0.80 and pelvis.z-foot_z>0.40 and runtime.velocity(id).length()<0.85
		st["stable"]=minf(0.25,float(st.get("stable",0.0))+dt) if stable else maxf(0.0,float(st.get("stable",0.0))-dt*0.25)
		if OS.has_feature("editor") and DisplayServer.get_name()=="headless" and int(t*60.0)%60==0:
			print("PHYSICAL RISE ",id," t=",t," up=",up.z," root_height=",pelvis.z-foot_z," target_z=",_p(f,0).z," actual_z=",pelvis.z," supported=",supported," stable=",st.stable)
		# Immediately hand back the actual colliding body when the clip has
		# regained stance, rather than playing the original standing tail.
		if t>=duration and float(st.stable)>=0.10:
			runtime.stable_animator(id,PackedFloat32Array(),PackedFloat32Array())
			runtime.pose_target(id,PackedFloat32Array());runtime.recover(id,0.0)
			runtime.network_lock(id,0);runtime.task(id,"restore balance");runtime.network_enable(id,1)
			if runtime.is_fallen(id) or not runtime.is_balancing(id):
				# Legacy DBM may retain its fallen latch. Rearm from the measured
				# physical body only, never the animated target.
				var neutral:PackedFloat32Array=_sample_actor(id,"idle",0.0)
				var yaw:float=_body_heading(actual)-_body_heading(neutral) if neutral.size()==N*7 else 0.0
				runtime.rearm_idle(id,_handoff_state(id,actual,PackedFloat32Array(),0.0),yaw)
			completed_rise[id]=0.30;states.erase(id);still[id]=0.0;cooldown[id]=0.35
			return "Original FBX get-up complete — native bodyBalance"
		if t>duration+1.50:
			cancel(id);return "Get-up interrupted: physical stance blocked"
		return ""
	if active(id) or not automatic or float(cooldown[id])>0.0:return ""
	var frames:PackedFloat32Array=runtime.part_frames(id)
	if frames.size()!=N*7:return ""
	if not _grounded_for_getup(id,frames):
		still[id]=0.0
		return ""
	var v:Vector3=runtime.velocity(id)
	if v.length()<0.35:still[id]=float(still.get(id,0.0))+dt
	else:still[id]=0.0
	# Require a full stationary second ON the surface, never the SDK fallen bit alone.
	if float(still[id])>=1.0 and begin(id):return "Adaptive get-up"
	return ""
func _view_clip_heading(name:String)->float:
	if view_clip_headings.has(name):return float(view_clip_headings[name])
	var side_sum:=Vector2.ZERO
	for i in range(8):
		var f:PackedFloat32Array=_sample(name,float(i)/8.0)
		if f.size()!=N*7:continue
		var side:Vector3=_p(f,18)-_p(f,14)
		side_sum+=Vector2(side.x,side.y).normalized()
	var heading:float=atan2(side_sum.y,side_sum.x) if side_sum.length_squared()>0.001 else 0.0
	view_clip_headings[name]=heading
	return heading
func locomotion(id:int,move:Vector2,camera_yaw:float,dt:float,held:bool,world:World3D)->bool:
	if has_cuts(id):
		if active(id):cancel(id)
		return false
	if shot_locked(id) or float(native_reaction_hold.get(id,0.0))>0.0 or frozen.has(id) or (action_states.has(id) and not action_states[id].get("upper",false)) or clips.is_empty() or not enabled or rising(id) or runtime.is_severed(id,1) or runtime.is_severed(id,4):return false
	var role:String=profiles.get(id,"normal")
	var view_active:bool=player_view_owner!=null and player_view_owner.animated_active(id)
	if held or runtime.is_dead(id) or (move.length()<0.12 and not active(id) and not action_states.has(id) and not animated_idle and role=="normal" and not view_active):
		if active(id):cancel(id)
		return false
	if float(cooldown.get(id,0.0))>0.0:return false
	if not active(id):
		if not feet_supported(id):return false
		if runtime.is_fallen(id) or runtime.velocity(id).length()>1.4 or float(cooldown.get(id,0.0))>0:return false
		if not runtime.is_balancing(id) and role=="normal":return false
		var lay:PackedFloat32Array=runtime.part_frames(id)
		if lay.size()!=N*7:return false
		runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
		runtime.task(id,"stop");runtime.animated(id,1)
		states[id]={"kind":"walk","t":0.0,"root":Vector3(_p(lay,0).x,_p(lay,0).y,_floor(lay)+1.0),"prev":lay,"lay":lay,"turn":Quaternion(Vector3(0,0,1),_body_heading(lay)),"blend_t":0.0}
	var st:Dictionary=states[id]
	var forward:=Vector3(-sin(camera_yaw),cos(camera_yaw),0)
	var right:=Vector3(cos(camera_yaw),sin(camera_yaw),0)
	var direction:Vector3=(forward*move.y+right*move.x).normalized()
	var idle_now:=move.length()<0.12
	var old_turn:Quaternion=st["turn"]
	if view_active:
		var prior:float=float(st.get("view_heading",player_view_owner.facing_reference(id,st["prev"])))
		st["view_heading"]=player_view_owner.animated_body_heading(id,prior,dt,not idle_now)
	elif not idle_now:
		var target_turn:=Quaternion(Vector3(0,0,1),atan2(-direction.x,direction.y))
		st["turn"]=old_turn.slerp(target_turn,minf(1,dt*Locomotion.TURN_RATE))
	var was_moving:bool=bool(st.get("moving",false))
	var firing:bool=action_states.has(id) and action_states[id].get("upper",false)
	if not idle_now:
		st.erase("stop_clip")
		st["last_direction"]=direction
		st["last_gait"]=gait
		st["moving"]=true
	elif was_moving:
		st["moving"]=false
		var last_clip:String=st.get("last_clip","walk")
		var phase:float=fposmod(float(st["t"]),float(clips[last_clip]["duration"]))/float(clips[last_clip]["duration"])
		var side:String="l" if phase<0.5 else "r"
		var stop_name:String=str(st.get("last_gait","walk"))+"_stop_"+side
		if clips.has(role+"_"+stop_name):stop_name=role+"_"+stop_name
		# No forward stopping animation after a backward/sideways step.
		if clips.has(stop_name) and not (view_active and last_clip.begins_with("combat_walk_strafe_")):
			st["stop_clip"]=stop_name
			var actual:PackedFloat32Array=runtime.part_frames(id)
			var heading:float=_body_heading(actual) if actual.size()==N*7 else _body_heading(st["prev"])
			st["stop_direction"]=st.get("last_direction",Vector3(-sin(heading),cos(heading),0)) if view_active else Vector3(-sin(heading),cos(heading),0)
			st["turn"]=Quaternion(Vector3(0,0,1),heading-_body_heading(_sample(stop_name,0.0)))
	var stopping:bool=idle_now and st.has("stop_clip")
	if stopping:direction=st.get("stop_direction",Vector3.ZERO)
	if idle_now and not stopping and not firing and role=="normal" and not animated_idle and not view_active:
		cancel(id);return false
	var active_clip:String=str(st["stop_clip"]) if stopping else ("idle" if idle_now else gait)
	if view_active and not stopping and not idle_now:
		var directional:String=player_view_owner.directional_clip(move,gait)
		if clips.has(directional):active_clip=directional
	if not stopping and idle_now and _wilma(id):active_clip="idle"
	elif not stopping and clips.has(role+"_"+active_clip):active_clip=role+"_"+active_clip
	if view_active:
		st["turn"]=Quaternion(Vector3(0,0,1),float(st["view_heading"])-_view_clip_heading(active_clip))
	if str(st.get("last_clip",""))!=active_clip:
		st["last_clip"]=active_clip
		st["t"]=0.0
		st["blend_t"]=0.0
		st["lay"]=runtime.part_frames(id)
	var duration:float=clips[active_clip]["duration"]
	var travel:float=clips[active_clip]["travel"]
	var root:Vector3=st["root"]
	var gait_rate:float=1.0
	if not stopping and not idle_now and travel>0.001 and duration>0.001:
		# Keep root displacement and clip cadence synchronized to avoid foot sliding.
		gait_rate=clampf(Locomotion.target_speed(gait!="walk")*duration/travel,0.65,3.2 if view_active else 2.0)
	var next:=root+direction*(travel/duration)*move.length()*dt*gait_rate
	if stopping:
		var progress:Array=clips[active_clip]["root_progress"]
		var old_phase:float=clampf(float(st["t"])/duration,0.0,1.0)
		var new_phase:float=clampf((float(st["t"])+dt)/duration,0.0,1.0)
		next=root+direction*maxf(0.0,_curve_sample(progress,new_phase)-_curve_sample(progress,old_phase))
	# Stop animated movement at a wall or a missing ground support rather than passing through it.
	var a:=Vector3(root.x,root.z-0.45,-root.y)
	var b:=Vector3(next.x,next.z-0.45,-next.y)
	if not idle_now or stopping:
		var wall:=world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b+Vector3(direction.x,0,-direction.y)*0.25))
		if not wall.is_empty():cancel(id);return false
	var floor_hit:=world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(next.x,root.z+0.35,-next.y),Vector3(next.x,root.z-1.5,-next.y)))
	if floor_hit.is_empty() or absf(float(floor_hit["position"].y)-(root.z-1.0))>0.35:cancel(id);return false
	next.z=lerpf(root.z,float(floor_hit["position"].y)+1.0,minf(1,dt*16.0))
	st["root"]=next;st["t"]=float(st["t"])+dt*(1.0 if idle_now else move.length()*gait_rate)
	var clip_phase:float=clampf(float(st["t"])/duration,0,1) if stopping else fposmod(float(st["t"]),duration)/duration
	var f:=_ground_clip(_placed(_sample_actor(id,active_clip,clip_phase),next,st["turn"]),next.z-1.0,id)
	if role!="normal" and not _wilma(id):f=_foot_ik(f,next.z-1.0,world)
	st["blend_t"]=float(st.get("blend_t",0.0))+dt
	var fade:float=smoothstep(0.0,0.22,float(st["blend_t"]))
	if fade<1.0:
		var blend:=PackedFloat32Array()
		for i in range(N):_put(blend,_p(st["lay"],i).lerp(_p(f,i),fade),_q(st["lay"],i).slerp(_q(f,i),fade).normalized())
		f=blend
	if firing or aim_states.has(id):f=_upper_layer(id,f)
	elif view_active:f=player_view_owner.animated_overlay(id,f)
	if not _apply(id,f,st["prev"],dt):cancel(id);return false
	st["prev"]=f
	if stopping and float(st["t"])>=duration:st.erase("stop_clip")
	return true

func action(id:int,name:String,heading:float=NAN)->bool:
	if shot_locked(id) or float(native_reaction_hold.get(id,0.0))>0.0 or not clips.has(name) or frozen.has(id) or rising(id) or runtime.is_dead(id) or runtime.is_fallen(id):return false
	var lay:PackedFloat32Array=runtime.part_frames(id)
	if lay.size()!=N*7:return false
	if name.ends_with("_fire"):
		action_states[id]={"clip":name,"t":0.0,"upper":true,"heading":heading}
		return true
	if not active(id) and not feet_supported(id):return false
	var first:=_sample_actor(id,name,0.0)
	var turn:=Quaternion(Vector3(0,0,1),(heading if is_finite(heading) else _body_heading(lay))-_body_heading(first))
	var ground:=_ground(lay)
	var root:=_p(lay,0)-turn*_p(first,0)
	root.z=ground+1.0
	states.erase(id)
	runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
	runtime.task(id,"stop")
	runtime.animated(id,1)
	action_states[id]={"clip":name,"t":0.0,"root":root,"turn":turn,"ground":ground,"lay":lay,"prev":lay}
	return true
func action_tick(id:int,dt:float)->void:
	if not action_states.has(id):return
	var st:Dictionary=action_states[id]
	var old_t:float=float(st["t"])
	st["t"]=old_t+dt*float(st.get("playback",1.0))
	var duration:float=clips[st["clip"]]["duration"]
	if st.get("upper",false):
		if float(st["t"])>=duration:action_states.erase(id)
		return
	if st.get("hero_combat",false) and world!=null:
		# Clip root travel is stored separately in the imported animation bank.
		var travel:float=float(clips[st["clip"]].get("travel",0.0))
		var heading:float=float(st.get("hero_heading",0.0))
		var direction:=Vector3(-sin(heading),cos(heading),0)
		var old_phase:float=clampf(old_t/duration,0.0,1.0)
		var phase:float=clampf(float(st["t"])/duration,0.0,1.0)
		var amount:float=minf(travel,0.65)*(smoothstep(0.1,0.65,phase)-smoothstep(0.1,0.65,old_phase))
		var start:Vector3=st["root"];var next:Vector3=start+direction*amount
		var a:=Vector3(start.x,start.z-0.45,-start.y);var b:=Vector3(next.x,next.z-0.45,-next.y)
		var wall:=world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b+Vector3(direction.x,0,-direction.y)*0.20))
		var ground:=world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(next.x,start.z+0.25,-next.y),Vector3(next.x,start.z-1.4,-next.y)))
		if wall.is_empty() and not ground.is_empty() and absf(float(ground["position"].y)-float(st["ground"]))<0.30:
			st["ground"]=float(ground["position"].y);next.z=float(st["ground"])+1.0;st["root"]=next
	var f:=_ground_clip(_placed(_sample_actor(id,st["clip"],float(st["t"])/duration),st["root"],st["turn"]),float(st["ground"]),id)
	var k:=1.0-clampf(float(st["t"])/0.15,0,1)
	var first:=_ground_clip(_placed(_sample_actor(id,st["clip"],0.0),st["root"],st["turn"]),float(st["ground"]),id)
	f=_blend_offset(f,first,st["lay"],k)
	if not _apply(id,f,st["prev"],dt) or float(st["t"])>=duration:
		interrupt_action(id)
	else:st["prev"]=f
func interrupt_action(id:int)->void:
	if not action_states.has(id):return
	var upper:bool=action_states[id].get("upper",false)
	action_states.erase(id)
	if upper:return
	var f:PackedFloat32Array=runtime.part_frames(id)
	if runtime.is_dead(id) or f.size()!=N*7 or not _resume_motion(id,f):
		runtime.animated(id,0)
		runtime.task(id,"balance")
func freeze(id:int,on:bool)->void:
	if on:
		interrupt_action(id);cancel(id)
		runtime.animated(id,1)
		frozen[id]=runtime.part_frames(id)
	else:
		if not frozen.has(id):return
		var f:PackedFloat32Array=runtime.part_frames(id)
		frozen.erase(id)
		if runtime.is_dead(id) or not _fresh(id,f,PackedFloat32Array(),0):runtime.animated(id,0)
func rotate_frozen(id:int,axis:Vector3,angle:float)->void:
	if not frozen.has(id):return
	var f:PackedFloat32Array=runtime.part_frames(id)
	if f.size()!=N*7:return
	var pivot:=_p(f,0)
	var q:=Quaternion(axis.normalized(),angle)
	var out:=PackedFloat32Array()
	for i in range(N):_put(out,pivot+q*(_p(f,i)-pivot),q*_q(f,i))
	_apply(id,out,PackedFloat32Array(),0)
	frozen[id]=out

func _write(f:PackedFloat32Array,i:int,p:Vector3,q:Quaternion)->void:
	var j:=i*7
	f[j]=p.x;f[j+1]=p.y;f[j+2]=p.z
	f[j+3]=q.x;f[j+4]=q.y;f[j+5]=q.z;f[j+6]=q.w
func _anchor(i:int)->Vector3:
	var a:Array=rig[i]["anchor"]
	return Vector3(a[0],a[1],a[2])
func _foot_ik(f:PackedFloat32Array,ground:float,w:World3D)->PackedFloat32Array:
	# Stance feet only: analytic two-bone IK in the native Z-up joint coordinates.
	# Preserve the imported pose's knee pole and all three link lengths.
	for leg in [[1,2,3],[4,5,6]]:
		var u:int=leg[0];var l:int=leg[1];var e:int=leg[2]
		var qu:=_q(f,u);var ql:=_q(f,l);var qe:=_q(f,e)
		var foot:=_p(f,e)
		var extent:float=float(rig[e]["radius"])+absf((qe*Vector3.UP).z)*float(rig[e]["half"])
		if rig[e].get("boxed")!=null:
			var h:Array=rig[e]["boxed"]
			extent=absf((qe*Vector3.RIGHT).z)*float(h[0])+absf((qe*Vector3.UP).z)*float(h[1])+absf((qe*Vector3.BACK).z)*float(h[2])
		var sole:=foot.z-extent
		if sole-ground>0.14:continue
		var hit:=w.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(foot.x,sole+0.30,-foot.y),Vector3(foot.x,sole-0.24,-foot.y)))
		if hit.is_empty():continue
		var delta:=clampf(float(hit["position"].y)+0.012-sole,-0.16,0.16)
		if absf(delta)<0.006:continue
		var a:=_p(f,u)+qu*_anchor(u);var b:=_p(f,l)+ql*_anchor(l);var c:=foot+qe*_anchor(e)
		var ab:=b-a;var bc:=c-b;var length1:=ab.length();var length2:=bc.length()
		if length1<0.01 or length2<0.01:continue
		var goal:=c+Vector3(0,0,delta);var line:=goal-a
		if line.length()<0.01:continue
		var direction:=line.normalized()
		var distance:=clampf(line.length(),absf(length1-length2)+0.001,length1+length2-0.001)
		var pole:=ab-direction*ab.dot(direction)
		if pole.length_squared()<0.000001:continue
		pole=pole.normalized()
		var along:float=(length1*length1+distance*distance-length2*length2)/(2.0*distance)
		var knee:=a+direction*along+pole*sqrt(maxf(0,length1*length1-along*along))
		var ankle:=a+direction*distance
		var nu:Quaternion=(Quaternion(ab.normalized(),(knee-a).normalized())*qu).normalized()
		var nl:Quaternion=(Quaternion(bc.normalized(),(ankle-knee).normalized())*ql).normalized()
		_write(f,u,a-nu*_anchor(u),nu)
		_write(f,l,knee-nl*_anchor(l),nl)
		_write(f,e,ankle-qe*_anchor(e),qe)
	return f

func _curve_sample(values:Array,phase:float)->float:
	var x:float=clampf(phase,0.0,1.0)*float(values.size()-1)
	var i:int=int(floor(x))
	return lerpf(float(values[i]),float(values[mini(i+1,values.size()-1)]),x-float(i))

func _upper_layer(id:int,base:PackedFloat32Array)->PackedFloat32Array:
	var firing:bool=action_states.has(id) and action_states[id].get("upper",false)
	var st:Dictionary=action_states[id] if firing else aim_states[id]
	var duration:float=clips[st["clip"]]["duration"]
	var t:float=st["t"]
	var gun:=_sample_actor(id,st["clip"],clampf(t/duration,0,1))
	var weight:float=smoothstep(0.0,0.12,t)
	if firing and not aim_states.has(id):weight=minf(weight,1.0-smoothstep(maxf(0.12,duration-0.18),duration,t))
	var out:=base.duplicate()
	var heading:float=st.get("heading",NAN)
	var twist:float=clampf(wrapf(heading-_body_heading(base),-PI,PI),-1.15,1.15) if is_finite(heading) else 0.0
	var local_rig:Array=actor_rigs.get(id,rig)
	for i in range(7,N):
		var parent:int=local_rig[i]["parent"]
		var local:Quaternion=_q(base,parent).inverse()*_q(base,i)
		var target:Quaternion=_q(gun,parent).inverse()*_q(gun,i)
		var q:Quaternion=(_q(out,parent)*local.slerp(target,weight)).normalized()
		if i==7:q=(Quaternion(Vector3(0,0,1),twist*weight)*q).normalized()
		var anchor:Array=local_rig[i]["anchor_parent"]
		var pos:Vector3=_p(out,parent)+_q(out,parent)*_vec(anchor)-q*_vec(local_rig[i]["anchor"])
		_write(out,i,pos,q)
	return out

func set_aim(id:int,clip:String,heading:float,dt:float)->void:
	if not clips.has(clip) or shot_locked(id) or rising(id) or frozen.has(id) or runtime.is_dead(id):
		aim_states.erase(id);return
	if not aim_states.has(id) or aim_states[id]["clip"]!=clip:aim_states[id]={"clip":clip,"t":0.0,"heading":heading}
	aim_states[id]["t"]=minf(float(aim_states[id]["t"])+dt,float(clips[clip]["duration"]))
	aim_states[id]["heading"]=heading

