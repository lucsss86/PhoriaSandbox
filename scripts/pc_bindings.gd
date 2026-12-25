extends Node
## Persistent physical-key bindings. Different modes may reuse the same keys.
const PATH="user://delirium-pc-controls.cfg"
const MODS=KEY_MASK_SHIFT|KEY_MASK_CTRL|KEY_MASK_ALT|KEY_MASK_META
const GROUPS={
	"Movement":[["forward","Move forward",KEY_W],["back","Move backward",KEY_S],["left","Move left",KEY_A],["right","Move right",KEY_D],["sprint","Sprint / boost",KEY_SHIFT],["walk","Walk modifier",KEY_CAPSLOCK]],
	"Player Sandbox":[["spawn","Spawnmenu",KEY_Q],["ride","Ride / exit seat",KEY_E],["reload","Reload / tool settings",KEY_R],["getup","Get up",KEY_F],["ragdoll","Limp ragdoll",KEY_G],["active","Active ragdoll",KEY_T],["dive","Dive",KEY_V],["camera","Change camera",KEY_C],["release","Release / drop from ledge",KEY_X],["undo","Undo spawn",KEY_Z],["weapons","Weapon wheel",KEY_TAB],["gestures","Gesture wheel",KEY_B],["poses","Pose wheel",KEY_2],["pose_hold","Hold physical pose",KEY_ALT],["crouch","Crouch",KEY_CTRL],["jump","Jump",KEY_SPACE],["cycle","Next firearm",KEY_1],["climb","Climb / pull up",KEY_3],["throw","Throw held object",KEY_4],["freeze","Freeze target",KEY_5],["unfreeze","Unfreeze target",KEY_5|KEY_MASK_SHIFT],["unfreeze_all","Unfreeze all",KEY_4|KEY_MASK_SHIFT],["rotate","Rotate held object",KEY_E|KEY_MASK_SHIFT],["tilt","Tilt held object",KEY_R|KEY_MASK_SHIFT],["attack","Alternate attack",KEY_F|KEY_MASK_SHIFT],["aim_fire","Aim / fire",KEY_Q|KEY_MASK_SHIFT],["guard","Box guard",KEY_G|KEY_MASK_SHIFT],["suplex","Suplex",KEY_T|KEY_MASK_SHIFT],["flight","Creative flight toggle",KEY_B|KEY_MASK_SHIFT],["rotate_reverse","Rotate held object (reverse)",KEY_Z|KEY_MASK_SHIFT],["tilt_reverse","Tilt held object (reverse)",KEY_X|KEY_MASK_SHIFT],["curl","Cannonball pose",KEY_V|KEY_MASK_SHIFT],["clean","Toggle clean view",KEY_C|KEY_MASK_SHIFT]],
	"Playroom":[["room_rotate_left","Rotate left",KEY_LEFT],["room_rotate_right","Rotate right",KEY_RIGHT],["room_rotate_up","Rotate up",KEY_UP],["room_rotate_down","Rotate down",KEY_DOWN],["room_freeze","Freeze target",KEY_5]],
	"Studio / Animator":[["studio_camera","Change camera",KEY_C],["studio_clean","Clean view",KEY_H],["taxi","Drive taxi",KEY_E],["taxi_hold","Grab taxi",KEY_V],["play","Play / pause",KEY_SPACE],["step","Single physics step",KEY_PERIOD],["reset","Reset selected actor",KEY_R],["stop","Stop task",KEY_X],["next","Next actor",KEY_TAB],["ball","Throw ball",KEY_1],["block","Throw block",KEY_2],["crate","Spawn crate",KEY_3],["slow","Slow simulation",KEY_Z],["fast","Speed up simulation",KEY_F]],
	"Free camera / Editor":[["up","Rise",KEY_E],["down","Descend",KEY_Q]],
	"Skate 3":[["skate_mount","Mount / dismount / recover",KEY_R],["skate_toggle","Enter / leave skate mode",KEY_C],["skate_lb","Left bumper",KEY_Z],["skate_rb","Right bumper",KEY_X],["skate_ls","Left stick click",KEY_V],["skate_rs","Right stick click",KEY_B],["skate_gmenu","Gesture menu",KEY_H],["skate_gup","Gesture up",KEY_1],["skate_gdown","Gesture down",KEY_2],["skate_gleft","Gesture left",KEY_3],["skate_gright","Gesture right",KEY_4],["skate_jump","Ollie / jump",KEY_SPACE],["skate_kick","Kickflip",KEY_Q],["skate_heel","Heelflip",KEY_E],["skate_grab","Board / grab",KEY_F],["skate_brake","Left trigger",KEY_CTRL]],
	"Physical fighter":[["punch_up","Punch high",KEY_1|KEY_MASK_ALT],["punch_down","Punch low",KEY_2|KEY_MASK_ALT],["punch_left","Punch left",KEY_3|KEY_MASK_ALT],["punch_right","Punch right",KEY_4|KEY_MASK_ALT]]
}
var bindings:Dictionary={}
var defaults:Dictionary={}
var action_group:Dictionary={}
var titles:Dictionary={}
func _ready()->void:
	for group in GROUPS:
		for spec in GROUPS[group]:
			defaults[spec[0]]=int(spec[2]);action_group[spec[0]]=group;titles[spec[0]]=spec[1]
	bindings=defaults.duplicate()
	load_saved()
