extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");frontend_active=false;running=false
	if is_instance_valid(frontend):frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	_clear_props();_set_session(5);running=false;free_move=false;follow=false;sandbox.ai_enabled=false
	var id:int=sandbox.hero
	if id<0 or not agents.has(id):print("NO HERO");get_tree().quit(2);return
	var r:Array=agents[id].rig;var bank=offboard_sandbox.authored
	assert(bank.ready())
	for name in bank.meta.clips:
		for phase in [0.0,0.25,0.5,0.75,1.0]:
			var f:PackedFloat32Array=bank.pose(r,name,phase,Vector3.ZERO,0.0,false)
			assert(f.size()==147,name)
			for k in range(21):
				assert(recovery._p(f,k).is_finite() and recovery._q(f,k).is_finite(),name)
				if k==0:continue
				var par:int=r[k].parent;var a:Array=r[k].anchor;var b:Array=r[k].anchor_parent
				var x:Vector3=recovery._p(f,k)+recovery._q(f,k)*Vector3(a[0],a[1],a[2]);var y:Vector3=recovery._p(f,par)+recovery._q(f,par)*Vector3(b[0],b[1],b[2]);assert(x.distance_to(y)<0.0001,name)
	print("AUTHORED_CLIPS_PASS ",bank.meta.clips.size())
	var w:int=sandbox._find_weapon("pistol");assert(w>=0);_select_wheel_weapon("Gun:"+str(w));assert(sandbox.equipped=="Gun")
	sandbox._tick_reload(0.0);var a:Dictionary=sandbox.ammo(w);var original:int=a.mag;var reserve:int=a.reserve
	assert(sandbox.consume_round(w));assert(a.mag==original-1);sandbox.reload_weapon();assert(not sandbox.reload_state.is_empty());assert(not sandbox.consume_round(w));sandbox._tick_reload(4.0);assert(a.mag==original and a.reserve==reserve-1)
	print("AMMO_RELOAD_PASS ",a)
	mobile_hud.freecam_mode=false;mobile_hud.taxi_mode=false;mobile_hud.configure(false);assert(mobile_hud.actions.is_empty())
	mobile_hud.freecam_mode=true;mobile_hud.configure(false);assert(mobile_hud.actions.has("Freeze") and mobile_hud.actions.has("Taxi"));print("CAMERA_CONTROLS_PASS")
	mobile_hud.freecam_mode=false
	impact_fx.poly=true;impact_fx.enabled=true;impact_fx.pools=true
	_update_homer(id);var node:MeshInstance3D=agents[id].nodes[14];var d:Dictionary=r[14]
	var point:Vector3=node.to_global(Vector3(d.radius,0,0));impact_fx.surface_flow.start(node,d,point)
	for i in range(120):impact_fx.tick(1.0/60.0)
	var ribbons:int=0
	for m in impact_fx.surface_flow.marks:
		var mark:Variant=m.mesh.get_ref()
		if is_instance_valid(mark) and mark.mesh!=null:ribbons+=1
	print("SURFACE_FLOW ",ribbons," drops ",impact_fx.drops.size());assert(ribbons>0)
	_select_wheel_weapon("Fists");_box_static(Vector3(0,.64,-2.4),Vector3(3,1.28,2),_material(Color(.58,.75,.86)),true);_sync_static_mesh()
	yaw=0.0;pitch=0.0;running=true;auto_recovery=false
	var modes:Dictionary={};var peak:float=0.0
	for i in range(290):
		if i<40:touch_stick=Vector2.ZERO
		elif i<200:
			touch_stick=Vector2(0,1)
			if i==56:offboard_sandbox.request_jump()
			if i%8==0:offboard_sandbox.request_climb()
		else:touch_stick=Vector2.ZERO
		await get_tree().physics_frame
		modes[offboard_sandbox.core.mode]=true
		peak=maxf(peak,offboard_sandbox.feet.y)
	print("PARKOUR_MOTION ",modes.keys()," peak ",peak," final ",offboard_sandbox.feet)
	assert(modes.has("Mantle") and peak>1.0)
	running=false
	_box_static(Vector3(3.0,1.75,1.0),Vector3(0.2,3.5,7),_material(Color(.58,.75,.86)),true)
	_box_static(Vector3(-4.0,0.35,-2.0),Vector3(2.0,0.7,1.6),_material(Color(.58,.75,.86)),true);_sync_static_mesh()
	await get_tree().physics_frame
	var off=offboard_sandbox
	off.parkour_cooldown=0.0;off.parkour_special.clear();off.core.ledge.clear();off.feet=Vector3(2.4,0.55,0.0);off.core.mode="Air";off.core.air_time=0.15;off.core.velocity=Vector3(0,0,-4.0)
	var out:Dictionary=off._special_parkour(Vector3.FORWARD,false,false,false,1.0/60.0)
	assert(out.get("mode","")=="WallRun",str(out))
	for j in range(20):
		off.feet=out.root;out=off._special_parkour(Vector3.FORWARD,false,false,false,1.0/60.0)
		assert(out.get("mode","")=="WallRun",str(out))
	out=off._special_parkour(Vector3.FORWARD,false,false,true,1.0/60.0)
	assert(out.get("authored","")=="walljump" and off.core.velocity.x<0.0)
	print("WALLRUN_WALLJUMP_PASS ",off.core.velocity)
	off.parkour_special.clear();off.parkour_cooldown=0.0;off.core.ledge.clear();off.feet=Vector3(-4.0,0.0,-0.55);off.core.mode="Run";off.core.speed=3.5;off.core.velocity=Vector3(0,0,-3.5)
	out=off._special_parkour(Vector3.FORWARD,true,false,true,1.0/60.0)
	assert(out.get("mode","")=="Vault",str(out))
	var end:Vector3=off.parkour_special.end
	for j in range(50):
		if off.parkour_special.is_empty():break
		off.feet=out.root;out=off._special_parkour(Vector3.FORWARD,false,false,false,1.0/60.0)
	assert(out.root.distance_to(end)<0.02)
	print("VAULT_PATH_PASS ",out.root)
	get_tree().quit()
