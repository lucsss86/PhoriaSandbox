extends "res://scripts/studio.gd"
const Binding=preload("res://scripts/physical_binding.gd")
var hero:=-1
var ticks:=0
var key:=""
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);running=false
	if is_instance_valid(frontend):frontend.root.hide()
	for old in agents.keys():selected=old;_remove_homer()
	open_creator_studio("character");await get_tree().process_frame
	var editor=creator_studio
	assert(editor.load_bytes(FileAccess.get_file_as_bytes("res://assets/skins/fred.glb"),"ALS temporary binding fixture"))
	var entry:Dictionary=editor.draft.duplicate(true);key=entry.id
	entry.physical_binding=Binding.fresh();entry.physical_binding.edits[14]=[.01,0,0,1.2,1.1]
	assert(creator_mods.valid(entry))
	var mesh:ArrayMesh=creator_mods.make_mesh(editor.data,entry.bones,entry)
	var skin:=Skin.new()
	for i in range(21):skin.add_bind(i,Transform3D(Basis.IDENTITY,-creator_mods.v(entry.bones[i])))
	creator_mods.entries[key]=entry;creator_mods.cache[key]={"mesh":mesh,"bounds":editor.data.bounds,"skin":skin}
	editor.close();await get_tree().process_frame
	select_character_model(key);_set_session(5);hero=sandbox.hero
	assert(hero>=0 and agents[hero].has("physical_binding_state"))
	assert(agents[hero].get("native_fitted",false))
	sandbox.ai_enabled=false;auto_recovery=false;yaw=0;running=true
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if hero<0:return
	ticks+=1
	if ticks==45:stick=Vector2(0,1)
	if ticks==100:sandbox.player_tools.crouched=true
	if ticks==160:stick=Vector2(1,0)
	if ticks==230:
		var off=offboard_sandbox
		assert(off.player_port.samples>180 and off.player_port.failures==0)
		assert(off.legacy_movement_steps==0)
		assert(agents[hero].custom_model_node.skin.get_bind_count()==21)
		assert(not runtime.is_fallen(hero))
		print("ALS_PORT_CUSTOM_BINDING_RESULT samples=",off.player_port.samples," physical_binding=",agents[hero].has("physical_binding_state")," fitted=",agents[hero].native_fitted)
		get_tree().quit()
