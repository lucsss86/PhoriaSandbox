extends "res://scripts/studio.gd"
# Native physics only. Moving props use the existing moving-map obstacle bridge.
var output:String
var record_frames:=false
var case_only:=""
var flip_spin:=7.0
var flip_height:=5.0
var failures:=0
var moving:RigidBody3D
var move_previous:=Vector3.ZERO
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("showcase")
func clean()->void:
	_set_session(0);_set_stage("Empty");frontend_active=false;sandbox.ai_enabled=false;running=false
	if is_instance_valid(frontend):frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	_clear_props();dock_visible=false;ui_hidden=true;_update_layout()
	fred_skin.set_enabled(true);auto_recovery=false;auto_hazard=true;hazard_brace=true;extra_flags|=128;infinite_health=false;blood_enabled=false;voxel_enabled=false
	floating_aim=false;tool="Camera";moving=null
func wp(id:int,k:int)->Vector3:
	return sandbox.brain._p(runtime.part_frames(id),k)
func camera_at(at:Vector3,dist:float,angle:float)->void:
	follow=false;target=at;distance=dist;yaw=angle;pitch=.13;_update_camera()
func make_prop(kind:String,p:Vector3)->void:
	_spawn_prop(kind,p-Vector3.UP*(0.42 if kind=="Heavy block" else .27));moving=props.back()
	moving.freeze=true;moving.freeze_mode=RigidBody3D.FREEZE_MODE_KINEMATIC;moving.global_position=p
	moving.set_meta("map_motion",{"mode":1});moving.set_meta("map_velocity",Vector3.ZERO);moving.set_meta("map_angular",Vector3.ZERO);move_previous=p
func move_prop(p:Vector3,dt:float)->void:
	moving.set_meta("map_velocity",(p-move_previous)/dt);moving.global_position=p;move_previous=p
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func capture(name:String,id:int,mode:int)->void:
	var folder:=output.path_join(name);if record_frames:DirAccess.make_dir_recursive_absolute(folder)
	var count:int=210 if mode==4 else (300 if mode==5 else (180 if mode==6 else 150))
	var start:Vector3=runtime.center(id);var initial:=start;var max_travel:=0.0;var body_contact:=0;var contact_near:=0;var min_up:=1.0;var max_drop:=0.0;var hand_contact:=0;var landed:=-1;var rebalanced:=-1;var stable:=0;var rotation_sum:=0.0;var last_angle:=0.0;var high:=start.y;var hp:float=float(agents[id].health);var shot_ok:=false;var first:=Vector3.ZERO;var flip_air:=false
	for i in range(count):
		if i==24:
			initial=runtime.center(id);first=wp(id,10);last_angle=atan2((wp(id,12)-wp(id,0)).z,(wp(id,12)-wp(id,0)).y)
			if mode==0 or mode==1 or mode==3:
				runtime.impulse(id,10,first,Vector3(43.0 if mode==0 else (160.0 if mode==1 else 55.0),0,0))
				if mode==3:runtime.message(id,"catchFall start=true")
			elif mode==2:make_prop("Heavy block",first+Vector3(0,-.20,-1.30))
			elif mode==4:
				runtime.message(id,"rollDownStairs start=true");runtime.impulse(id,10,first,Vector3(0,0,110))
			elif mode==5:
				make_prop("Ball",first+Vector3(0,0,-1.35))
			elif mode==6:
				# Launch impulse field; no pose reset or authored flight/landing.
				var com:Vector3=runtime.center(id);runtime.task(id,"relax")
				for k in range(21):
					var p:=wp(id,k);var m:float=float(agents[id].rig[k].mass)
					runtime.impulse(id,k,p,m*(Vector3(0,flip_height,0)+Vector3.RIGHT.cross(p-com)*flip_spin))
			elif mode==7:
				weapon_idx=sandbox._find_weapon("pistol");tool="Shoot";floating_aim=false
				var gun_at:Vector3=first+Vector3(1.9,.05,-.15);floating_weapon.set_model("pistol");floating_weapon.global_position=gun_at;floating_weapon.look_at(first,Vector3.UP);floating_weapon.show()
				var muzzle:Vector3=floating_weapon.muzzle();var direction:Vector3=(first-muzzle).normalized()
				var pick:PackedFloat32Array=runtime.ray_pick(id,muzzle,first+direction*.8)
				_pick_pointer(muzzle,direction);sandbox.weapon_fx.flash(-1,muzzle,direction,"pistol");shot_ok=weapon_idx>=0 and pick.size()==4 and float(agents[id].health)<hp
		if i>=24 and mode==2 and is_instance_valid(moving):
			var p:=first+Vector3(0,-.2,-1.3+minf((i-24)/30.0,2.4)*1.35);move_prop(p,1.0/30.0)
		if i>=24 and mode==5 and is_instance_valid(moving):
			var phase:float=(i-24)/30.0;var section:int=mini(int(phase/1.7),3);var local:float=fmod(phase,1.7)/1.7;var directions:Array[Vector3]=[Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]
			var d:Vector3=directions[section];var next:Vector3=directions[(section+1)%4]
			var radial:Vector3=d if local<.8 else d.slerp(next,(local-.8)/.2)
			var rad:float=lerpf(1.35,.46,sin(minf(local/.8,1.0)*PI)) if local<.8 else 1.35
			var chest:=wp(id,10);var desired:Vector3=chest+radial*maxf(.46,rad)+Vector3.UP*.05;move_prop(move_previous.move_toward(desired,.040),1.0/30.0)
		for j in range(2):await get_tree().physics_frame
		var pos:Vector3=runtime.center(id);var up:Vector3=(wp(id,12)-wp(id,0)).normalized();var feet:bool=runtime.contact(id,3) or runtime.contact(id,6)
		if i>=24:
			max_travel=maxf(max_travel,pos.distance_to(initial));min_up=minf(min_up,up.y);max_drop=maxf(max_drop,initial.y-pos.y);high=maxf(high,pos.y)
			for k in [0,7,8,9,10,11,12,14,15,16,18,19,20]:
				if runtime.contact(id,k):
					body_contact+=1
					if k in [16,20]:hand_contact+=1
					if is_instance_valid(moving) and wp(id,k).distance_to(moving.global_position)<1.1:contact_near+=1
			if mode==6:
				var angle:=atan2(up.z,up.y);rotation_sum+=wrapf(angle-last_angle,-PI,PI);last_angle=angle
				if not feet:flip_air=true
				if flip_air and feet and up.y>.65 and landed<0:landed=i
				if landed>=0 and runtime.is_balancing(id) and not runtime.is_fallen(id) and up.y>.72:
					if rebalanced<0:rebalanced=i
					stable+=1
		if mode==4:camera_at(pos+Vector3.UP*.25,5.4,1.05)
		elif mode==6:camera_at(Vector3(pos.x,1.7,pos.z),5.7,1.1)
		elif mode in [1,2,3,5]:camera_at(pos.lerp(initial,.30)+Vector3.UP*.18,5.1,.90)
		if mode==7 and i>=24:floating_weapon.show()
		if record_frames:
			await RenderingServer.frame_post_draw
			var im:Image=render_view.get_texture().get_image();im.resize(640,360,Image.INTERPOLATE_LANCZOS);im.save_png(folder.path_join("%04d.png"%i))
		if i%30==0:print("TRACE ",name," ",i," pos=",pos," up=",up.y," feet=",feet," balance=",runtime.is_balancing(id)," fallen=",runtime.is_fallen(id)," rot=",rotation_sum)
	print("RESULT ",name," frames=",count," travel=",max_travel," body_contact=",body_contact," near=",contact_near," hands=",hand_contact," min_up=",min_up," drop=",max_drop," rise=",high-initial.y," rotation=",rotation_sum," land=",landed," balance=",rebalanced," stable=",stable," shot=",shot_ok," hp=",agents[id].health)
	if mode==2 or mode==5:check(contact_near>0 and max_travel>.15,name+" object contact and displacement")
	elif mode==7:check(shot_ok,"pistol weapon ray and damage")
	elif mode==4:check(max_drop>8.0 and body_contact>0,"stairs descent/contact")
	elif mode==6:check(absf(rotation_sum)>5.5 and landed>=0 and rebalanced>=0 and rebalanced-landed<=2 and stable>15,"full flip and prompt landing recovery")
	elif mode==3:check(hand_contact>0 and max_travel>.2,"catch fall hand contact")
	else:check(max_travel>.12,name+" push displacement")
