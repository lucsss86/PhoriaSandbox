extends SceneTree
# Run: godot --headless --path . --script tests/skate_combo_smoke.gd
# Synthetic event packets exercise scoring logic; not evidence of native gameplay.
const Combo=preload("res://scripts/skate_combo.gd")
var failed:=false
func check(ok:bool,why:String)->void:
	if not ok:
		failed=true;push_error(why)
func _initialize()->void:
	var c=Combo.new()
	c.seed("Rolling","")
	c.sample("Airborne","Ollie",false,false,0.05,3.0)
	check(c.base_points==50,"first trick")
	for i in range(10):c.sample("Airborne","Ollie",false,false,0.05,3.0)
	check(c.base_points==50,"persistent label must not award more points")
	c.sample("Manual","",false,false,0.1,3.0)
	check(c.count==2 and c.multiplier()==2,"manual link and original x2 artwork tier")
	var held:int=c.base_points
	for i in range(20):c.sample("Manual","",false,false,0.1,3.0)
	check(c.base_points>held and c.total==0,"manual holds line and earns points")
	c.sample("Airborne","Kickflip",false,false,0.1,3.0)
	c.sample("Grind","",false,false,0.1,3.0)
	check(c.count==4 and c.multiplier()==3,"four links give x3")
	var expected:int=c.value()
	c.sample("Wipeout","",false,true,0.1,3.0)
	check(c.total==0 and c.lost and c.last_result==expected and c.base_points==0,"bail forfeits line")
	c.seed("Rolling","")
	c.sample("Airborne","Kickflip",false,false,0.1,3.0)
	for i in range(40):c.sample("Rolling","",false,false,0.1,3.0)
	check(c.total==100 and c.best==100 and c.base_points==0,"landing and timeout bank once")
	for i in range(40):c.sample("Rolling","",false,false,0.1,3.0)
	check(c.total==100,"no duplicate banking")
	c.sample("Airborne","Ollie",false,false,0.1,3.0)
	c.sample("BipedWalking","",true,false,0.1,3.0)
	check(c.total==100 and c.lost,"offboard midair cannot bank")
	c.reset_session();check(c.total==0 and c.best==0 and c.entries.is_empty(),"new session resets scoring")
	if not failed:print("Skate combo smoke PASS")
	quit(1 if failed else 0)
