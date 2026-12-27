extends "res://scripts/studio.gd"
const Fighters=preload("res://scripts/team_fighters.gd")
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();call_deferred("verify")
func verify()->void:
	frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	_set_stage("Empty");_set_session(0);running=false;sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	# Crash a real vehicle into a static wall; don't call the damage function.
	_spawn_prop("Civic sedan",Vector3(6,0,0))
	var car=props.back()
	var wall:=StaticBody3D.new();add_child(wall);wall.position=Vector3(6,1,6)
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(5,3,.45);shape.shape=box;wall.add_child(shape)
	var meshes:Array=car.body_model.find_children("*","MeshInstance3D",true,false)
	var old_meshes:Array=[]
	for m in meshes:old_meshes.append(m.mesh)
	for i in range(25):await get_tree().physics_frame
	check(car.total_damage==0.0,"ordinary resting car does not crumple")
	car.brake=0.0;car.linear_velocity=Vector3(0,0,18.0)
	for i in range(65):await get_tree().physics_frame
	var changed:=0
	for i in range(meshes.size()):
		if meshes[i].mesh!=old_meshes[i]:changed+=1
	print("CRASH damage=",car.total_damage," changed_meshes=",changed," at=",car.global_position)
	check(car.total_damage>.08 and changed>0,"real wall collision changes the car mesh")
	car.queue_free();props.erase(car);wall.queue_free()
	await get_tree().physics_frame
	# Spawn the same catalog AI/team dummy path used by normal gameplay.
	selected_model="Fred"
	catalog._spawn_item({"kind":"actor","role":"Fighter","body":"Average","team":1,"custom":PackedFloat32Array(),"revamp_dummy":true},Vector3.ZERO)
	var actor:=selected
	catalog._spawn_item({"kind":"actor","role":"Fighter","body":"Average","team":2,"custom":PackedFloat32Array(),"revamp_dummy":true},Vector3(0,0,-.74))
	var enemy:=selected
	for i in range(100):runtime.step()
	var before:PackedFloat32Array=runtime.part_frames(actor)
	var b:Dictionary=sandbox.brains[actor];var brain=sandbox.brain
	b["next_special"]=0.0
	print("FIGHTER state gap=",runtime.center(actor).distance_to(runtime.center(enemy))," balance=",runtime.is_balancing(actor)," feet=",recovery.feet_supported(actor)," blocked=",brain.blocked(actor)," stance3=",recovery._supported_part(actor,before,3)," stance6=",recovery._supported_part(actor,before,6)," enemy=",Fighters.enemies(self,actor,enemy)," ai=",sandbox.ai_enabled)
	Fighters.decide(brain,actor,b,runtime.center(actor),"Fighter")
	check(brain.actions.has(actor) and brain.actions[actor].move=="kick","team dummy AI selects authored kick")
	if brain.actions.has(actor):
		var foot:int=brain.actions[actor].hand
		var y0:float=brain._p(before,foot).y
		var enemy_health:float=agents[enemy].health
		var max_height:float=y0
		var weights_max:=0.0
		for i in range(100):
			if brain.actions.has(actor):Fighters.swing(brain,actor,1.0/60)
			runtime.step()
			var frame:PackedFloat32Array=runtime.part_frames(actor)
			max_height=maxf(max_height,brain._p(frame,foot).y)
			var weights:PackedFloat32Array=runtime.stable_weights(actor)
			if weights.size()==21:weights_max=maxf(weights_max,weights[foot])
		print("KICK lift=",max_height-y0," weight=",weights_max," target damage=",enemy_health-float(agents[enemy].health)," fighter balanced=",runtime.is_balancing(actor))
		check(max_height-y0>.08,"kick foot lifts using native physics")
		check(float(agents[enemy].health)<enemy_health,"actual foot contact reduces enemy health")
	brain.finish(actor)
	for action in [["jab",16,"Lead Jab"],["hook",16,"Hook (1)"],["cross",20,"Jab Cross"],["hook",20,"Hook"]]:
		for old_id in agents.keys():selected=old_id;_remove_homer()
		actor=sandbox.spawn("Fighter",Vector3.ZERO,"Average",1)
		enemy=sandbox.spawn("Fighter",Vector3(0,0,-.74),"Average",2)
		for i in range(90):runtime.step()
		var began:bool=Fighters.start_attack(brain,actor,enemy,"Fighter",action[1],action[0])
		check(began and brain.actions[actor].source_clip==action[2],"authored "+str(action[2])+" selected")
		if began:
			var peak:=0.0
			for i in range(ceili(float(brain.actions[actor].duration)*60.0)):
				if not brain.actions.has(actor):break
				Fighters.swing(brain,actor,1.0/60.0);runtime.step()
				var weights:PackedFloat32Array=runtime.stable_weights(actor)
				if weights.size()==21:peak=maxf(peak,maxf(weights[16],weights[20]))
			check(peak>.05,"physical motor weights "+str(action[2]))
			check(float(agents[enemy].health)<200.0,"actual physical contact "+str(action[2]))
			print("CLIP ",action[2]," target damage=",200.0-float(agents[enemy].health)," peak weight=",peak)
		brain.finish(actor)
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer");var id:=selected
	_set_session(3);var a=animator;var k:String=a.target_key
	for candidate in a.bindings:
		if a.bindings[candidate].type=="actor":k=candidate;break
	var packet:PackedFloat32Array=runtime.part_frames(id)
	a.initial[k]=packet;a.target_key=k
	a.tracks[k].keys=[{"kind":"joint_mode","t":0.0,"part":14,"physical":true,"value":packet},{"kind":"joint_mode","t":0.0,"part":15,"physical":true,"value":packet}]
	a.length=1.0;a.timeline.max_value=1.0;a.cache.clear();a.toggle_play()
	var gap:=0.0
	for i in range(45):
		a.tick(1.0/60)
		var f:PackedFloat32Array=runtime.part_frames(id)
		for j in range(1,21):
			var r:Dictionary=agents[id].rig[j];var parent:int=r.parent
			var pa:Array=r.anchor_parent;var ca:Array=r.anchor
			var x:Vector3=recovery._p(f,parent)+recovery._q(f,parent)*Vector3(pa[0],pa[1],pa[2])
			var y:Vector3=recovery._p(f,j)+recovery._q(f,j)*Vector3(ca[0],ca[1],ca[2])
			gap=maxf(gap,x.distance_to(y))
	print("MIXED JOINT MAX GAP ",gap)
	check(gap<.025,"mixed physical and posed joints stay connected")
	print("RESULT ",failures," failures")
	get_tree().quit(1 if failures else 0)
