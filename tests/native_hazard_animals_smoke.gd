extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,what:String)->void:
	print("CHECK ",what," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Room")
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer")
	var id:int=selected
	check(id>=0 and runtime.core_version()==903,"native SDK core 0.9.3")
	check(runtime.animal_count()==7,"seven native animal names")
	check(runtime.native_hazard(id,1,1)>=0,"native hazard enable")
	_sync_native_network()
	runtime.step()
	check(runtime.native_hazard_status(id).size()==8 and runtime.native_hazard_status(id)[0]==1.0,"host uses native automatic sensing by default")
	for i in range(60):runtime.step()
	var seen:=false;var brace:=false;var f:PackedFloat32Array
	# Z-up bridge boxes use position, rotation, half extents, velocity (13 floats).
	for i in range(55):
		var pos:=2.4-float(i)*0.045
		runtime.set_boxes(PackedFloat32Array([0,pos,1.05,0,0,0,1,0.32,0.32,0.32,0,-2.7,0]))
		runtime.box_spins(PackedFloat32Array([0,0,0]));runtime.box_kinds(PackedFloat32Array([1]))
		runtime.step()
		f=runtime.native_hazard_status(id)
		if f.size()==8:
			seen=seen or f[1]>=0.0 and f[3]>0.0
			brace=brace or f[5]>0.0 or f[6]>0.0
	check(seen,"native automatic object prediction without manual packets")
	check(brace,"native arm intercept / cushion phase")
	runtime.network_lock(id,1);runtime.step();f=runtime.native_hazard_status(id)
	check(f.size()==8 and f[5]==0.0 and f[6]==0.0,"external owner preempts bracing")
	runtime.network_lock(id,0);runtime.set_boxes(PackedFloat32Array());runtime.box_spins(PackedFloat32Array());runtime.box_kinds(PackedFloat32Array())
	var all_finite:=true
	for species in range(7):
		for mode in range(2):
			var a:int=runtime.animal_spawn(species,Vector3(5,0,0),0.0,mode)
			if a<0:all_finite=false;continue
			for j in range(12):runtime.step()
			var ff:PackedFloat32Array=runtime.animal_frames(a)
			if ff.size()!=182:all_finite=false
			for x in ff:
				if not is_finite(x):all_finite=false
			runtime.animal_remove(a)
	check(all_finite,"all 14 animal controller variants return 26 finite frames")
	_sdk_spawn_animal(0,0,Vector3(5,0,0));check(sdk_animals.is_empty(),"authored animal blocked in host")
	_sdk_spawn_animal(0,1,Vector3(5,0,0));check(sdk_animals.is_empty(),"experimental RDR2 blocked in host")
	for species in range(-1,7):
		var full_id:int=runtime.animal_spawn(species,Vector3(5,0,0),0.0,2)
		check(full_id>=0,"full RDR2 native species "+str(species))
		if full_id>=0:
			for j in range(12):runtime.step()
			var full_frames:PackedFloat32Array=runtime.animal_frames(full_id)
			check(not full_frames.is_empty() and full_frames.size()%7==0,"full RDR2 finite frames "+str(species))
			runtime.animal_remove(full_id)
	_sdk_spawn_animal(0,2,Vector3(5,0,0));check(sdk_animals.size()==1,"full animal scene spawns through host")
	if sdk_animals.size()==1:
		check(sdk_animals.values()[0].nodes.size()==26,"actual capsule renderer creates 26 parts")
		var a_id:int=sdk_animals.keys()[0]
		var af:PackedFloat32Array=runtime.animal_frames(a_id)
		check(runtime.animal_hit(a_id,0,Vector3(af[0],af[2],-af[1]),Vector3(120,15,0),0.0)>=0,"native animal impulse accepts valid physical push")
		for j in range(12):runtime.step()
		check(runtime.animal_frames(a_id).size()==182,"animal state remains readable after push")
	_sdk_clear_animals();check(sdk_animals.is_empty(),"animal cleanup")
	var tab:=PackedFloat32Array();tab.resize(500)
	for r in range(25):
		for j in range(4):tab[r*20+j*2]=-1
		tab[r*20+9]=1.0
	check(runtime.hom_reset(id,tab)>=0,"Hall of Meat compatibility initialized")
	var hit:=PackedFloat32Array();hit.resize(21);hit[12]=2.0
	var out:PackedFloat32Array=runtime.hom_step(id,hit,1.0)
	check(out.size()==50 and out[0]==0 and absf(out[25]-2.0)<0.0001,"Hall of Meat scoring preserved")
	runtime.hom_clear(id)
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