func _base(code:int)->int:return code & ~MODS
func event_code(event:InputEventKey)->int:
	var k:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
	if k in [KEY_SHIFT,KEY_CTRL,KEY_ALT,KEY_META]:return k
	return k|(KEY_MASK_SHIFT if event.shift_pressed else 0)|(KEY_MASK_CTRL if event.ctrl_pressed else 0)|(KEY_MASK_ALT if event.alt_pressed else 0)|(KEY_MASK_META if event.meta_pressed else 0)
func label(code:int)->String:
	var k:int=_base(code)
	return ("Ctrl+" if code&KEY_MASK_CTRL else "")+("Alt+" if code&KEY_MASK_ALT else "")+("Shift+" if code&KEY_MASK_SHIFT else "")+("Meta+" if code&KEY_MASK_META else "")+OS.get_keycode_string(k)
func text_for(action:String)->String:return label(int(bindings.get(action,0)))
func reserved(code:int)->bool:
	var k:int=_base(code)
	return k==0 or k==KEY_ESCAPE or (k>=KEY_F1 and k<=KEY_F35) or OS.get_keycode_string(k).is_empty()
func conflict(action:String,code:int)->String:
	var group:String=action_group.get(action,"")
	for other in bindings:
		if other==action:continue
		var g:String=action_group[other]
		# Movement is shared; mode-specific layouts can reuse keys. Physical fighter
		# shares the player layout while fists are equipped.
		var shared_player:bool=group in ["Player Sandbox","Physical fighter"] and g in ["Player Sandbox","Physical fighter"]
		if group!=g and group!="Movement" and g!="Movement" and not shared_player:continue
		if int(bindings[other])==code:return str(other)
	return ""
func set_binding(action:String,code:int)->String:
	if not defaults.has(action) or reserved(code):return "Reserved key (Esc and F2 are fixed; function keys are unavailable)."
	var other:=conflict(action,code)
	if not other.is_empty():return "Already assigned to "+str(titles[other])+". Choose another key."
	var old:int=bindings[action];bindings[action]=code
	if save()!=OK:bindings[action]=old;return "Could not save controls."
	return ""
func reset_all()->void:
	bindings=defaults.duplicate();save()
func save()->Error:
	var cfg:=ConfigFile.new()
	for a in bindings:cfg.set_value("keys",a,bindings[a])
	return cfg.save(PATH)
func load_saved()->void:
	var cfg:=ConfigFile.new()
	if cfg.load(PATH)!=OK:return
	var desired:Dictionary=defaults.duplicate()
	for a in defaults:
		var v:Variant=cfg.get_value("keys",a,defaults[a])
		if v is int and not reserved(v):desired[a]=v
	# Validate as a complete map (including swapped keys), not in file order.
	var previous:Dictionary=bindings;bindings=desired
	for a in bindings:
		if not conflict(a,bindings[a]).is_empty():bindings=previous;return
func matches(action:String,event:InputEventKey,allow_shift:bool=false)->bool:
	var code:int=event_code(event);var expected:int=bindings.get(action,0)
	return expected!=0 and (code==expected or (allow_shift and code&MODS==KEY_MASK_SHIFT and expected==_base(code)))
func resolve(group:String,event:InputEventKey)->String:
	var code:int=event_code(event)
	for spec in GROUPS.get(group,[]):
		if int(bindings[spec[0]])==code:return spec[0]
	# Sprint can coexist with ordinary jump, movement and other actions. Explicit
	# Shift chords take priority over the unmodified action.
	if code&MODS==KEY_MASK_SHIFT:
		for spec in GROUPS.get(group,[]):
			if int(bindings[spec[0]])==_base(code):return spec[0]
	return ""
func down(action:String)->bool:
	var code:int=bindings.get(action,0);var k:int=_base(code)
	if k==0 or not Input.is_physical_key_pressed(k):return false
	if code&KEY_MASK_SHIFT and not Input.is_physical_key_pressed(KEY_SHIFT):return false
	if code&KEY_MASK_CTRL and not Input.is_physical_key_pressed(KEY_CTRL):return false
	if code&KEY_MASK_ALT and not Input.is_physical_key_pressed(KEY_ALT):return false
	if code&KEY_MASK_META and not Input.is_physical_key_pressed(KEY_META):return false
	return true
func movement()->Vector2:return Vector2(float(down("right"))-float(down("left")),float(down("forward"))-float(down("back")))
