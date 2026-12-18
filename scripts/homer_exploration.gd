extends RefCounted
## Bounded, actor-local navigation and curiosity. No scene-wide baked navmesh.
const CELL:float=0.75
const MAX_EXPANSIONS:int=64
const OFFSETS=[Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(-1,-1)]
var brain
var host
var routes:Dictionary={}
var gaze:Dictionary={}
var interests:Dictionary={}
var visited:Dictionary={}
var city_grid:AStarGrid2D
var city_key:int=-1
var city_routes:Dictionary={}
func _init(owner)->void:
	brain=owner;host=owner.host
func clear()->void:
	routes.clear();gaze.clear();interests.clear();visited.clear();city_routes.clear();city_grid=null;city_key=-1
func remove(id:int)->void:
	routes.erase(id);gaze.erase(id);interests.erase(id);visited.erase(id);city_routes.erase(id)
func _flat(v:Vector3)->Vector3:return Vector3(v.x,0,v.z)
func _ray(a:Vector3,b:Vector3)->Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(a,b)
	var excluded:Array[RID]=[]
	for i in 8:
		query.exclude=excluded
		var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or not hit["collider"].has_meta("weapon_index"):return hit
		excluded.append(hit["rid"])
	return {}
func _floor(p:Vector3)->Dictionary:
	var hit:Dictionary=_ray(p+Vector3.UP*0.35,p-Vector3.UP*1.65)
	if hit.is_empty() or Vector3(hit["normal"]).y<0.70:return {}
	# Do not plan a route along a moving rigid body.
	if hit["collider"] is RigidBody3D and not hit["collider"].freeze:return {}
	return hit
func _edge(a:Vector3,b:Vector3)->bool:
	var d:Vector3=_flat(b-a);var side:Vector3=d.normalized().cross(Vector3.UP)*0.25
	if d.length()<0.05:return true
	for height in [0.25,0.95,1.40]:
		for offset in [-side,side]:
			if not _ray(a+offset+Vector3.UP*height,b+offset+Vector3.UP*height).is_empty():return false
	var mid:Dictionary=_floor((a+b)*0.5+Vector3.UP*0.75)
	return not mid.is_empty() and absf(Vector3(mid["position"]).y-(a.y+b.y)*0.5)<0.37
func _plan(start:Vector3,goal:Vector3)->Array:
	var ground:Dictionary=_floor(start)
	if ground.is_empty():return []
	var origin:Vector3=ground["position"]
	var wanted:Vector3=_flat(goal-origin).limit_length(CELL*10.0)
	var end:=Vector2i(roundi(wanted.x/CELL),roundi(wanted.z/CELL))
	if end==Vector2i.ZERO:return []
	var open:Array[Vector2i]=[Vector2i.ZERO];var cost:Dictionary={Vector2i.ZERO:0.0};var parent:Dictionary={};var pos:Dictionary={Vector2i.ZERO:origin};var closed:Dictionary={};var best:=Vector2i.ZERO;var best_h:float=Vector2(end).length()
	for iteration in range(MAX_EXPANSIONS):
		if open.is_empty():break
		var current:Vector2i=open[0];var score:=INF
		for cell in open:
			var value:float=float(cost[cell])+Vector2(cell-end).length()*1.15
			if value<score:score=value;current=cell
		open.erase(current);closed[current]=true
		var h:float=Vector2(current-end).length()
		if h<best_h:best=current;best_h=h
		if current==end:break
		var a:Vector3=pos[current]
		for delta in OFFSETS:
			var next:Vector2i=current+delta
			if closed.has(next) or absi(next.x)>12 or absi(next.y)>12:continue
			var sample:Vector3=origin+Vector3(next.x*CELL,0,next.y*CELL);sample.y=a.y+0.82
			var hit:Dictionary=_floor(sample)
			if hit.is_empty():continue
			var b:Vector3=hit["position"]
			if absf(a.y-b.y)>0.35 or not _edge(a,b):continue
			var g:float=float(cost[current])+Vector2(delta).length()+absf(a.y-b.y)*2.0
			if g>=float(cost.get(next,INF)):continue
			cost[next]=g;parent[next]=current;pos[next]=b
			if not open.has(next):open.append(next)
	var result:Array=[]
	while best!=Vector2i.ZERO and parent.has(best):
		result.push_front(pos[best]);best=parent[best]
	return result
