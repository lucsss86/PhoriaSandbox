extends SceneTree
# Standalone host-perception test; no native SDK build or runtime required.
const Awareness = preload("res://scripts/delirium_awareness.gd")

class FakeRuntime:
	var frame_reads:int=0
	var motion_reads:int=0
	var messages:Array[String]=[]
	var frames:Dictionary={}
	var motion:Dictionary={}
	func part_frames(id:int)->PackedFloat32Array:
		frame_reads+=1
		return frames[id]
	func part_motion(id:int)->PackedFloat32Array:
		motion_reads+=1
		return motion[id]
	func velocity(_id:int)->Vector3:return Vector3.ZERO
	func is_balancing(_id:int)->bool:return true
	func message(_id:int,m:String)->int:messages.append(m);return 0

class FakeHost:
	var runtime:=FakeRuntime.new()
	var agents:Dictionary={}
	var props:Array=[]
	var static_boxes:Array=[]
	var native_static_mesh:=false
	var sandbox=null

var failed:int=0
func check(ok:bool,description:String)->void:
	if not ok:
		failed+=1
		push_error(description)

func _initialize()->void:
	call_deferred("_run")

func _run()->void:
	var host:=FakeHost.new()
	var perception=Awareness.new(host)
	var actor:=Node3D.new()
	root.add_child(actor)
	host.agents[0]={"root":actor}
	var frames:=PackedFloat32Array()
	frames.resize(147)
	var motion:=PackedFloat32Array()
	motion.resize(126)
	host.runtime.frames[0]=frames
	host.runtime.motion[0]=motion
	perception._scan_sources()
	check(host.runtime.frame_reads==0 and host.runtime.motion_reads==0,"solo scan does not read native actor poses")
	check(perception.character_packet(0).is_empty(),"solo actor has no character hazard")
	check(host.runtime.frame_reads==0 and host.runtime.motion_reads==0,"empty character scan does not read native actor poses")
	var other:=Node3D.new()
	root.add_child(other)
	host.agents[1]={"root":other}
	var other_frames:=frames.duplicate()
	var other_motion:=motion.duplicate()
	for part in [0,9,12]:
		other_frames[part*7]=1.8
		other_motion[part*6]=-4.0
	host.runtime.frames[1]=other_frames
	host.runtime.motion[1]=other_motion
	perception._scan_sources()
	perception.hazard_time=0.10
	var packet:Dictionary=perception.character_packet(0)
	check(not packet.is_empty(),"moving character is still detected")
	check(packet.get("id",0)==int(other.get_instance_id()&0x7fffffff),"correct hazard owner")
	check(perception.character_packet(1).is_empty(),"never treat self as character hazard")
	var t:=Transform3D(Basis(Vector3.UP,0.37),Vector3(0.5,0.1,-0.4))
	var h:=Vector3(0.3,0.6,0.2)
	for point in [Vector3.ZERO,t.origin,Vector3(1,2,3),Vector3(-1,0,0)]:
		check(perception._surface(point,t,h).is_equal_approx(perception._surface_cached(point,t,h,t.affine_inverse())),"cached surface agrees with direct transform")
	var state:Dictionary=perception.state(0)
	perception._look(0,state,Vector3.ZERO,Vector3.ZERO,1.0/60.0)
	perception._look(0,state,Vector3.RIGHT,Vector3.ZERO,1.0/60.0)
	check(state.gaze.x>0.25 and state.gaze.x<0.35,"headlook faster, still smoothed")
	check(host.runtime.messages[-1].contains("stiffness=9"),"headlook uses responsive native motor")
	check(not host.runtime.messages[-1].contains("start=true"),"headlook updates without restarting")
	actor.queue_free()
	other.queue_free()
	print("Awareness hotpath smoke: ", "PASS" if failed==0 else "FAIL (%d)"%failed)
	quit(0 if failed==0 else 1)
