extends "res://scripts/studio.gd"
var ticks:=0
var failures:=0
var spider:=-1
var victim:=-1
var mutant:=-1
var distorted:=-1
var start:=Vector3.ZERO
var initial_hp:=200.0
var fled:=false
var moved:=0.0
var combat_seen:=false
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	catalog._category("Monsters");check(catalog.items.size()==3,"three monster catalog entries")
	mutant=monsters.spawn("Mutated Homer",Vector3(20,0,0));distorted=monsters.spawn("Distorted Homer",Vector3(24,0,0))
	check(mutant>=0 and distorted>=0 and agents.has(mutant) and agents.has(distorted),"native mutant spawns")
	if mutant<0 or distorted<0:get_tree().quit(1);return
	check(runtime.part_frames(mutant).size()==147 and runtime.part_frames(distorted).size()==147,"native 21-body frames")
	check(agents[mutant].health==520.0 and agents[distorted].health==280.0,"monster health")
	check(agents[mutant].custom!=agents[distorted].custom and runtime.body_dimensions(mutant)!=runtime.body_dimensions(distorted),"native physical proportions differ")
	selected=mutant;_remove_homer();selected=distorted;_remove_homer()
	victim=sandbox.spawn("Homer",Vector3(0,0,-4));spider=monsters.spawn_spider(Vector3.ZERO)
	check(spider>=0 and monsters.spiders[spider].legs.size()==8,"eight leg spider")
	start=monsters.spiders[spider].body.global_position
	sandbox.ai_enabled=true;running=true;single_step=false
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if spider<0:return
	ticks+=1
	if ticks<260:
		moved=maxf(moved,monsters.spiders[spider].body.global_position.distance_to(start))
		if bool(monsters.spiders[spider].hit):combat_seen=true
	if ticks==260:
		check(moved>1.0 and int(monsters.spiders[spider].steps)>0,"spider pursues and steps")
		print("ATTACK ",combat_seen," hp ",agents[victim].health," distance ",moved," steps ",monsters.spiders[spider].steps)
		check(combat_seen and agents[victim].health<initial_hp,"spider actual native contact damage")
		selected=victim;_remove_homer()
		var at:Vector3=monsters.spiders[spider].body.global_position+Vector3(0,0,-4)
		victim=sandbox.spawn("Civilian",Vector3(at.x,0,at.z))
		monsters.spiders[spider].cooldown=8.0
	if ticks>260 and ticks<400 and sandbox.brains.has(victim):
		if str(sandbox.brains[victim].state)=="Flee monster" and bool(sandbox.brains[victim].get("run",false)):fled=true
	if ticks==400:
		check(fled,"civilian selects panic sprint")
		monsters.damage(spider,1000.0,Vector3.RIGHT*30.0)
		check(monsters.spiders[spider].health==0.0,"spider damage and death")
		monsters.remove(spider);check(monsters.spiders.is_empty(),"spider cleanup")
		print("MONSTER FAILURES ",failures);get_tree().quit(1 if failures else 0)
