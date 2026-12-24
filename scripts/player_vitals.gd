extends Control
## Player-only vitals and death presentation. No native physics is replaced.
var host
var death_active:=false
var actor:=-1
var displayed:=200.0
var previous:=200.0
var pain:=0.0
var elapsed:=0.0
var anim_age:=0.0
const RESPAWN_TIME:=2.05
const DEATH_LINES:PackedStringArray=[
	"Next time don't forget the health bar, stupid ragdoll!",
	"You know... getting shot hurts you.",
	"Gravity says hi.",
	"Well, that was a choice.",
	"Congratulations. You found the floor.",
	"Your bones would like a word.",
	"Maybe try dodging next time?",
	"That's one way to stop moving.",
	"Physics: 1. Homer: 0.",
	"The floor wasn't going anywhere.",
	"Skill issue? Physics issue? Both?",
	"Turns out you're not invincible.",
	"Nice landing. Terrible survival strategy.",
	"Your health bar tried to warn you.",
	"Ragdoll mode: slightly too permanent.",
	"Maybe don't do that again."
]
var death_rng:=RandomNumberGenerator.new()
var death_line:=""
var last_death_line:=-1
func _choose_death_line()->void:
	var pick:=death_rng.randi_range(0,DEATH_LINES.size()-1)
	if pick==last_death_line:pick=(pick+death_rng.randi_range(1,DEATH_LINES.size()-1))%DEATH_LINES.size()
	last_death_line=pick;death_line=DEATH_LINES[pick]
var respawn_button:Button
var lan_button:Button
var head:Texture2D
var skull:Texture2D
var film:Texture2D
var expression_textures:Dictionary={}
var font:Font=ThemeDB.fallback_font
func setup(studio)->void:
	host=studio
	death_rng.randomize()
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	head=preload("res://assets/ui/vitals/homer-neutral.png")
	skull=preload("res://assets/ui/vitals/homer-skull.png")
	film=preload("res://assets/skate_hud/xray-film.png")
	for mood in ["neutral","hurt","scared","weak","blink","dead"]:
		expression_textures[mood]=load("res://assets/ui/vitals/homer-"+mood+".png")
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	respawn_button=Button.new();respawn_button.text="RESPAWN";respawn_button.focus_mode=Control.FOCUS_NONE;respawn_button.custom_minimum_size=Vector2(200,48)
	var style:=StyleBoxFlat.new();style.bg_color=Color(0.91,0.94,0.97);style.set_corner_radius_all(12);style.border_color=Color(0.37,0.55,0.66);style.set_border_width_all(2)
	respawn_button.add_theme_stylebox_override("normal",style);respawn_button.add_theme_color_override("font_color",Color(0.1,0.17,0.24));respawn_button.add_theme_font_size_override("font_size",22)
	add_child(respawn_button);respawn_button.pressed.connect(_respawn);respawn_button.hide()
	lan_button=Button.new();lan_button.text="LAN • Menu";lan_button.focus_mode=Control.FOCUS_NONE;add_child(lan_button);lan_button.hide()
	lan_button.pressed.connect(func():
		host._open_main_menu()
		if host.frontend_active:host.frontend._switch_tab("Servers"))
func _respawn()->void:
	if not death_active:return
	if host.lan!=null and host.lan.is_client():host.lan.ask_respawn();return
	if host.sandbox==null:return
	var id:int=host.sandbox.hero
	if host.agents.has(id):host.selected=id;host._remove_homer()
	host._adopt_player();host.running=true;host._update_layout();actor=-1;death_active=false;respawn_button.hide();mouse_filter=Control.MOUSE_FILTER_IGNORE