func _safe_step(p:Vector3,d:Vector3)->bool:
	if d.length_squared()<0.1:return false
	var a:Dictionary=_floor(p);var b:Dictionary=_floor(p+d*0.75)
	if a.is_empty() or b.is_empty():return false
	return absf(Vector3(a["position"]).y-Vector3(b["position"]).y)<0.35 and _edge(a["position"],b["position"])
func city_waypoint(id:int,p:Vector3,goal:Vector3)->Vector3:
	if host.city==null or _flat(goal-p).length()<6.0:return goal
	var key:int=host.city.get_instance_id()
	if city_grid==null or city_key!=key:
		city_key=key;city_routes.clear();city_grid=AStarGrid2D.new()
		city_grid.region=Rect2i(-98,-98,197,197);city_grid.cell_size=Vector2(2,2)
		city_grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		city_grid.update()
		for entry in host.static_boxes:
			var node=entry.node
			if not is_instance_valid(node):continue
			var at:Vector3=node.global_position;var half:Vector3=entry.half
			if at.y+half.y<0.34 or at.y-half.y>1.8:continue
			var lo:=Vector2i(ceili((at.x-half.x-.55)/2),ceili((at.z-half.z-.55)/2))
			var hi:=Vector2i(floori((at.x+half.x+.55)/2),floori((at.z+half.z+.55)/2))
			for x in range(lo.x,hi.x+1):
				for z in range(lo.y,hi.y+1):
					var cell:=Vector2i(x,z)
					if city_grid.is_in_boundsv(cell):city_grid.set_point_solid(cell)
		for zone in [Rect2i(33,-7,15,15),Rect2i(-6,-46,13,13),Rect2i(-5,35,11,11)]:city_grid.fill_solid_region(zone,true)
	var route:Dictionary=city_routes.get(id,{})
	if route.is_empty() or _flat(Vector3(route.goal)-goal).length()>3.0 or brain.time>=float(route.expires):
		var a:Vector2i=_open_cell(Vector2i(roundi(p.x/2),roundi(p.z/2)));var b:Vector2i=_open_cell(Vector2i(roundi(goal.x/2),roundi(goal.z/2)))
		var points:Array[Vector2i]=[]
		if city_grid.is_in_boundsv(a) and city_grid.is_in_boundsv(b):points=city_grid.get_id_path(a,b)
		route={"goal":goal,"points":points,"expires":brain.time+12.0+float(posmod(id,5))};city_routes[id]=route
	var path:Array=route.points
	while not path.is_empty():
		var c:Vector2i=path[0];var at:=Vector3(c.x*2,p.y,c.y*2)
		if _flat(at-p).length()>0.85:return at
		path.pop_front()
	return goal
func _open_cell(cell:Vector2i)->Vector2i:
	for radius in range(4):
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				var at:=cell+Vector2i(x,z)
				if city_grid.is_in_boundsv(at) and not city_grid.is_point_solid(at):return at
	return Vector2i(999,999)
func invalidate(id:int)->void:
	routes.erase(id);city_routes.erase(id)
