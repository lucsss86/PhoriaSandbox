extends SceneTree
const FX=preload("res://scripts/impact_fx.gd")
const Flow=preload("res://scripts/wound_surface_flow.gd")
class Fixture extends Node3D:
	var runtime:Variant=null
	var agents:Dictionary={}
func _initialize()->void:call_deferred("run")
func run()->void:
	var host:=Fixture.new();root.add_child(host)
	var rig:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/homer-original.json"))
	var parts:Array=rig.build
	assert(parts[0].parent==null)
	var nodes:Array[MeshInstance3D]=[]
	for i in range(parts.size()):
		var part:Dictionary=parts[i]
		var node:=MeshInstance3D.new();host.add_child(node)
		node.position=Vector3(i*2.0,0.6,0)
		node.set_meta("flow_index",i);node.set_meta("flow_part",part);nodes.append(node)
	var flow=Flow.new()
	assert(Flow._rig_index(null)==-1 and Flow._rig_index(0.0)==0 and Flow._rig_index(-1)==-1)
	# Calf -> foot, with the real null-parent pelvis encountered first.
	var upper:MeshInstance3D=nodes[2];var lower:MeshInstance3D=nodes[3]
	upper.position=Vector3(0,0.60,0);lower.position=Vector3(0,0.27,0)
	var route:Dictionary={"part":parts[2],"visited":[upper.get_instance_id()],"hops":0}
	var p:=Vector3(0,-float(parts[2].half)-float(parts[2].radius),0)
	assert(flow._transfer(route,upper,p))
	assert(route.node.get_ref()==lower)
	# A source with a null parent must also be safe.
	var root_route:Dictionary={"part":parts[0],"visited":[nodes[0].get_instance_id()],"hops":0}
	flow._transfer(root_route,nodes[0],Vector3.DOWN*0.1)
	var fx=FX.new(host);fx.poly=true
	fx.track_wound(upper,upper.to_global(p),Vector3.DOWN,parts[2])
	for i in range(240):
		fx.tick(1.0/60.0)
		if i%60==0:await process_frame
	assert(fx.wounds.size()==1)
	fx.clear();flow.clear()
	print("NULL_PARENT_FLOW_PASS actual rig parts=",parts.size())
	quit()