func _process(dt:float)->void:
	if host==null or not is_instance_valid(respawn_button):return
	if not host.frontend_active and host.session_mode==4 and host.lan!=null and host.lan.skate_room:
		actor=-1;death_active=false;respawn_button.hide();show();mouse_filter=Control.MOUSE_FILTER_IGNORE
		lan_button.show();lan_button.size=Vector2(135,34);lan_button.position=Vector2(maxf(0.0,size.x-145),maxf(64.0,size.y*0.12));queue_redraw();return
	if host.frontend_active or host.session_mode!=5 or host.sandbox==null:
		hide();respawn_button.hide();lan_button.hide();return
	var id:int=host.sandbox.hero
	if not host.agents.has(id):
		actor=-1;death_active=false;respawn_button.hide();lan_button.hide();mouse_filter=Control.MOUSE_FILTER_IGNORE;hide();return
	if actor!=id:
		actor=id;displayed=float(host.agents[id]["health"]);previous=displayed;pain=0.0;death_active=false;anim_age=0.0
	var hp:float=clampf(float(host.agents[id]["health"]),0.0,200.0)
	if hp<previous:pain=maxf(pain,clampf((previous-hp)/24.0,0.42,1.0))
	previous=hp;elapsed+=dt;pain=maxf(0.0,pain-dt*0.62)
	displayed=lerpf(displayed,hp,1.0-exp(-dt*7.0))
	if hp<=0.0 and not death_active:
		death_active=true;anim_age=0.0;_choose_death_line()
		host._cancel_physical_controls();host.touch_stick=Vector2.ZERO;host.stick=Vector2.ZERO
		if host._expanded_spawn_active():host.catalog._return_to_world()
	elif hp>0.0 and death_active:death_active=false;anim_age=0.0
	if death_active:anim_age+=dt
	visible=death_active or (not host.ui_hidden and not host._expanded_spawn_active())
	lan_button.visible=host.lan!=null and host.lan.role!="offline"
	lan_button.size=Vector2(135,34);lan_button.position=Vector2(maxf(0.0,size.x-145),maxf(64.0,size.y*0.12))
	mouse_filter=Control.MOUSE_FILTER_STOP if death_active else Control.MOUSE_FILTER_IGNORE
	respawn_button.visible=death_active and anim_age>=RESPAWN_TIME
	respawn_button.size=Vector2(210,52);respawn_button.position=Vector2((size.x-respawn_button.size.x)*0.5,size.y*0.79)
	queue_redraw()
func _head_state()->String:
	if death_active:return "dead"
	if pain>0.14:return "hurt"
	if previous<40:return "weak"
	if host.runtime.is_fallen(actor) or host.runtime.velocity(actor).y < -3.2:return "scared"
	if fposmod(elapsed,4.2)<0.12:return "blink"
	return "neutral"
func _panel(rect:Rect2,color:Color,radius:int)->void:
	var b:=StyleBoxFlat.new();b.bg_color=color;b.set_corner_radius_all(radius);draw_style_box(b,rect)
func _draw()->void:
	if host==null or not host.agents.has(actor):return
	var meat=host.sandbox_meat
	if meat!=null and meat.xray(actor):draw_texture_rect(film,Rect2(Vector2.ZERO,size),false,Color(1,1,1,clampf(meat.xray_time/0.3,0,1)*0.5))
	if death_active:
		_draw_death()
		return
	if not visible:return
	# Bottom centre sits between the two mobile thumb zones and above the toolbar.
	var k:float=clampf(size.y/720.0,0.72,1.35)
	var width:float=292*k;var height:float=70*k
	var bottom:float=138.0*k if not (OS.has_feature("mobile") or host.touch_seen) else 58.0*k
	var origin:=Vector2((size.x-width)*0.5,size.y-bottom-height)
	_panel(Rect2(origin,Vector2(width,height)),Color(0.07,0.12,0.18,0.78),16)
	var tex:Texture2D=expression_textures.get(_head_state(),head)
	draw_texture_rect(tex,Rect2(origin+Vector2(8,7)*k,Vector2(56,56)*k),false)
	var start:=origin+Vector2(74,12)*k
	draw_string(font,start+Vector2(0,14)*k,"HOMER",HORIZONTAL_ALIGNMENT_LEFT,-1,int(14*k),Color(0.87,0.93,0.98))
	draw_string(font,start+Vector2(142,14)*k,"%d / 200"%int(previous),HORIZONTAL_ALIGNMENT_RIGHT,62*k,int(13*k),Color.WHITE)
	var bar:=Rect2(start+Vector2(0,25)*k,Vector2(204,18)*k)
	_panel(bar,Color(0.29,0.36,0.42,0.9),7)
	if displayed>0.1:_panel(Rect2(bar.position,Vector2(bar.size.x*displayed/200.0,bar.size.y)),Color(0.94,0.42,0.32,0.9),7)
	if previous>0.1:_panel(Rect2(bar.position,Vector2(bar.size.x*previous/200.0,bar.size.y)),Color(0.28,0.82,0.57).lerp(Color(0.94,0.27,0.21),1.0-previous/200.0),7)

