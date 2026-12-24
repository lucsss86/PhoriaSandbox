extends "res://tests/als_model.gd"
## Regression for the render merge and cached idle target; V3 anatomy test is inherited.
func old_idle(id:int,time:float,actual:PackedFloat32Array)->PackedFloat32Array:
	var a:Dictionary=agents[id];var fit:Dictionary=a.als_skin.fit
	var samples:Array=fit.idle;var phase:float=fposmod(time,fit.duration)/fit.duration*samples.size()
	var first:int=floori(phase);var alpha:float=phase-first
	var f:PackedFloat32Array=samples[first];var next:PackedFloat32Array=samples[(first+1)%samples.size()]
	var turn:=Quaternion(Vector3.BACK,recovery._body_heading(actual)-recovery._body_heading(f))
	var origin:Vector3=recovery._p(actual,0)-turn*recovery._p(f,0).lerp(recovery._p(next,0),alpha)
	var out:=PackedFloat32Array();out.resize(147)
	for i in range(21):
		var q:Quaternion=(turn*recovery._q(f,i).slerp(recovery._q(next,i),alpha)).normalized()
		var p:Vector3=origin+turn*recovery._p(f,i).lerp(recovery._p(next,i),alpha)
		if i>0:
			var part:Dictionary=a.rig[i];var parent:int=part.parent
			p=recovery._p(out,parent)+recovery._q(out,parent)*als_mannequin.Rig.vec(part.anchor_parent)-q*als_mannequin.Rig.vec(part.anchor)
		recovery._write(out,i,p,q)
	return out
func stats(mesh:Mesh)->Dictionary:
	var v:int=0;var i:int=0
	for s in range(mesh.get_surface_count()):
		var arrays:Array=mesh.surface_get_arrays(s)
		v+=arrays[Mesh.ARRAY_VERTEX].size();i+=arrays[Mesh.ARRAY_INDEX].size()
	return {"surfaces":mesh.get_surface_count(),"vertices":v,"indices":i}
func begin()->void:
	super.begin()
	var src:Mesh=als_mannequin.model.mesh;var dest:Mesh=agents[ids[0]].als_skin.mesh.mesh
	var before:Dictionary=stats(src);var after:Dictionary=stats(dest)
	assert(before.vertices==after.vertices and before.indices==after.indices)
	assert(after.surfaces==2,"expected two compatible material batches")
	# Exact attribute sequences per material and adjusted index streams, including native bone remapping.
	var binds:=PackedInt32Array()
	for b in range(als_mannequin.model.skin.get_bind_count()):
		var bone:int=als_mannequin.model.skin.get_bind_bone(b)
		if bone<0:bone=als_mannequin.source.find_bone(als_mannequin.model.skin.get_bind_name(b))
		binds.append(als_mannequin._bone_part(bone))
	for d in range(dest.get_surface_count()):
		var got:Array=dest.surface_get_arrays(d);var vertex:int=0;var at:int=0
		for s in range(src.get_surface_count()):
			if src.surface_get_material(s)!=dest.surface_get_material(d):continue
			var arr:Array=src.surface_get_arrays(s);var n:int=arr[Mesh.ARRAY_VERTEX].size()
			for k in range(n):
				assert(got[Mesh.ARRAY_VERTEX][vertex+k].distance_to(arr[Mesh.ARRAY_VERTEX][k])<.0001)
				assert(got[Mesh.ARRAY_NORMAL][vertex+k].distance_to(arr[Mesh.ARRAY_NORMAL][k])<.0002)
				assert(got[Mesh.ARRAY_TEX_UV][vertex+k].distance_to(arr[Mesh.ARRAY_TEX_UV][k])<.0001)
			var weight_count:int=arr[Mesh.ARRAY_BONES].size()/n
			for k in range(arr[Mesh.ARRAY_BONES].size()):
				assert(got[Mesh.ARRAY_BONES][vertex*weight_count+k]==binds[arr[Mesh.ARRAY_BONES][k]])
				assert(absf(got[Mesh.ARRAY_WEIGHTS][vertex*weight_count+k]-arr[Mesh.ARRAY_WEIGHTS][k])<.0001)
			for k in range(arr[Mesh.ARRAY_INDEX].size()):assert(got[Mesh.ARRAY_INDEX][at+k]==arr[Mesh.ARRAY_INDEX][k]+vertex)
			vertex+=n;at+=arr[Mesh.ARRAY_INDEX].size()
		assert(vertex==got[Mesh.ARRAY_VERTEX].size() and at==got[Mesh.ARRAY_INDEX].size())
	var max_error:=0.0
	for id in ids:
		var actual:PackedFloat32Array=runtime.part_frames(id)
		for j in range(100):
			var a:PackedFloat32Array=old_idle(id,j*.027,actual);var b:PackedFloat32Array=als_mannequin.idle_target(id,j*.027,actual)
			for k in range(147):max_error=maxf(max_error,absf(a[k]-b[k]))
	assert(max_error<.00001)
	var id:int=ids[0];var frames:PackedFloat32Array=runtime.part_frames(id)
	var old_times:Array[int]=[];var new_times:Array[int]=[]
	for repeat in range(5):
		var start:int=Time.get_ticks_usec()
		for j in range(1000):old_idle(id,j*.027,frames)
		old_times.append(Time.get_ticks_usec()-start)
		start=Time.get_ticks_usec()
		for j in range(1000):als_mannequin.idle_target(id,j*.027,frames)
		new_times.append(Time.get_ticks_usec()-start)
	old_times.sort();new_times.sort()
	print("ALS_OPT_RESULT ",JSON.stringify({"before":before,"after":after,"idle_max_component_error":max_error,"old_idle_us_per_sample":old_times[2]/1000.0,"new_idle_us_per_sample":new_times[2]/1000.0}))
