extends SceneTree
# Run with godot --headless --path . --script res://tests/complex_mechanisms_smoke.gd
const Mechanisms=preload("res://scripts/complex_mechanisms.gd")
class MockHost extends Node:
	var running:bool=true
	var session_mode:int=0
	var lan=null
	func _set_status(_message:String)->void:pass
var errors:int=0
func check(condition:bool,message:String)->void:
	if not condition:errors+=1;push_error(message)
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var host:=MockHost.new();root.add_child(host)
	var mech=Mechanisms.new(host)
	check(mech._compile("sin(time) + a * 2")!=null,"valid arithmetic expression")
	check(mech._compile("load(1)")==null,"disallowed API")
	check(mech._compile_ai("mode = 2\npace = 0.7\nmemory = mem + 1").size()==3,"multi-output AI program")
	check(mech._compile_ai("mode = 2\nunknown = 1").is_empty(),"invalid AI output rejected")
	mech.strength=3.0;var a:int=mech._create("Constant",null,null,Vector3.ZERO,Vector3.ZERO)
	mech.strength=7.0;var b:int=mech._create("Constant",null,null,Vector3.ZERO,Vector3.ZERO)
	var c:int=mech._create("Add",null,null,Vector3.ZERO,Vector3.ZERO)
	mech.modules[c].a=a;mech.modules[c].b=b
	mech.tick(1.0/60.0);mech.tick(1.0/60.0)
	check(is_equal_approx(mech.modules[c].out,10.0),"deterministic two-input wiring")
	var d:int=mech._create("Switch",null,null,Vector3.ZERO,Vector3.ZERO)
	mech.trigger(d,true);mech.trigger(d,false);mech.tick(1.0/60.0)
	check(mech.modules[d].out==1.0,"toggle switch")
	mech.modules[d].toggle=false;mech.trigger(d,false);mech.tick(1.0/60.0)
	check(mech.modules[d].out==0.0,"hold switch release")
	mech.remove(a);check(mech.modules[c].a==0,"removed module disconnects wires")
	print("Complex Mechanisms smoke failures: ",errors)
	host.queue_free();quit(1 if errors else 0)