func direction(id:int,p:Vector3,goal:Vector3)->Vector3:
	if brain.living.has(id):goal=city_waypoint(id,p,goal)
	var direct:Vector3=brain.sandbox._local_direction(id,goal)
	var toward:Vector3=_flat(goal-p).normalized()
	if toward.length_squared()<0.01:return Vector3.ZERO
	var r:Dictionary=routes.get(id,{})
	# Prefer a clear direct route. Keep a detour until it is exhausted or invalid.
	if not r.is_empty() and Vector3(r["goal"]).distance_to(goal)>1.4:routes.erase(id);r={}
	if r.is_empty() and direct.dot(toward)>0.88:
		if _safe_step(p,direct) and _safe_step(p+direct*0.55,direct):return direct
		direct=Vector3.ZERO
	if r.is_empty() or brain.time>=float(r.get("expires",0.0)):
		var path:Array=_plan(p,goal)
		r={"goal":goal,"path":path,"expires":brain.time+3.5+float(posmod(id,4))*0.17};routes[id]=r
	var points:Array=r["path"]
	while not points.is_empty() and _flat(Vector3(points[0])-p).length()<0.40:points.pop_front()
	if not points.is_empty():
		var waypoint:Vector3=points[0];var d:Vector3=brain.sandbox._local_direction(id,waypoint)
		if _safe_step(p,d):return d
		routes.erase(id)
	if _safe_step(p,direct):return direct
	for angle in [0.9,-0.9,1.55,-1.55,2.3,-2.3]:
		var detour:Vector3=toward.rotated(Vector3.UP,angle)
		if _safe_step(p,detour):return detour
	return direct if _safe_step(p,direct) else Vector3.ZERO
func look(id:int,at:Vector3)->void:
	if host.awareness_controller!=null and host.awareness_controller.owns_gaze(id):return
	var old:Vector3=gaze.get(id,at);var target:Vector3=old.lerp(at,0.52);gaze[id]=target
	brain._look(id,target)
func look_ahead(id:int,b:Dictionary,p:Vector3)->void:
	var d:Vector3=Vector3(-sin(float(b["heading"])),0,-cos(float(b["heading"])))
	var target:Vector3=p+d*2.0+Vector3.UP*0.35
	var r:Dictionary=routes.get(id,{})
	if not r.get("path",[]).is_empty():target=Vector3(r["path"][0])+Vector3.UP*1.05
	var interest:Dictionary=interests.get(id,{})
	var prop=interest.get("prop")
	if is_instance_valid(prop) and p.distance_to(prop.global_position)<2.0:target=prop.global_position
	look(id,target)
func orient(id:int,b:Dictionary,p:Vector3)->bool:
	if not b.has("orient_until"):
		b["orient_until"]=brain.time+brain.rng.randf_range(2.1,4.2) if brain.rng.randf()<0.86 else brain.time
		b["orient_heading"]=brain.rng.randf_range(-PI,PI);b["orient_started"]=brain.time
	if brain.time>=float(b["orient_until"]):return false
	b["state"]="Looking around";b["move"]=Vector2.ZERO;b["run"]=false
	var elapsed:float=brain.time-float(b["orient_started"])
	var angle:float=float(b["orient_heading"])+sin(elapsed*1.9)*1.25
	look(id,p+Vector3(sin(angle)*2.3,0.55+sin(elapsed*2.3)*0.28,cos(angle)*2.3))
	if elapsed>0.8 and not b.get("orient_gesture",false) and brain.rng.randf()<0.28:
		b["orient_gesture"]=true;brain.gesture(id,"Shrug")
	return true
func _eligible(prop)->bool:
	if not is_instance_valid(prop):return false
	if host.mechanisms!=null:
		for id in host.mechanisms.modules:
			var m:Dictionary=host.mechanisms.modules[id]
			if m.get("body")==prop or m.get("other")==prop:
				if absf(float(m.get("out",0.0)))>0.1 or str(m.get("kind","")) in ["Turret","Walking turret","Proximity trap","Ride seat","Exoskeleton"]:return false
	return is_instance_valid(prop) and prop is RigidBody3D and not prop.freeze and prop!=host.drag_prop and not str(prop.get_meta("kind","")) in ["Taxi","Weapon","Gun"] and not prop.has_meta("weapon_index") and prop.mass<=26.0 and prop.linear_velocity.length()<2.0
