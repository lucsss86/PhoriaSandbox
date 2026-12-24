extends RefCounted
## Port of Delirium room Meat::hurt/level/data and meat_tick. Uses the real
## Skate scoring_wipeouts tables and native SDK part motion/contacts.
## Original retail art is rendered by skate_original_hud.gd. APT VM is not executed.
const PARTS=[12,11,16,15,14,13,20,19,18,17,10,9,8,7,3,3,2,1,6,6,5,4,0,12,0]
const NAMES=["Pelvis","Left Femur","Left Tibia","Left Ankle","Right Femur","Right Tibia","Right Ankle","Coccyx","Lower Spine","Ribs","Upper Spine","Neck","Skull","Left Collarbone","Left Humerus","Left Forearm","Left Wrist","Right Collarbone","Right Humerus","Right Forearm","Right Wrist"]
const HIT=2.0
const DAMAGE=1.2 # slot 136, pinned in this project's number profiles
const MAX_AGE=12.0
const HOLD=4.0
const XRAY=40.0/60.0
var host
var enabled:=true
var xray_enabled:=true
var actor:=-1
var engine:=false
var table:Dictionary={}
var prev_pos:Array[Vector3]=[]
var prev_vel:Array[Vector3]=[]
var prev_rot:=Quaternion.IDENTITY
var sums:=PackedFloat32Array()
var peaks:=PackedFloat32Array()
var broken:Dictionary={}
var age:=0.0
var still:=0.0
var done:=-1.0
var speed:=0.0
var top:=0.0
var low:=0.0
var air:=0.0
var turn:=0.0
var flip:=0.0
var spin:=0.0
var impact_energy:=0.0
var xray_time:=0.0
var shown:=false
var continuous:=false
var native_levels:=PackedFloat32Array()
var native_table:=PackedFloat32Array()
var use_native:=false
const HIGHLIGHT_SECONDS:float=1.6
const HIGHLIGHT_FADE:float=0.7
var hit_flash:Dictionary={}
var highlight_level:Dictionary={}
var last_damage:=0.0
var best:=0
func _init(studio)->void:
	host=studio
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/skate3/hom-scoring.json"))
	if data is Dictionary:
		table=data
		for row in table.get("bones",[]):
			for j in range(4):
				var link:Array=row["links"][j] if j<row["links"].size() else [-1,0.0]
				native_table.append(float(link[0]));native_table.append(float(link[1]))
			for pair in row["injury"]:native_table.append(float(pair[0]));native_table.append(float(pair[1]))
func build(tab:VBoxContainer,root:Control)->void:
	host._heading(tab,"HALL OF MEAT")
	host._check(tab,"Hall of Meat scoring",enabled,func(v):
		enabled=v
		if not v:clear())
	host._check(tab,"X-ray on injury",xray_enabled,func(v):xray_enabled=v)
	host._info(tab,"Uses the original Skate 3 scoring graphs and 25-region injury table. Native Delirium collision motion drives the scoring. Retail artwork is rendered in Godot.")
func clear()->void:
	if actor>=0 and host.runtime!=null and host.runtime.has_method("hom_clear"):host.runtime.hom_clear(actor)
	actor=-1;xray_time=0.0;prev_pos.clear();prev_vel.clear();native_levels.clear();hit_flash.clear();highlight_level.clear();use_native=false;last_damage=0.0
func start(id:int,entry_speed:float,native_wipeout:bool)->void:
	if not enabled or not host.agents.has(id):return
	clear();actor=id;engine=native_wipeout;age=0.0;still=0.0;done=-1.0;speed=entry_speed;air=0.0;turn=0.0;flip=0.0;spin=0.0;impact_energy=0.0;shown=false;broken.clear()
	sums.resize(25);sums.fill(0.0);peaks.resize(25);peaks.fill(0.0)
	use_native=host.runtime.has_method("hom_reset") and native_table.size()==500 and host.runtime.hom_reset(id,native_table)>=0
	var center:Vector3=host.runtime.center(id);top=center.y;low=center.y
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	var motion:PackedFloat32Array=host.runtime.part_motion(id)
	if f.size()==147:
		prev_rot=_rotation(f)
		for i in range(21):
			prev_pos.append(_vec(f,i*7))
			prev_vel.append(_vec(motion,i*6) if motion.size()==126 and not engine else Vector3.ZERO)
	_refresh()
