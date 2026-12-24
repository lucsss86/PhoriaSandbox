extends SceneTree
## Run on a Godot host: godot --headless --path . --script tests/homer_reactions_smoke.gd
const Threats=preload("res://scripts/homer_threats.gd")
func _initialize()->void:
	var fixtures:Array=[
		[0.1,0.1,0.66,100.0,true,true,false,true,"Hands up"],
		[0.3,0.9,0.70,100.0,true,true,false,true,"Plead"],
		[0.1,0.9,0.95,20.0,true,true,true,true,"Give up"],
		[0.9,0.8,0.65,100.0,true,true,true,true,"Resist"],
		[0.1,0.7,0.75,100.0,false,false,false,true,"Scared trembling"],
		[0.8,0.7,0.25,100.0,false,false,false,true,"Investigate"],
		[0.35,0.7,0.70,50.0,false,false,false,true,"Retreat"],
		[0.1,0.9,0.95,20.0,true,true,true,false,"Retreat"]]
	for x in fixtures:
		var got:String=Threats.choose(float(x[0]),float(x[1]),float(x[2]),float(x[3]),bool(x[4]),bool(x[5]),bool(x[6]),bool(x[7]))
		if got!=str(x[8]):
			push_error("Homer reaction policy fixture failed: "+str(x)+" -> "+got);quit(1);return
	print("Homer reaction policy smoke passed: 8 cases")
	quit(0)
