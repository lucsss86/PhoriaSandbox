extends "res://scripts/studio.gd"
var n:=0
var fails:=0
var ids:Array[int]=[]
var max_weights:Dictionary={}
var max_rise:Dictionary={}
var max_leg:float=0.0
var baseline:Dictionary={}
var modes:Array[String]=["Wave","Hands head","Cross arms","Hands up","Kneel surrender","Box guard"]
var shield_id:int=-1
var civilian:int=-1
var shooter:int=-1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:fails+=1
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	for i in range(modes.size()):ids.append(sandbox.spawn("Civilian",Vector3(float(i)*2.8,0,0)))
	shield_id=sandbox.spawn("Civilian",Vector3(0,0,-4))
	civilian=sandbox.spawn("Smart Civilian",Vector3(4,0,-4))
	shooter=sandbox.spawn("Hero",Vector3(4,0,-8));sandbox.brain.living.auto_incidents=false
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if shooter<0:return
	n+=1
	var br=sandbox.brain
	if n==90:
		for i in range(ids.size()):
			var id:int=ids[i];var f:PackedFloat32Array=runtime.part_frames(id)
			baseline[id]=br._p(f,20).y-br._p(f,10).y
			br.gesture(id,modes[i]);check(br.actions.has(id),modes[i]+" starts")
	if n>90 and n<205:
		for id in ids:
			var weights:PackedFloat32Array=runtime.stable_weights(id)
			if weights.size()==21:
				max_weights[id]=maxf(float(max_weights.get(id,0.0)),maxf(weights[18],maxf(weights[19],weights[20])))
				if id==ids[4]:max_leg=maxf(max_leg,maxf(maxf(weights[1],weights[2]),maxf(weights[4],weights[5])))
			var f:PackedFloat32Array=runtime.part_frames(id)
			if f.size()==147:max_rise[id]=maxf(float(max_rise.get(id,0.0)),br._p(f,20).y-br._p(f,10).y-float(baseline.get(id,0.0)))
	if n==205:
		var kneel_frame:PackedFloat32Array=runtime.part_frames(ids[4]);print("KNEEL LEG PEAK ",max_leg," KNEEL BODY hip ",br._p(kneel_frame,0)," knees ",br._p(kneel_frame,2)," ",br._p(kneel_frame,5)," feet ",br._p(kneel_frame,3)," ",br._p(kneel_frame,6)," balancing ",runtime.is_balancing(ids[4]))
		for i in range(ids.size()):
			var id:int=ids[i];print("GESTURE ",modes[i]," peak ",max_weights.get(id,0)," hand rise ",max_rise.get(id,0))
			check(float(max_weights.get(id,0.0))>0.1,modes[i]+" native arm weights")
		check(float(max_rise.get(ids[0],0.0))>0.08,"wave physically lifts hand")
		check(float(max_rise.get(ids[3],0.0))>0.08,"hands-up physically lifts hand")
		check(max_leg>0.05,"kneel uses native leg animation")
	if n==215:
		# Force a recent direct aim record and exercise the actual miss handler.
		sandbox.ai_enabled=true;br.emotions.aim_victim=civilian;br.emotions.aim_identity=br.identities[civilian];br.emotions.last_aim_contact=br.time
		var weapon:int=sandbox._find_weapon("pistol")
		var shooter_frame:PackedFloat32Array=runtime.part_frames(shooter)
		check(br._shoot_ray(shooter,weapon,shooter_frame,Vector3.UP),"actual missed shot resolves")
		check(float(agents[civilian].health)==200.0,"warning shot does not injure civilian")
		check(br.threats.surrendering(civilian),"miss immediately causes surrender")
		check(br.actions.has(civilian),"surrender starts physical action")
		sandbox.brains[shield_id]["protect"]={"shooter":shooter,"victim":civilian,"identity":br.identities[civilian],"until":br.time+5.0,"dive":false}
	if n==270:
		var shield_status:PackedFloat32Array=runtime.stable_status(shield_id)
		print("SHIELD ",shield_status," ",sandbox.brains[shield_id].state)
		check(shield_status.size()==8 and shield_status[4]>0.1,"companion shielding drives native arms")
		print("RESULT ",fails," failures");get_tree().quit(1 if fails else 0)