func _vec(data:PackedFloat32Array,o:int)->Vector3:
	return Vector3(data[o],data[o+2],-data[o+1])
func _rotation(frames: PackedFloat32Array) -> Quaternion:
	var rotation := Quaternion(frames[3], frames[4], frames[5], frames[6])
	return rotation.normalized()
func _hurt(r:int,d:float,source:int=-1,depth:int=0)->void:
	# Source excludes the immediate reverse link. Bound recursion defensively.
	if depth>25 or d<=0.1:return
	sums[r]+=d;peaks[r]=maxf(peaks[r],sums[r])
	for link in table["bones"][r]["links"]:
		var n:int=int(link[0]);var amount:float=d*float(link[1])
		if n!=source and amount>0.1:_hurt(n,amount,r,depth+1)
func _level(r:int)->int:
	if native_levels.size()==50:return int(native_levels[r])
	var levels:Array=table["bones"][r]["injury"]
	for i in range(5,-1,-1):
		var threshold:float=float(levels[i][1])
		if threshold>0.0 and peaks[r]>threshold:return i
	return -1
func _graph(name:String,value:float)->float:
	if not table.has("graphs"):return 0.0
	var g:Array=table["graphs"][name];var xs:Array=g[0];var ys:Array=g[1]
	if value<float(xs[0]):return float(ys[0])
	if value>=float(xs[7]):return float(ys[7])
	for i in range(1,8):
		if value<float(xs[i]):
			var w:float=float(xs[i])-float(xs[i-1])
			return float(ys[i]) if w<=0.0 else lerpf(float(ys[i-1]),float(ys[i]),(value-float(xs[i-1]))/w)
	return float(ys[0])
func score()->int:
	var points:=int(_graph("speed",speed))+int(_graph("drop",top-low))+int(_graph("air",air))+int(_graph("tumble",rad_to_deg(turn)))+int(_graph("flips",(rad_to_deg(flip)+90.0)/360.0))+int(_graph("spins",(rad_to_deg(spin)+90.0)/360.0))
	if table.has("bones"):
		for r in range(25):
			var l:=_level(r)
			if l>=0:points+=int(table["bones"][r]["injury"][l][0])
	return points
func finish()->void:
	if actor>=0 and done<0.0:
		done=age;best=maxi(best,score());_refresh()
