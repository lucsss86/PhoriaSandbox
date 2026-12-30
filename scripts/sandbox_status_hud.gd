extends Control
## Small isolated viewport. Only the live avatar's visual pose is mirrored.
const FredPose=preload("res://scripts/fred_direct_pose.gd")
const BlackCatalog=preload("res://scripts/experimental_ui.gd")
const MASK=preload("res://assets/ui/sandbox_portrait.gdshader")
var game
var portrait:SubViewport
var image:TextureRect
var puppet:Node3D
var fred=FredPose.new()
var camera:Camera3D
var hp:=200.0
var pain:=0.0
var age:=0.0
var refresh:=0.0
var layout_rect:=Rect2()
var last_health:=200.0
var catalog_font:Font
var panel_style:StyleBoxFlat
var accent:=Color("#ffb56d")
func setup(g)->void:
	catalog_font=preload("res://scripts/sandbox_catalog_theme.gd").theme().default_font
	panel_style=BlackCatalog.outline(false,false,false);panel_style.bg_color=Color(0,0,0,.84);panel_style.border_color=Color(1,1,1,.14);panel_style.set_corner_radius_all(1);panel_style.set_border_width_all(1)
	game=g;mouse_filter=Control.MOUSE_FILTER_IGNORE;set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait=SubViewport.new();portrait.own_world_3d=true;portrait.transparent_bg=true;portrait.size=Vector2i(144,144);portrait.msaa_3d=Viewport.MSAA_DISABLED;portrait.render_target_update_mode=SubViewport.UPDATE_DISABLED;add_child(portrait)
	puppet=Node3D.new();portrait.add_child(puppet)
	fred.setup(puppet,game.host.rig,game.host.character_profile)
	for m in puppet.find_children("*","MeshInstance3D",true,false):m.layers=1;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#303a43");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#d8e5f5");env.environment.ambient_light_energy=.67;portrait.add_child(env)
	var lamp:=DirectionalLight3D.new();lamp.rotation_degrees=Vector3(-30,-145,0);lamp.light_energy=1.25;portrait.add_child(lamp)
	var rim:=DirectionalLight3D.new();rim.rotation_degrees=Vector3(-20,35,0);rim.light_color=Color("#b4d9ff");rim.light_energy=.75;portrait.add_child(rim)
	camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=.34;portrait.add_child(camera);camera.current=true
	image=TextureRect.new();image.texture=portrait.get_texture();image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.mouse_filter=Control.MOUSE_FILTER_IGNORE;var mat:=ShaderMaterial.new();mat.shader=MASK;image.material=mat;add_child(image)
func _process(dt:float)->void:
	if game==null or not game.enabled or not is_instance_valid(game.player) or not is_visible_in_tree():return
	var health:float=game.health
	if health<last_health:pain=1.0
	last_health=health;hp=lerpf(hp,health,1.0-exp(-dt*10));pain=move_toward(pain,0,dt*2.0);age+=dt
	var h:=game.host.mobile_hud as Control
	var k:=clampf(minf(size.y/680.0,size.x/960.0),.58,1.25)
	var bottom:float=maxf(12.0,float(game.host.drawn_ui.tab_height) if game.host.drawn_ui!=null else 12.0)
	var start:=Vector2(22, size.y-112*k-bottom-4)
	# The shared touch stick owns the bottom-left corner. Put vitals immediately
	# above it, following the saved and left-handed layout.
	if is_instance_valid(h) and h.visible:
		var stick_at:Vector2=h.position+h.center
		if not h.left_handed and Rect2(start,Vector2(268,112)*k).intersects(Rect2(stick_at-Vector2.ONE*h.radius,Vector2.ONE*h.radius*2)):
			start.y=minf(start.y,stick_at.y-h.radius-112*k-8)
		start.x=maxf(start.x,h.position.x+8)
	else:
		if game.host.drawn_ui!=null:start.x=maxf(start.x,float(game.host.drawn_ui.rail_width)+10)
	start.y=maxf(start.y,10)
	layout_rect=Rect2(start,Vector2(268,112)*k);image.position=start+Vector2(6,5)*k;image.size=Vector2.ONE*100*k
	refresh-=dt
	if refresh<=0:
		refresh=.05
		for i in 21:fred.nodes[i].transform=game.player.fred.nodes[i].transform
		if game.ragdoll>=0 and game.host.agents.has(game.ragdoll):
			var native_nodes:Array=game.host.agents[game.ragdoll].nodes
			if native_nodes.size()==21:
				var inv:Transform3D=native_nodes[0].global_transform.affine_inverse()
				for i in 21:fred.nodes[i].transform=inv*native_nodes[i].global_transform
		var point:Vector3=fred.nodes[12].global_position+Vector3.UP*.025
		camera.position=point+Vector3(.035,.015,.70);camera.look_at(point)
		portrait.render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()
func _draw()->void:
	if layout_rect.size.x<=0:return
	var k:=layout_rect.size.x/268.0;var p:=layout_rect.position;var c:=p+Vector2(56,55)*k
	draw_style_box(panel_style,Rect2(p+Vector2(63,19)*k,Vector2(205,76)*k))
	draw_circle(c,55*k,Color(.025,.025,.025,.96),true,-1,true)
	var from:float=deg_to_rad(-80);var to:float=deg_to_rad(80);var fraction:=clampf(hp/200.0,0,1)
	var tint:=Color.WHITE.lerp(Color("#ff6745"),1-smoothstep(0.10,.5,fraction))
	draw_arc(c,55*k,from,to,48,Color(1,1,1,.20),5*k,true)
	if fraction>.002:draw_arc(c,55*k,to-(to-from)*fraction,to,48,tint,5*k,true)
	if pain>0:draw_arc(c,50*k,0,TAU,48,Color(1,.26,.20,pain*.65),2*k,true)
	var font:Font=catalog_font
	draw_string(font,p+Vector2(120,42)*k,"HEALTH",HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(10*k),Color(1,1,1,.64))
	draw_string(font,p+Vector2(120,73)*k,str(roundi(hp)),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(26*k),tint)
	draw_line(p+Vector2(181,26)*k,p+Vector2(181,86)*k,Color(1,1,1,.16),k,true)
	var label:String="AMMO" if game.equipped=="Gun" else "TOOL"
	draw_string(font,p+Vector2(192,42)*k,label,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(10*k),Color(1,1,1,.64))
	if game.equipped=="Gun":
		draw_string(font,p+Vector2(192,70)*k,str(game.mag),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(24*k),Color.WHITE)
		draw_string(font,p+Vector2(192,86)*k,"/ "+str(game.reserve),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(11*k),Color(1,1,1,.55))
	else:
		draw_string(font,p+Vector2(192,70)*k,game.equipped.to_upper().left(9),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(12*k),Color.WHITE)