func decide(id:int,b:Dictionary,p:Vector3)->bool:
	var interest:Dictionary=interests.get(id,{})
	var prop=interest.get("prop")
	if not _eligible(prop) or brain.time>float(interest.get("until",0.0)):
		interests.erase(id)
		if brain.time<float(b.get("curiosity_after",0.0)):return false
		b["curiosity_after"]=brain.time+brain.rng.randf_range(2.5,5.5)
		if brain.rng.randf()>0.60:return false
		var seen:Dictionary=visited.get(id,{})
		var best:=5.5;prop=null
		for candidate in host.props:
			if not _eligible(candidate):continue
			var occupied:bool=false
			for other in brain.actions:
				if other!=id and brain.actions[other].get("prop")==candidate:occupied=true;break
			if occupied:continue
			if brain.time<float(seen.get(candidate.get_instance_id(),0.0)):continue
			var d:float=p.distance_to(candidate.global_position)
			if d<best:
				var sight:Dictionary=_ray(p+Vector3.UP*0.45,candidate.global_position)
				if sight.is_empty() or sight.get("collider")==candidate:best=d;prop=candidate
		if not is_instance_valid(prop):return false
		interest={"prop":prop,"until":brain.time+9.0};interests[id]=interest
	var center:Vector3=prop.global_position
	var away:Vector3=_flat(p-center).normalized()
	if away.length_squared()<0.1:away=Vector3.FORWARD
	var half:Vector3=prop.get_meta("half",Vector3.ONE*0.2)
	var reach:float=maxf(half.x,half.z)+0.47
	var target:Vector3=center+away*reach;target.y=p.y
	b["state"]="Inspect object";look(id,center)
	if _flat(target-p).length()>0.48:
		brain._go(id,b,p,target,false);return true
	b["move"]=Vector2.ZERO;b["run"]=false
	if not host.recovery.feet_supported(id):return true
	for other in brain.actions:
		if other!=id and brain.actions[other].get("prop")==prop:interests.erase(id);return false
	var seen:Dictionary=visited.get(id,{})
	seen[prop.get_instance_id()]=brain.time+22.0
	if seen.size()>64:seen.erase(seen.keys()[0])
	visited[id]=seen;interests.erase(id);b["curiosity_after"]=brain.time+brain.rng.randf_range(3.0,6.0)
	var kind:String="Push prop"
	if prop.mass<5.0 and maxf(half.x,half.z)<0.35:kind="Kick prop" if center.y<p.y-0.35 and brain.rng.randf()<0.45 else "Lift prop"
	elif prop.mass<=12.0 and half.length()<0.75 and brain.rng.randf()<0.50:kind="Lift prop"
	if brain.cortex.eligible(id):
		var choices:Array[String]=["Push prop"]
		if prop.mass<=12.0 and half.length()<0.75:choices.append("Lift prop")
		if prop.mass<5.0 and maxf(half.x,half.z)<0.35 and center.y<p.y-0.35:choices.append("Kick prop")
		var best:float=-INF
		for option in choices:
			var score:float=brain.cortex.skill(id,option)+brain.rng.randf_range(-0.16,0.16)
			if brain.living.has(id) and brain.living.learning:score=lerpf(score,brain.living.skill(id,option),.35)
			if score>best:best=score;kind=option
	var requested:String=str(b.get("cortex_prop_request",""))
	if requested=="Push prop" or (requested=="Lift prop" and prop.mass<=12.0 and half.length()<0.75) or (requested=="Kick prop" and prop.mass<5.0 and maxf(half.x,half.z)<0.35 and center.y<p.y-0.35):kind=requested
	brain._stop_learned(id);host.runtime.walk(id,0.0,0.0,float(b["heading"]))
	brain.actions[id]={"kind":kind,"target":-1,"prop":prop,"t":0.0,"duration":2.8 if kind=="Lift prop" else 1.35,"contact":false,"hand":20,"anchor":Vector3.ZERO,"lift_until":0.0,"start_position":center,"progress":0.0}
	b["state"]=kind
	return true
