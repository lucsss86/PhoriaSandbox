extends SceneTree
const FX=preload("res://scripts/impact_fx.gd")
class Fixture extends Node3D:
	var runtime:Variant=null
	var agents:Dictionary={}
func _initialize()->void:call_deferred("run")
func total_pool(fx)->float:
	var sum:float=0.0
	for d in fx.drops:
		if d.landed:sum+=float(d.volume)
	return sum
func run()->void:
	var host:=Fixture.new();root.add_child(host)
	var fx=FX.new(host);fx.poly=true;fx.enabled=true;fx.pools=true
	var body:=MeshInstance3D.new();var shape:=CapsuleMesh.new();shape.radius=0.10;shape.height=0.32;body.mesh=shape;host.add_child(body);body.position=Vector3(0,0.22,0);body.rotation.z=PI*0.5
	var part:Dictionary={"radius":0.10,"half":0.06,"name":"fixture","boxed":null}
	var first:Vector4=FX.wound_profile(0.0);var mid:Vector4=FX.wound_profile(0.3);var late:Vector4=FX.wound_profile(60.0)
	assert(first.x>mid.x and mid.x>0 and late.x==0)
	assert(first.y>late.y and late.z>first.z)
	fx.track_wound(body,body.to_global(Vector3(0.10,0,0)),Vector3.RIGHT,part)
	var early:float=0.0;var initial_length:float=0.0;var later_length:float=0.0
	for i in range(3600):
		fx.tick(1.0/60.0)
		if i==0:initial_length=float(fx.drops[0].get("stream_length",0.0))
		if i==25:
			for d in fx.drops:
				if not d.landed and d.has("stream_length"):later_length=maxf(later_length,float(d.stream_length))
		if i==599:early=total_pool(fx)
		if i%120==0:await process_frame
	var final:float=total_pool(fx)
	print("FLOW length ",initial_length," -> ",later_length,"; pooled volume 10s ",early," 60s ",final,"; active wounds ",fx.wounds.size())
	assert(initial_length>0.1 and later_length<initial_length)
	assert(fx.wounds.size()==1 and fx.wounds[0].age>59.0 and final>early+0.05)
	fx.clear_wound(body);assert(fx.wounds.is_empty() and fx.surface_flow.flows.is_empty())
	fx.clear();print("FLOW_PROFILE_PASS")
	quit()