func sample(dt:float,wiping:bool)->void:
	if actor<0:return
	if not host.agents.has(actor):clear();return
	if dt<=0.0:return
	age+=dt;xray_time=maxf(0.0,xray_time-dt)
	for part in hit_flash.keys():
		hit_flash[part]=float(hit_flash[part])-dt
		if hit_flash[part]<=0.0:hit_flash.erase(part);highlight_level.erase(part)
	last_damage=0.0
	if done>=0.0:
		if age>done+HOLD:clear()
		else:_refresh()
		return
	var f:PackedFloat32Array=host.runtime.part_frames(actor)
	var motion:PackedFloat32Array=host.runtime.part_motion(actor)
	if f.size()!=147 or (not engine and motion.size()!=126):return
	var center:Vector3=host.runtime.center(actor);top=maxf(top,center.y);low=minf(low,center.y)
	var rot:=_rotation(f);var w:=Vector3.ZERO
	if engine:
		var delta_q:Quaternion=(rot*prev_rot.inverse()).normalized()
		if delta_q.w<0.0:delta_q=Quaternion(-delta_q.x,-delta_q.y,-delta_q.z,-delta_q.w)
		if absf(delta_q.w)<0.999999:w=delta_q.get_axis()*delta_q.get_angle()/dt
	else:w=Vector3(motion[3],motion[4],motion[5])
	prev_rot=rot;turn+=(absf(w.x)+absf(w.y)+absf(w.z))*dt;flip+=Vector2(w.x,w.y).length()*dt;spin+=absf(w.z)*dt
	var now_pos:Array[Vector3]=[];var now_vel:Array[Vector3]=[];var hits:=PackedFloat32Array();hits.resize(21)
	var minimum:=Vector3.INF;var slow:=true
	var world:World3D=host.get_world_3d();var rig:Array=host.agents[actor]["rig"]
	for i in range(21):
		var p:=_vec(f,i*7);var v:=_vec(motion,i*6) if not engine else ((p-prev_pos[i])/dt if prev_pos.size()==21 else Vector3.ZERO)
		now_pos.append(p);now_vel.append(v)
		if p.y<minimum.y:minimum=p
		if v.length()>=0.3:slow=false
		if prev_pos.size()!=21 or prev_vel.size()!=21:continue
		var dv:=v-prev_vel[i]+Vector3.UP*9.81*dt;var hit:=dv.length()
		if p.distance_to(prev_pos[i])>1.0 or hit<HIT:continue
		var contact:bool=host.runtime.contact(actor,i) if not engine else false
		if not contact and p.y>=0.35:
			var ray:=PhysicsRayQueryParameters3D.create(p,p-dv.normalized()*0.35)
			contact=not world.direct_space_state.intersect_ray(ray).is_empty()
		if p.y<0.35 or contact:
			hits[i]=hit;impact_energy+=float(rig[i]["mass"])*hit*hit
	prev_pos=now_pos;prev_vel=now_vel
	var ground:Dictionary=world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(minimum+Vector3.UP*0.1,minimum-Vector3.UP*3.0))
	if ground.is_empty() or minimum.y-Vector3(ground["position"]).y>0.15:air+=dt
	if table.has("bones"):
		var before:=PackedInt32Array()
		for r in range(25):before.append(_level(r))
		if use_native:
			var out:PackedFloat32Array=host.runtime.hom_step(actor,hits,DAMAGE)
			if out.size()==50:native_levels=out
			else:use_native=false
		if not use_native:
			for r in range(25):
				if r in [14,18,23,24]:continue
				var d:float=hits[PARTS[r]]*DAMAGE
				if d>0.1:_hurt(r,d)
			for r in range(25):sums[r]*=0.8
		for r in range(25):
			var l:=_level(r)
			if l>=2 and (not shown or l>before[r]):shown=true;xray_time=XRAY
			if l>before[r] and l>=2:
				flash_part(PARTS[r],l);last_damage+=float(l-before[r])*1.5
			if l>=4 and before[r]<4:broken[PARTS[r]]=true;xray_time=maxf(xray_time,XRAY)
			if l>=2 and hits[PARTS[r]]>=HIT:flash_part(PARTS[r],l)
	still=still+dt if slow else 0.0
	if not continuous and (still>1.0 or age>MAX_AGE or (engine and not wiping)):finish()
	_refresh()
func xray(id:int)->bool:
	return enabled and xray_enabled and actor==id and xray_time>0.0
func layout(_visible:bool)->void:
	# RetailHUD alone draws Hall of Meat. Scoring and X-ray remain independent.
	pass
func _refresh()->void:
	pass

func flash_part(part:int,level:int)->void:
	hit_flash[part]=HIGHLIGHT_SECONDS
	highlight_level[part]=maxi(level,int(highlight_level.get(part,-1)))
func visual_level(id:int,part:int)->int:
	if actor!=id or not hit_flash.has(part):return -1
	return int(highlight_level.get(part,-1))
func visual_alpha(id:int,part:int)->float:
	if actor!=id:return 0.0
	return clampf(float(hit_flash.get(part,0.0))/HIGHLIGHT_FADE,0.0,1.0)
func part_level(id:int,part:int)->int:
	if actor!=id or not table.has("bones") or peaks.size()!=25:return -1
	var level:int=-1
	for r in range(25):
		if PARTS[r]==part:level=maxi(level,_level(r))
	return level

func refresh_motion(dt:float)->void:
	# Kinematic offboard animation is not an impact. Reset only the motion baseline.
	if actor<0 or not host.agents.has(actor):return
	xray_time=maxf(0.0,xray_time-dt)
	for part in hit_flash.keys():
		hit_flash[part]=float(hit_flash[part])-dt
		if hit_flash[part]<=0.0:hit_flash.erase(part);highlight_level.erase(part)
	var f:PackedFloat32Array=host.runtime.part_frames(actor)
	var m:PackedFloat32Array=host.runtime.part_motion(actor)
	prev_pos.clear();prev_vel.clear()
	if f.size()!=147 or m.size()!=126:return
	prev_rot=_rotation(f)
	for i in range(21):prev_pos.append(_vec(f,i*7));prev_vel.append(_vec(m,i*6))
	# Decay accumulated native injury energy during animation; peaks stay intact.
	if use_native:
		var zero:=PackedFloat32Array();zero.resize(21)
		var out:PackedFloat32Array=host.runtime.hom_step(actor,zero,DAMAGE)
		if out.size()==50:native_levels=out
	else:
		for i in range(sums.size()):sums[i]*=0.8