## Draw the original supplied sprites, not a generated substitute. The split
## uses source texture regions; all effects are local CanvasItem drawing.
func _draw_death()->void:
	var t:=anim_age
	var fade:=smoothstep(0.0,0.42,t)
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.035,0.052,0.078,fade*0.91))
	var k:=clampf(minf(size.x/1280.0,size.y/720.0),0.45,1.5)
	var centre:=Vector2(size.x*0.5,size.y*0.36).round()
	var icon_size:=192.0*k
	var impact:=0.50
	var break_at:=0.90
	var land:=clampf(t/impact,0.0,1.0)
	var after:=maxf(0.0,t-impact)
	var bounce:=sin(after*23.0)*exp(-after*8.0)*20.0*k
	var drop_y:=lerpf(-icon_size,centre.y,land*land)-bounce
	var squash:=exp(-after*13.0)*sin(after*25.0)*0.15 if t>=impact else 0.0
	var flash:=maxf(0.0,1.0-after/0.15) if t>=impact else 0.0
	# A short, restrained impact pulse, not a repeated screen flash.
	if flash>0.0:draw_circle(centre,icon_size*(0.55+after*2.6),Color(0.75,0.85,0.95,flash*0.23),false,maxf(1.0,3.0*k),false)
	var dead:Texture2D=expression_textures["dead"]
	if t<break_at:
		var wobble:=sin(after*31.0)*exp(-after*7.0)*0.12 if t>=impact else -0.20*(1.0-land)
		draw_set_transform(Vector2(centre.x,drop_y).round(),wobble,Vector2(1.0+squash,1.0-squash))
		draw_texture_rect(dead,Rect2(-Vector2.ONE*icon_size*0.5,Vector2.ONE*icon_size),false)
		# Angular crack opens just before the shell separates.
		var crack:=smoothstep(0.68,break_at,t)
		if crack>0.0:
			var points:=PackedVector2Array([Vector2(-0.02,-0.41),Vector2(0.04,-0.23),Vector2(-0.045,-0.08),Vector2(0.025,0.09),Vector2(-0.035,0.23),Vector2(0.01,0.42)])
			for i in range(1,points.size()):
				var amount:=clampf(crack*float(points.size()-1)-float(i-1),0.0,1.0)
				if amount>0.0:draw_line(points[i-1]*icon_size,points[i-1].lerp(points[i],amount)*icon_size,Color(0.09,0.10,0.12),maxf(2.0,4.0*k),false)
	else:
		var age:=t-break_at
		var reveal:=smoothstep(0.0,0.28,age)
		var pop:=1.0+0.18*sin(age*12.0)*exp(-age*4.8)
		var reveal_size:=icon_size*pop
		draw_set_transform(Vector2(centre.x,centre.y-7.0*k*sin(age*10.0)*exp(-age*4.0)).round())
		draw_texture_rect(skull,Rect2(-Vector2.ONE*reveal_size*0.5,Vector2.ONE*reveal_size),false,Color(1,1,1,reveal))
		var halves_fade:=1.0-smoothstep(0.58,0.92,age)
		if halves_fade>0.0:
			for i in range(2):
				var side:float=-1.0 if i==0 else 1.0
				var half_size:=Vector2(icon_size*0.5,icon_size)
				var pos:=centre+Vector2(side*(icon_size*0.25+age*icon_size*1.2),icon_size*(-0.30*age+1.8*age*age))
				draw_set_transform(pos.round(),side*age*1.65)
				draw_texture_rect_region(dead,Rect2(-half_size*0.5,half_size),Rect2(Vector2(dead.get_width()*0.5*i,0),Vector2(dead.get_width()*0.5,dead.get_height())),Color(1,1,1,halves_fade))
		draw_set_transform(Vector2.ZERO)
		# Pixel-like chips use a fixed pattern; no per-frame random jitter.
		var chip_alpha:=1.0-smoothstep(0.38,0.80,age)
		if chip_alpha>0.0:
			for i in range(12):
				var side:float=-1.0 if i%2==0 else 1.0
				var v:=Vector2(side*(85.0+float(i%5)*31.0),-75.0-float(i%4)*42.0)*k
				var pos:Vector2=(centre+v*age+Vector2(0,370.0*k*age*age)).round()
				var chip_size:=float(4+i%3*3)*k
				draw_rect(Rect2(pos,Vector2.ONE*chip_size),Color(0.65,0.66,0.69,chip_alpha))
	draw_set_transform(Vector2.ZERO)
	var title_alpha:=smoothstep(1.04,1.42,t)
	var title_y:=size.y*0.60+(1.0-title_alpha)*14.0*k
	draw_string(font,Vector2(0,title_y),"You Ragdolled..",HORIZONTAL_ALIGNMENT_CENTER,size.x,int(56*k),Color(0.97,0.98,1,title_alpha))
	var line_alpha:=smoothstep(1.45,1.92,t)
	var line_size:=maxi(12,int(24*k))
	while line_size>10 and font.get_string_size(death_line,HORIZONTAL_ALIGNMENT_LEFT,-1,line_size).x>size.x*0.88:line_size-=1
	draw_string(font,Vector2(0,size.y*0.68),death_line,HORIZONTAL_ALIGNMENT_CENTER,size.x,line_size,Color(0.75,0.84,0.91,line_alpha))
