extends SceneTree
# Run with: godot --headless --path . --script tests/offboard_graph_smoke.gd
const Graph=preload("res://scripts/offboard_motion_graph.gd")
func _initialize()->void:
	var graph=Graph.new()
	assert(graph.spaces.size()==9)
	var count:int=0
	for name in graph.spaces:
		var space:Dictionary=graph.spaces[name]
		for c in space.candidates:
			var args:Dictionary={}
			for i in range(space.parameters.size()):args[space.parameters[i].name]=c.values[i]
			assert(graph.select(name,args)==c.clip)
			count+=1
	assert(count==60)
	assert(not graph.branch("NB_LAND_BIG_GRND_0_INTO_STAND",0.49))
	assert(graph.branch("NB_LAND_BIG_GRND_0_INTO_STAND",0.5))
	assert(graph.select("NB_RUN_FWD_INTO_STAND_0",{"CADENCESTARTPERCENT":0.99})=="NB_RUN_FWD_0_INTO_STAND_0")
	print("Offboard graph data smoke: PASS")
	quit()
