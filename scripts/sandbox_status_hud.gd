extends Control
## Small isolated viewport. Only the live avatar's visual pose is mirrored.
const SOURCE=preload("res://addons/godot_als/character/als_character.glb")
const MASK=preload("res://assets/ui/sandbox_portrait.gdshader")
var game
var portrait:SubViewport
var image:TextureRect
var puppet:Node3D
var bones:Skeleton3D
var camera:Camera3D
var hp:=200.0
var pain:=0.0
var age:=0.0
var refresh:=0.0
var layout_rect:=Rect2()
var last_health:=200.0
var accent:=Color("#ffb56d")
func setup(g)->void:
	game=g;mouse_filter=Control.MOUSE_FILTER_IGNORE;set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait=SubViewport.new();portrait.own_world_3d=true;portrait.transparent_bg=true;portrait.size=Vector2i(144,144);portrait.msaa_3d=Viewport.MSAA_DISABLED;portrait.render_target_update_mode=SubViewport.UPDATE_DISABLED;add_child(portrait)
	puppet=SOURCE.instantiate();portrait.add_child(puppet)
	bones=puppet.find_children("*","Skeleton3D",true,false)[0]
	for a in puppet.find_children("*","AnimationPlayer",true,false):a.active=false
	for m in puppet.find_children("*","MeshInstance3D",true,false):m.layers=1;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#303a43");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#d8e5f5");env.environment.ambient_light_energy=.67;portrait.add_child(env)
	var lamp:=DirectionalLight3D.new();lamp.rotation_degrees=Vector3(-30,-145,0);lamp.light_energy=1.25;portrait.add_child(lamp)
	var rim:=DirectionalLight3D.new();rim.rotation_degrees=Vector3(-20,35,0);rim.light_color=Color("#b4d9ff");rim.light_energy=.75;portrait.add_child(rim)
	camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=.47;portrait.add_child(camera);camera.current=true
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
		var src:Skeleton3D=game.player.skeleton
		# Both rigs are instances of the same current asset. Copy the actual pose
		# including head/neck and torso, without copying the motor or native solver.
		for i in mini(src.get_bone_count(),bones.get_bone_count()):
			bones.set_bone_pose_position(i,src.get_bone_pose_position(i));bones.set_bone_pose_rotation(i,src.get_bone_pose_rotation(i));bones.set_bone_pose_scale(i,src.get_bone_pose_scale(i))
		if game.ragdoll>=0 and game.host.agents.has(game.ragdoll):
			var native_nodes:Array=game.host.agents[game.ragdoll].nodes
			var index:int=bones.find_bone("head")
			if native_nodes.size()>12 and index>=0:
				var relative:Basis=native_nodes[10].global_basis.orthonormalized().inverse()*native_nodes[12].global_basis.orthonormalized()
				var twist:Quaternion=Quaternion.IDENTITY.slerp(relative.get_rotation_quaternion(),.4)
				bones.set_bone_pose_rotation(index,bones.get_bone_pose_rotation(index)*twist)
		bones.force_update_all_bone_transforms()
		var head:int=bones.find_bone("head")
		if head>=0:
			var point:Vector3=bones.global_transform*bones.get_bone_global_pose(head).origin+Vector3.UP*.07
			camera.position=point+Vector3(.16,.015,.70);camera.look_at(point)
		portrait.render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()
func _draw()->void:
	if layout_rect.size.x<=0:return
	var k:=layout_rect.size.x/268.0;var p:=layout_rect.position;var c:=p+Vector2(56,55)*k
	var ink:=Color("#10151d");ink.a=.86
	var panel:=StyleBoxFlat.new();panel.bg_color=ink;panel.border_color=Color("#73828e",.62);panel.set_border_width_all(1);panel.set_corner_radius_all(roundi(12*k));panel.shadow_color=Color(0,0,0,.35);panel.shadow_size=roundi(4*k)
	draw_style_box(panel,Rect2(p+Vector2(64,15)*k,Vector2(204,85)*k))
	draw_circle(c,56*k,Color("#111922"),true,-1,true);draw_arc(c,52*k,0,TAU,48,Color("#657483"),1.5*k,true)
	var from:float=deg_to_rad(-79);var to:float=deg_to_rad(79);var fraction:=clampf(hp/200.0,0,1)
	var tint:=Color("#72e7bf").lerp(Color("#ff5c4d"),1-smoothstep(0.15,.58,fraction))
	draw_arc(c,56*k,from,to,48,Color("#42505b"),7*k,true)
	if fraction>.002:draw_arc(c,56*k,to-(to-from)*fraction,to,48,tint,7*k,true)
	if pain>0:draw_arc(c,49*k,0,TAU,48,Color(1,.26,.20,pain*.65),2*k,true)
	var font:=ThemeDB.fallback_font
	draw_string(font,p+Vector2(122,36)*k,"HEALTH",HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(11*k),Color("#bec9d3"))
	draw_string(font,p+Vector2(121,65)*k,str(roundi(hp)),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(26*k),tint)
	draw_line(p+Vector2(181,28)*k,p+Vector2(181,84)*k,Color("#657483",.55),k,true)
	var label:String="AMMO" if game.equipped=="Gun" else "EQUIPPED"
	draw_string(font,p+Vector2(191,36)*k,label,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(10*k),Color("#bec9d3"))
	if game.equipped=="Gun":
		draw_string(font,p+Vector2(190,65)*k,str(game.mag),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(24*k),Color.WHITE)
		draw_string(font,p+Vector2(190,83)*k,"/ "+str(game.reserve),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(12*k),Color("#a7b6c3"))
	else:
		draw_string(font,p+Vector2(190,62)*k,game.equipped.to_upper().left(9),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(13*k),accent)
		if game.equipped=="Physgun":draw_string(font,p+Vector2(190,80)*k,"LINKED" if game.holding() else "READY",HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(10*k),Color("#bcc9d4"))
