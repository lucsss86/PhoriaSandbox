extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,title:String):
	print("CHECK ",title," ",ok)
	if not ok:failures+=1
func _ready():
	super._ready()
	call_deferred("verify")
func frames(n:int):
	for i in n:await get_tree().physics_frame
func verify():
	await frames(5)
	frontend_active=false;frontend_input_blocked=false
	_set_stage("Empty")
	var before:=agents.size()
	_set_session(6)
	running=true
	var game=direct_sandbox
	check(game.enabled and game.player.direct_ready and agents.size()==before,"direct player")
	await frames(45)
	check(game.player.fred.nodes.size()==21 and game.player.fred.idx.has("phys/run_N"),"Fred direct motion tracks")
	var pos:Vector3=game.player.global_position
	game.touch_move=Vector2(0,1)
	await frames(50)
	print(pos," -> ",game.player.global_position)
	check(game.player.global_position.distance_to(pos)>1,"movement")
	game.touch_move=Vector2.ZERO
	game.touch_crouch=true
	await frames(20)
	check(game.player.crouched,"crouch")
	game.touch_crouch=false
	game.jump_held=true
	await frames(14)
	game.jump_held=false
	check(game.player.global_position.y>pos.y+.25,"jump")
	await frames(60)
	for item in ["Gun","Toolgun","Unarmed","Physgun"]:game.equip(item)
	game._native_reaction()
	check(game.ragdoll>=0,"handoff")
	await frames(15)
	_set_session(0)
	_spawn_prop("Sport coupe",Vector3(8,0,0))
	var car=props.back()
	await frames(65)
	for i in 120:
		car.drive(Vector2(0,1),45,.016,false)
		await frames(1)
	print("speed ",car.linear_velocity)
	check(car.linear_velocity.length()>1,"drive")
	car._crumple(Vector3(0,.5,2),.2)
	map_maker.new_map()
	map_maker.spawn_geometry("Wall",Vector3.ZERO)
	map_graphics.apply_surface(props.back(),{"name":"Brick"})
	var data=map_maker._map_data()
	check(map_maker.validate_map_data(data) and JSON.stringify(data).contains("Brick"),"texture saved")
	check(map_maker.restore_data(data) and map_graphics.values().enabled,"map restored")
	_set_stage("Empty")
	check(not map_graphics.values().enabled,"graphics cleared")
	print("FINISHED ",failures)
	get_tree().quit(int(failures>0))
