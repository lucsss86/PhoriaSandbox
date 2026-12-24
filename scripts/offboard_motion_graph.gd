extends RefCounted
## Offline ABIN selection-space and authored attribute evaluator, independent of Skate runtime.
var spaces:Dictionary={}
var attributes:Dictionary={}
var trajectories:Dictionary={}
func _init()->void:
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/offboard/selection_graph.json"))
	if data is Dictionary:
		spaces=data.get("spaces",{});attributes=data.get("attributes",{});trajectories=data.get("trajectories",{})
func select(space:String, inputs:Dictionary)->String:
	var definition:Dictionary=spaces.get(space,{})
	if definition.is_empty():return ""
	var params:Array=definition.parameters;var best:float=INF;var selected:String=""
	for p in params:
		if not inputs.has(p.name):return ""
	for candidate in definition.candidates:
		var distance:float=0.0
		for i in range(params.size()):
			var p:Dictionary=params[i];var x:float=inputs[p.name];var y:float=candidate.values[i]
			var span:float=float(p.maximum)-float(p.minimum)
			if span>0.0000152587890625:x/=span;y/=span
			var d:float=y-x
			if int(p.mode)==1 and x>y:d=1.0-x+y
			elif int(p.mode)==2:d=minf(absf(d),1.0-absf(d))
			distance+=float(p.weight)*d*d
		if distance<best:best=distance;selected=candidate.clip
	return selected
func attr(clip:String,key:String,progress:float,fallback:float)->float:
	var a:Dictionary=attributes.get(clip,{}).get(key,{})
	if a.is_empty():return fallback
	if float(a.start)<0.0 and float(a.end)<0.0:return float(a.value)
	if progress>=float(a.start) and progress<=float(a.end):return float(a.value)
	return fallback
func branch(clip:String,progress:float)->bool:
	return attr(clip,"CANBRANCH",progress,0.0)>0.0
func root_sample(clip:String,time:float)->Vector3:
	var track:Dictionary=trajectories.get(clip,{})
	if track.is_empty():return Vector3.ZERO
	var samples:Array=track.xz;var last:int=samples.size()-1
	var at:float=clampf(time*float(track.fps),0.0,float(last));var i:int=floori(at);var j:int=mini(i+1,last)
	var a:Vector3=Vector3(float(samples[i][0]),0.0,float(samples[i][1]))
	var b:Vector3=Vector3(float(samples[j][0]),0.0,float(samples[j][1]))
	return a.lerp(b,at-float(i))
func root_delta(clip:String,time:float,dt:float)->Vector3:
	return root_sample(clip,time+dt)-root_sample(clip,time)
