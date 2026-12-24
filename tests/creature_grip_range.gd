extends "res://scripts/studio.gd"
var ticks:=0
var failures:=0
var spider:=-1
var sheriff:=-1
var enemy:=-1
var initial:=Vector3.ZERO
var corpse:Node3D
var peak:=0.0
var shots:=0
var min_angle:=180.0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	spider=monsters.spawn_spider(Vector3(10,0,0))
	monsters.damage(spider,1000.0,Vector3.UP*20.0)
	var s:Dictionary=monsters.spiders[spider];corpse=s.corpse;initial=s.body.global_position
	check(s.parts.size()==17 and s.joints.size()==16,"spider articulated corpse 17 bodies 16 joints")
	check(s.body is RigidBody3D and not s.body.freeze and s.body.collision_layer==1,"corpse dynamic and collidable")
	for p in s.parts:
		if not p.has_meta("monster_spider"):failures+=1
	sheriff=sandbox.spawn("Sheriff",Vector3(0,0,0),"Average",1)
	enemy=sandbox.spawn("Homer",Vector3(0,0,-7),"Average",2)
	sandbox.role_weapon[sheriff]=sandbox._find_weapon("pistol")
	running=true;single_step=false
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if sheriff<0:return
	ticks+=1
	if ticks==90:
		var s:Dictionary=monsters.spiders[spider]
		check(s.body.global_position.distance_to(initial)>.05,"corpse responds to gravity and momentum")
		# Remove via ray hit on the corpse rather than calling remove directly.
		var at:Vector3=s.body.global_position;tool="Remove";_pick_pointer(at+Vector3.UP*3.0,Vector3.DOWN)
		check(not monsters.spiders.has(spider),"ray remove deletes entire spider")
		var body:RigidBody3D=agents[sheriff].get("held_weapon_visual")
		check(is_instance_valid(body) and not body.freeze and body.has_meta("palm_joint"),"Sheriff gun is dynamic with joint")
		sandbox.ai_enabled=true
	if ticks>90 and ticks<580:
		var action:Dictionary=sandbox.brain.actions.get(sheriff,{})
		shots=maxi(shots,int(action.get("shots",0)))
		var body:RigidBody3D=agents[sheriff].get("held_weapon_visual")
		if is_instance_valid(body):
			var p:Vector3=sandbox.brain._p(runtime.part_frames(sheriff),20)
			var local:Vector3=preload("res://scripts/floating_weapon.gd").grip_points("pistol")[0]
			peak=maxf(peak,p.distance_to(body.to_global(local)))
			var tf:PackedFloat32Array=runtime.part_frames(enemy)
			if tf.size()==147:
				var target:Vector3=sandbox.brain._p(tf,10)
				min_angle=minf(min_angle,rad_to_deg((-body.global_basis.z).angle_to((target-body.global_position).normalized())))
	if ticks==580:
		print("RANGE shots ",shots," health ",agents[enemy].health," min angle ",min_angle," grip peak ",peak," range ",runtime.center(sheriff).distance_to(runtime.center(enemy)))
		check(float(agents[enemy].health)<200.0,"actual AI gunfire damages enemy from 7m start")
		check(shots>0 or agents[enemy].health<200.0,"AI fires")
		var body:RigidBody3D=agents[sheriff].get("held_weapon_visual")
		if is_instance_valid(body):
			var j:Variant=body.get_meta("palm_joint")
			sandbox.drop_held_weapons(sheriff)
			check(not body.has_meta("palm_joint") and not body.freeze and props.has(body),"gun drop detaches pin and remains rigid")
		print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
