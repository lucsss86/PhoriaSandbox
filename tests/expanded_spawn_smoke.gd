extends "res://scripts/studio.gd"
var tick_count:=0
var failures:=0
var before_props:=0
var before_actors:=0
var ray_point:=Vector3.ZERO
var original_width:=0.0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	_set_session(5);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	running=true;_open_named("Spawn")
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if runtime==null or catalog==null:return
	tick_count+=1
	if tick_count==20:
		check(not catalog.expanded,"compact default")
		original_width=drawer.size.x
		catalog.expand_button.pressed.emit()
	if tick_count==30:
		check(catalog.expanded and drawer.size.x>original_width*1.5,"expanded width")
		check(catalog.tools_panel.visible and catalog.category_bar.columns>=4,"tools and tabs visible")
		catalog._category("Objects")
		check(catalog.item_grid.get_child_count()==catalog.OBJECTS.size()+1,"all objects in shared grid")
		before_props=props.size()
		var center:=Vector2(render_view.size)*0.5
		ray_point=catalog._aim_spawn_point(catalog.items[0].data,cam.project_ray_origin(center),cam.project_ray_normal(center))
		catalog.items[0].button.pressed.emit()
	if tick_count==32:
		check(props.size()==before_props+1,"click spawns one prop")
		if props.size()>before_props:check(props.back().global_position.distance_to(ray_point)<1.0,"spawned near aim point")
		catalog._category("Homers");before_actors=agents.size();catalog.team=2
		catalog.items[0].button.pressed.emit()
	if tick_count==34:
		check(agents.size()==before_actors+1,"click spawns native Homer")
		check(agents[selected].team==2,"team selection preserved")
		catalog._choose_tool("Hinge")
		check(mechanisms.chosen=="Hinge" and sandbox.equipped=="Toolgun","right tool selects actual toolgun")
		check(mechanisms.tool_picker.get_item_text(mechanisms.tool_picker.selected)=="Hinge","settings picker synced")
		catalog._category("Objects");catalog.expand_button.pressed.emit()
	if tick_count==40:
		check(not catalog.expanded and absf(drawer.size.x-original_width)<5.0,"minimize restores compact width")
		check(not catalog.tools_panel.visible and catalog.category=="Objects","minimize retains category")
		var button:Button=catalog.items[0].button
		var at:Vector2=button.get_global_rect().get_center()
		var item:Dictionary=catalog._pick(at)
		check(not item.is_empty(),"compact drag item hit test")
		if not item.is_empty():catalog._start(item,at,-1)
		check(catalog.finger==-1 and is_instance_valid(catalog.preview),"compact drag preview still works")
		catalog.cancel();catalog.expand_button.pressed.emit()
	if tick_count==45:
		catalog._return_to_world();check(not dock_visible,"close to world")
		_open_named("Spawn");check(catalog.expanded,"expanded preference retained")
		print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