func act(id:int,a:Dictionary,f:PackedFloat32Array,dt:float)->void:
	var prop=a.get("prop")
	if not _eligible(prop) and not (is_instance_valid(prop) and bool(a["contact"]) and not prop.freeze and prop!=host.drag_prop):brain.finish(id);return
	if not host.recovery.feet_supported(id,f):brain.finish(id);return
	var center:Vector3=prop.global_position;var own:Vector3=brain._p(f,0)
	if a.has("start_position") and bool(a.get("contact",false)):
		var start:Vector3=a.start_position
		a.progress=maxf(float(a.get("progress",0)),maxf(0.0,center.y-start.y) if a.kind=="Lift prop" else _flat(center-start).length())
	if own.distance_to(center)>1.8:brain.finish(id);return
	brain._face_target(id,f,center);look(id,center)
	var dir:Vector3=_flat(center-own).normalized()
	if dir.length_squared()<0.1:return
	var kind:String=a["kind"];var t:float=a["t"]
	var half:Vector3=prop.get_meta("half",Vector3.ONE*0.2)
	if kind=="Kick prop":
		if host.runtime.is_severed(id,6) or not host.runtime.contact(id,3):brain.finish(id);return
		var foot:Vector3=brain._p(f,6);var point:Vector3=prop.to_global(Vector3(prop.to_local(foot)).clamp(-half,half));var gap:Vector3=point-foot
		if t<0.68 and not a["contact"]:
			# Move the physical foot toward the prop; the native balancer owns the stance leg.
			var target_pose:PackedFloat32Array=f.duplicate()
			brain.Fighters.leg_pose(brain,target_pose,f,6,point+Vector3.UP*.05)
			var weights:=PackedFloat32Array();weights.resize(21)
			for part in [4,5,6]:weights[part]=.7
			host.runtime.stable_combat(id,target_pose,weights,2,.65)
			var drive:Vector3=(gap*18.0+Vector3.UP*0.65).limit_length(8.0)*minf(dt*60.0,1.0)
			host.runtime.impulse(id,6,foot,drive)
			if gap.length()<0.17:
				var kick:Vector3=(dir+Vector3.UP*0.14)*minf(9.0,prop.mass*2.5);brain.cortex.perception.mark(prop,id,"kick");prop.apply_impulse(kick,point-center);host.runtime.impulse(id,6,foot,-kick);a["contact"]=true
		return
	var hand:int=int(a["hand"])
	if host.runtime.is_severed(id,hand):hand=16 if hand==20 else 20;a["hand"]=hand
	if host.runtime.is_severed(id,hand):brain.finish(id);return
	var at:Vector3=brain._p(f,hand)
	var local:Vector3=prop.to_local(at).clamp(-half,half)
	var point:Vector3=prop.to_global(Vector3(a["anchor"])) if a["contact"] and kind=="Lift prop" else prop.to_global(local)
	var goal:Vector3=point
	if kind=="Lift prop" and a["contact"]:goal=brain._p(f,10)+dir*0.38-Vector3.UP*0.20
	var out:PackedFloat32Array=f.duplicate()
	brain._arm_pose(out,f,hand-2,goal,Vector3.DOWN+dir.cross(Vector3.UP)*(1.0 if hand==20 else -1.0))
	var low:float=clampf((brain._p(f,hand-2).y-point.y-0.42)/0.65,0.0,0.85)
	if kind=="Lift prop" and a["contact"]:low*=1.0-smoothstep(0.0,0.65,brain.time-(float(a["lift_until"])-1.35))
	if low>0.06:brain.sandbox.player_tools.crouch_pose(id,out,f,low,dt)
	brain.gesture_drive(id,out,0.90,low*0.68,0.0,hand==16,hand==20)
	if kind=="Push prop":
		if at.distance_to(point)<0.16 and not a["contact"]:
			var push:Vector3=dir*minf(prop.mass*0.9,14.0);brain.cortex.perception.mark(prop,id,"push");prop.apply_impulse(push,point-center);host.runtime.impulse(id,hand,at,-push);a["contact"]=true
	elif not a["contact"]:
		if at.distance_to(point)<0.14:a["contact"]=true;a["anchor"]=local;a["lift_until"]=brain.time+1.35
	else:
		if brain.time>float(a["lift_until"]) or point.distance_to(at)>0.48:brain.finish(id);return
		var spring:Vector3=((at-point)*260.0+(goal-point)*80.0-prop.linear_velocity*22.0+Vector3.UP*prop.mass*9.8).limit_length(220.0)*dt
		brain.cortex.perception.mark(prop,id,"lift");prop.apply_impulse(spring,point-center);host.runtime.impulse(id,hand,at,-spring)