func showcase()->void:
	output=OS.get_environment("DELIRIUM_SHOWCASE_OUT");if output.is_empty():output="/tmp/sdk-showcase"
	record_frames=OS.get_environment("SHOWCASE_RECORD")=="1";case_only=OS.get_environment("SHOWCASE_CASE")
	if OS.has_environment("FLIP_SPIN"):flip_spin=float(OS.get_environment("FLIP_SPIN"))
	if OS.has_environment("FLIP_HEIGHT"):flip_height=float(OS.get_environment("FLIP_HEIGHT"))
	var names:Array[String]=["balance","heavy-push","object-brace","catch-fall","stair-roll","floating-ball","flip-landing","pistol"]
	for mode in range(names.size()):
		if not case_only.is_empty() and names[mode]!=case_only:continue
		clean();var spawn_at:=Vector3.ZERO
		if mode==4:
			var mat:=_material(Color(.73,.75,.79));var steps:=48;var riser:=.21;var tread:=.23
			for j in range(steps):
				var h:float=(steps-j)*riser;_box_static(Vector3(0,h*.5,j*tread),Vector3(12,h,tread),mat,true)
			_box_static(Vector3(0,steps*riser*.5,-.75),Vector3(12,steps*riser,1.2),mat,true);_sync_static_mesh();spawn_at=Vector3(0,steps*riser,-.31)
		var id:int=sandbox.spawn("Homer",spawn_at);selected=id
		if not agents[id].get("fred_skin",false) or runtime.core_version()!=903:push_error("Fred skin or native core not loaded");get_tree().quit(2);return
		camera_at(spawn_at+Vector3.UP*.85,4.8,1.1);running=true
		await capture(names[mode],id,mode)
	print("SUITE failures=",failures);get_tree().quit(0 if failures==0 else 1)
