extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	var runs:Array=[]
	for model in ["Fred","Modern Fred"]:
		seed(137)
		selected_model=model
		_spawn_homer(Vector3.ZERO,"Homer")
		var id:=selected
		var a:Dictionary=agents[id]
		check(a.character_model==model,model)
		var snapshots:Array=[]
		var last:=PackedFloat32Array()
		var peak:=0.0
		var error:=0.0
		var idle_sum:=0.0
		for tick in 360:
			var f:PackedFloat32Array=runtime.part_frames(id)
			if model=="Modern Fred":modern_fred.idle(id,tick<120 and runtime.is_balancing(id),false,tick/60.0,f)
			_update_homer(id)
			var chest:Vector3=a.nodes[10].position
			if tick==120:
				check(runtime.is_balancing(id),"balance")
				check(_actor_ray_pick(id,chest+Vector3.FORWARD,chest+Vector3.BACK).size()==4,"visible pick")
				check(runtime.ray_pick(id,chest+Vector3.FORWARD,chest+Vector3.BACK).size()==4,"pick")
				check(runtime.grab(id,10,chest,chest+Vector3.RIGHT*.12)>=0,"grab")
			if tick==134:runtime.release(id,10)
			if tick==180:runtime.impulse(id,10,chest,Vector3(155,0,0))
			if tick in [0,110,217,320] and model=="Modern Fred":
				dump(a,tick)
				var matched:=0
				for part in 21:
					var n:MeshInstance3D=a.nodes[part]
					var c:Vector3=n.to_global(n.mesh.get_aabb().get_center())
					for direction in [Vector3.RIGHT,Vector3.UP,Vector3.BACK,Vector3.LEFT,Vector3.DOWN,Vector3.FORWARD]:
						var ray:PackedFloat32Array=runtime.ray_pick(id,c+direction*.31,c)
						if ray.size()==4 and int(ray[0])==part:
							matched+=1;break
				print("Native picks at ",tick," ",matched,"/21")
				if a.get("moving_primitives",false):check(matched==21,"all native parts pickable")
				if tick==110:
					for title in ["T-shirt","Loose pants","Sneakers","Beanie"]:catalog.accessories.equip(title)
					dump(a,111)
					catalog.accessories.remove_selected()
			for i in 21:
				check_finite(a.nodes[i].transform)
				var v:Vector3=recovery._p(f,i)
				if a.get("moving_primitives",false):v+=recovery._q(f,i)*a.primitive_offsets[i]
				var offset:Vector3=a.nodes[i].mesh.get_aabb().get_center()
				var delta:Vector3=a.nodes[i].transform*offset-Vector3(v.x,v.z,-v.y)
				if tick>=90 and tick<120:idle_sum+=delta.length()
				error=maxf(error,(a.nodes[i].transform*offset).distance_to(Vector3(v.x,v.z,-v.y)))
				if not last.is_empty():peak=maxf(peak,recovery._p(last,i).distance_to(v))
			if tick in [0,110,217,320]:print("drift ",tick," ",error," ",runtime.is_fallen(id))
			snapshots.append(f)
			last=f
			_sync_primitive_poses();runtime.step()
		print("Peak step ",peak," origin deviation ",error," fallen ",runtime.is_fallen(id))
		if model=="Modern Fred" and runtime.has_method("collider_transform"):
			check(not a.has("collider_error") and error<.001,"primitive center tracking")
		print("mean idle offset ",idle_sum/630.0)
		check(peak<.35,"continuous transforms")
		for extra in 140:_sync_primitive_poses();runtime.step()
		var lay:PackedFloat32Array=runtime.part_frames(id)
		print("support ",recovery._grounded_for_getup(id,lay)," clear ",recovery.recovery_clear(id,lay))
		var began:bool=recovery.begin(id)
		print("rise ",began)
		check(began,"start rise")
		if began:
			print("clip ",recovery.states[id].clip)
			for t in 250:
				var note:String=recovery.tick(id,1.0/60,false,false,PackedFloat32Array())
				if not note.is_empty():print(note)
				_sync_primitive_poses();runtime.step()
			check(runtime.is_balancing(id) and not runtime.is_fallen(id),"post-rise balance")
		if model=="Modern Fred":
			for title in catalog.accessories.ITEMS:catalog.accessories.equip(title)
			catalog.accessories.remove_selected()
			for title in ["T-shirt","Loose pants","Sneakers","Beanie"]:catalog.accessories.equip(title)
			check(catalog.accessories.worn.size()==16,"wardrobe")
			catalog.accessories.remove_selected()
		runs.append(snapshots)
		_remove_homer()
	print("same packets ",runs[0]==runs[1])
	get_tree().quit(failures)
func check_finite(t:Transform3D)->void:
	if not t.is_finite():failures+=1
func dump(a:Dictionary,tick:int)->void:
	var file:=FileAccess.open("/tmp/fred%d.obj"%tick,FileAccess.WRITE)
	var base:=1
	var parts:Array=a.nodes+a.face
	var colors:=FileAccess.open("/tmp/tints%d.txt"%tick,FileAccess.WRITE)
	for item in catalog.accessories.worn:
		parts.append(item.node)
		parts.append_array(item.node.get_children())
	for n in parts:
		colors.store_line(n.material_override.albedo_color.to_html(false) if n.material_override is StandardMaterial3D else "ffffff")
		file.store_line("o part%d"%base)
		var arrays:Array=n.mesh.surface_get_arrays(0)
		for v in arrays[0]:
			var p:Vector3=n.global_transform*v
			file.store_line("v %f %f %f"%[p.x,-p.z,p.y])
		var idx:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		for j in range(0,idx.size(),3):file.store_line("f %d %d %d"%[base+idx[j],base+idx[j+2],base+idx[j+1]])
		base+=arrays[0].size()
