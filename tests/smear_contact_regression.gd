extends SceneTree
class RuntimeStub extends RefCounted:
	var wound_contact:=false
	var x:=0.0
	var height:=0.02
	func part_frames(_id:int)->PackedFloat32Array:
		var f:=PackedFloat32Array();f.resize(147)
		for i in range(21):f[i*7+6]=1.0
		f[7]=x;f[9]=height
		return f
	func part_motion(_id:int)->PackedFloat32Array:
		var m:=PackedFloat32Array();m.resize(126);m[6]=1.0;return m
	func contact(_id:int,part:int)->bool:return wound_contact if part==1 else true
	func is_severed(_id:int,_part:int)->bool:return false
	func is_fallen(_id:int)->bool:return true
class OwnerStub extends Node3D:
	var runtime=RuntimeStub.new()
	var agents:Dictionary={1:true}
	var drag_id:=1
var failed:=false
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failed=true
func _initialize()->void:run.call_deferred()
func run()->void:
	var host:=OwnerStub.new();root.add_child(host)
	var floor:=StaticBody3D.new();host.add_child(floor)
	var col:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(200,.2,200);col.shape=box;floor.add_child(col);floor.position.y=-.1
	var body:=Node3D.new();host.add_child(body);body.set_meta("flow_actor",1);body.set_meta("flow_index",1)
	var fx=load("res://scripts/impact_fx.gd").new(host);fx.poly=true;fx.wound_budget=0
	fx.wounds.append({"body":weakref(body),"local":Vector3.ZERO,"contact":true,"speed":1.0,"last_stamp":Vector3.INF})
	await physics_frame;await physics_frame
	for i in range(12):host.runtime.x+=.2;fx._wound_contacts(.2)
	check(fx.drops.is_empty(),"contact on another body part never leaves wound trails")
	host.runtime.wound_contact=true;host.runtime.height=.25
	for i in range(12):host.runtime.x+=.2;fx._wound_contacts(.2)
	check(fx.drops.is_empty(),"raised wound does not project a trail onto the floor")
	host.runtime.height=.02
	for i in range(12):host.runtime.x+=.2;fx._wound_contacts(.2)
	check(fx.drops.size()>0 and fx.drops.size()<12,"floor-contact wound leaves sparse drag marks")
	var shapes:Dictionary={}
	for d in fx.drops:
		shapes[d.shape]=true
		check(d.shape.x<=.023 and d.shape.z<=.075,"drag mark size reduced")
	check(shapes.size()>1,"drag marks vary in width and length")
	var before:int=fx.drops.size();host.runtime.wound_contact=false
	for i in range(12):host.runtime.x+=.2;fx._wound_contacts(.2)
	check(fx.drops.size()==before,"lifting wounded part stops the trail immediately")
	print("SMEAR RESULT ","FAIL" if failed else "PASS");quit(1 if failed else 0)
