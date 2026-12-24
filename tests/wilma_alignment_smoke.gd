extends "res://scripts/studio.gd"
var failures:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1;print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func anchor_error(id:int,f:PackedFloat32Array)->float:
	var max_error:=0.0;var r:Array=agents[id].rig
	for i in range(1,21):
		var parent:int=r[i].parent
		var pa:Array=r[i].anchor_parent;var ca:Array=r[i].anchor
		var a:Vector3=recovery._p(f,parent)+recovery._q(f,parent)*Vector3(pa[0],pa[1],pa[2])
		var b:Vector3=recovery._p(f,i)+recovery._q(f,i)*Vector3(ca[0],ca[1],ca[2])
		max_error=maxf(max_error,a.distance_to(b))
	return max_error
func begin()->void:
	if runtime==null:check(false,"native runtime");get_tree().quit(1);return
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;running=false
	for id in agents.keys():selected=id;_remove_homer()
	select_character_model("Wilma");wilma_eye_style="Homer"
	var w:int=sandbox.spawn("Homer",Vector3.ZERO)
	check(w>=0,"native Wilma spawned")
	if w<0:get_tree().quit(1);return
	var before:PackedFloat32Array=runtime.part_frames(w)
	var err:float=anchor_error(w,before)
	print("Initial joint error (m): ",err)
	check(err<.001,"all 20 native pivots connected")
	check(agents[w].face.size()==8,"actual Homer eyes")
	check(agents[w].nodes[12].material_override.albedo_color.to_html(false)=="d9c5f2","lilac")
	var clips_to_test:Array=[]
	for name in recovery.clips:
		if str(name).to_lower().contains("idle") or str(name).to_lower().contains("walk"):
			clips_to_test.append(name)
		if clips_to_test.size()==6:break
	check(not clips_to_test.is_empty(),"source clips available")
	for name in clips_to_test:
		var pose:PackedFloat32Array=recovery._sample_actor(w,str(name),.43)
		check(pose.size()==147 and anchor_error(w,pose)<.001,"connected retarget "+str(name))
	running=true
	for i in range(180):await get_tree().physics_frame
	var after:PackedFloat32Array=runtime.part_frames(w)
	print("180-frame joint error (m): ",anchor_error(w,after))
	check(anchor_error(w,after)<.02,"joint alignment after 180 live physics frames")
	check(runtime.is_balancing(w) and not runtime.is_fallen(w),"Wilma balances")
	print("RESULT ",checks-failures,"/",checks," passed; ",failures," failures")
	get_tree().quit(1 if failures else 0)
