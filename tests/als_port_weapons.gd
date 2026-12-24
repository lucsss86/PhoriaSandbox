extends "res://scripts/studio.gd"
const Grip=preload("res://scripts/floating_weapon.gd")
var ticks:=0
var hero:=-1
var failures:=0
var samples:=0
var support_max:=0.0
var aim_max:=0.0
var selected_case:=-1
var cases:Array[Dictionary]=[]
var source_names:Dictionary={}
func check(ok:bool,label:String)->void:
	if not ok:failures+=1;printerr("ALS_WEAPON_FAIL ",label)
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");running=false
	if is_instance_valid(frontend):frontend.root.hide()
	_set_session(5);sandbox.ai_enabled=false;auto_recovery=false;hero=sandbox.hero
	for name in ["pistol","ak47","shotgun","physgun"]:
		for fp in [false,true]:
			for crouch in [false,true]:cases.append({"name":name,"fp":fp,"crouch":crouch,"two_hands":true})
	cases.append({"name":"pistol","fp":false,"crouch":false,"two_hands":false})
	yaw=0.0;pitch=0.0;running=true
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if hero<0:return
	ticks+=1
	var ci:int=(ticks-30)/35
	if ticks<30:return
	if ci>=cases.size():
		check(samples>150,"enough source samples")
		check(support_max<0.045,"two hand support error "+str(support_max))
		check(aim_max<0.02,"muzzle parallax error "+str(aim_max))
		check(source_names.has(str(ALSCharacter.Overlay.RIFLE)) and source_names.has(str(ALSCharacter.Overlay.PISTOL_TWO_HANDED)) and source_names.has(str(ALSCharacter.Overlay.PISTOL_ONE_HANDED)),"source overlay variants")
		print("ALS_PORT_WEAPON_RESULT ",JSON.stringify({"failures":failures,"cases":cases.size(),"samples":samples,"support_max_m":support_max,"muzzle_max_radians":aim_max,"overlays":source_names.keys()}))
		get_tree().quit(1 if failures else 0);return
	var c:Dictionary=cases[ci]
	if ci!=selected_case:
		selected_case=ci
		if c.name=="physgun":_select_wheel_weapon("Physgun")
		else:
			var index:int=sandbox._find_weapon(c.name)
			check(index>=0,"available gun "+c.name)
			_select_wheel_weapon("Gun:"+str(index))
		sandbox.player_tools.first_person=c.fp;sandbox.player_tools.crouched=c.crouch;gun_two_hands=c.two_hands
		stick=Vector2(.3,.65);pitch=-.25 if ci%2==0 else .2
	if (ticks-30)%35<12:return
	var off=offboard_sandbox
	check(off.player_port.active,"supplied ALS weapon pose")
	if not off.player_port.active:return
	source_names[str(off.player_port.driver.current_overlay())]=true
	var f:PackedFloat32Array=off.previous_pose
	var hand:Vector3=off.world(recovery._p(f,20))
	var held:Transform3D=Grip.grip_transform(c.name,hand,off.aim_direction)
	var muzzle:Vector3=held*Vector3(0,0,-Grip.model_muzzle_distance(c.name))
	var target:Vector3=sandbox.brain._camera_target(Vector2.INF)
	aim_max=maxf(aim_max,off.aim_direction.angle_to((target-muzzle).normalized()))
	if c.two_hands:
		var support:Vector3=held*Vector3(Grip.grip_points(c.name)[1])
		support_max=maxf(support_max,off.world(recovery._p(f,16)).distance_to(support))
	samples+=1
