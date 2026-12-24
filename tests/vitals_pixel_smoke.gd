extends "res://scripts/studio.gd"
var failures:=0
var checks:=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	checks+=1;print("CHECK ",label," ",ok)
	if not ok:failures+=1
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	image.save_png("/mnt/data/Delirium-Death-"+name+".png")
func begin()->void:
	_set_stage("Empty");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	_set_session(5);sandbox.ai_enabled=false;running=true
	for i in range(10):await get_tree().process_frame
	var id:int=sandbox.hero;var v=player_vitals
	check(agents.has(id) and v.actor==id,"active player HUD")
	check(v.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"nearest pixel filtering")
	for mood in ["neutral","hurt","scared","weak","blink","dead"]:
		check(v.expression_textures[mood].get_size()==Vector2(128,128),"sprite "+mood)
	check(v.skull.get_size()==Vector2(128,128),"skull sprite")
	v.set_process(false)
	# deterministic presentation times, real player damage pipeline
	v.elapsed=1.0;v.pain=0;v.previous=200
	check(v._head_state()=="neutral" or v._head_state()=="scared","living expression")
	sandbox.brain._damage(id,25.0,-1,runtime.center(id))
	v._process(0.016)
	check(v._head_state()=="hurt" and not v.death_active,"damage switches to hurt")
	await capture("Health")
	agents[id]["health"]=20.0;v._process(0.016);v.pain=0.0
	check(v._head_state()=="weak","low health expression")
	sandbox.brain._damage(id,300.0,-1,runtime.center(id))
	v._process(0.016)
	check(v.death_active and v._head_state()=="dead","lethal hit enters death screen")
	check(not v.respawn_button.visible,"respawn hidden during animation")
	var phrase:String=v.death_line
	check(v.DEATH_LINES.has(phrase),"valid random caption")
	v.anim_age=0.52;v.queue_redraw();await capture("Impact")
	v.anim_age=0.86;v.queue_redraw();await capture("Crack")
	v.anim_age=1.12;v.queue_redraw();await capture("Split")
	v.anim_age=2.15;v._process(0.0)
	check(v.respawn_button.visible,"respawn available after reveal")
	check(v.death_line==phrase,"caption stable during death")
	await capture("Reveal")
	# Use same signal as GUI button. Real mouse click in GUI run.
	if DisplayServer.get_name()!="headless":
		var pos:Vector2=v.respawn_button.get_global_rect().get_center()
		for pressed in [true,false]:
			var ev:=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.position=pos;ev.global_position=pos;ev.pressed=pressed
			Input.parse_input_event(ev);await get_tree().process_frame
	else:v.respawn_button.pressed.emit()
	v._process(0.016)
	check(agents.has(sandbox.hero) and float(agents[sandbox.hero].health)==200.0,"respawn restores full health")
	check(not v.death_active and not v.respawn_button.visible,"respawn clears death overlay")
	var seen:Dictionary={};var prev:=phrase
	for i in range(100):
		v._choose_death_line()
		if v.death_line==prev:break
		seen[v.death_line]=true;prev=v.death_line
	check(seen.size()>=10,"randomized nonrepeating captions")
	print("RESULT ",checks-failures,"/",checks," passed, ",failures," failures")
	get_tree().quit(1 if failures else 0)
