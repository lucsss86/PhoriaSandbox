extends Control
## Original retail APT GEO triangles, RW4 textures and bitmap glyphs, drawn by Godot.
## Host binds available native trick/state data and Delirium's original HOM scoring.
## Full APT VM and exact retail score table are not exposed; the combo uses native event edges.
const BASE="res://assets/skate_hud/"
var mode
var geometry:Dictionary={}
var fonts:Dictionary={}
var textures:Dictionary={}
var tricks:Array[String]=[]
var old_trick:=""
var trick_time:=0
var old_actor:=-1
var xray_film:Texture2D
var assets_prepared:bool=false
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
func reset_session()->void:
	tricks.clear();old_trick="";trick_time=0;old_actor=-1
func prepare_assets()->void:
	if assets_prepared:return
	var g:Variant=JSON.parse_string(FileAccess.get_file_as_string(BASE+"geometry.json"))
	var f:Variant=JSON.parse_string(FileAccess.get_file_as_string(BASE+"fonts.json"))
	if g is Dictionary:geometry=g
	if f is Dictionary:fonts=f
	if ResourceLoader.exists(BASE+"xray-film.png"):xray_film=load(BASE+"xray-film.png") as Texture2D
	assets_prepared=not geometry.is_empty() and not fonts.is_empty()
func _texture(file:String)->Texture2D:
	if file.is_empty():return null
	if not textures.has(file) and ResourceLoader.exists(BASE+"textures/"+file):textures[file]=load(BASE+"textures/"+file)
	return textures.get(file) as Texture2D
func _shape(movie:String,id:int,at:Vector2,scale:Vector2=Vector2.ONE,tint:Color=Color.WHITE)->void:
	var shapes:Dictionary=geometry.get(movie,{})
	for unit in shapes.get(str(id),[]):
		var tex:Texture2D=_texture(str(unit["texture"]))
		if tex==null and not str(unit["texture"]).is_empty():continue
		var rgba:Array=unit["color"];var color:=Color(rgba[0],rgba[1],rgba[2],rgba[3])*tint
		var points:Array=unit["vertices"];var uv:Array=unit["uv"]
		for i in range(0,points.size(),3):
			var vertices:=PackedVector2Array();var uvs:=PackedVector2Array();var colors:=PackedColorArray()
			for j in range(i,i+3):
				vertices.append(at+Vector2(points[j][0],points[j][1])*scale)
				uvs.append(Vector2(uv[j][0],uv[j][1]));colors.append(color)
			draw_primitive(vertices,colors,uvs,tex)
func _width(value:String,h:float)->float:
	var f:Dictionary=fonts.get("futuraheavy",{});var gs:Dictionary=f.get("glyphs",{});var w:=0.0
	for i in range(value.length()):
		var g:Array=gs.get(str(value.unicode_at(i)),[])
		if g.size()==7:w+=float(g[6])*h*0.028
	return w
func _glyphs(value:String,p:Vector2,h:float,col:Color,font:String)->void:
	var f:Dictionary=fonts.get(font,{})
	if f.is_empty():return
	var atlas:Texture2D=_texture(str(f["atlas"]));var gs:Dictionary=f["glyphs"]
	if atlas==null:return
	var k:float=h*0.028;var x:float=p.x
	for i in range(value.length()):
		var glyph:Array=gs.get(str(value.unicode_at(i)),[])
		if glyph.size()!=7:continue
		var dest:=Rect2(x+float(glyph[4])*k,p.y+(float(f["ascent"])-float(glyph[5]))*k,float(glyph[2])*k,float(glyph[3])*k)
		if dest.size.x>0 and dest.size.y>0:draw_texture_rect_region(atlas,dest,Rect2(glyph[0],glyph[1],glyph[2],glyph[3]),col)
		x+=float(glyph[6])*k
func _text(value:String,p:Vector2,h:float,col:Color=Color.WHITE,centered:bool=false)->void:
	if centered:p.x-=_width(value,h)*0.5
	_glyphs(value,p,h,Color(0.02,0.04,0.07,col.a),"futurashadow")
	_glyphs(value,p+Vector2(1,0),h,col,"futuraheavy")
func _hom()->void:
	# Retail root mMetric0..4 are at x=112 and separated by 34 pixels;
	# mScore/Thrasher group is below them. Reposition the group above the left mobile stick.
	var meat=mode.meat
	var metrics:Array=["%.0f km/h"%(meat.speed*3.6),"%.1fm"%(meat.top-meat.low),"%.2f"%meat.air,"%.2f"%(meat.done if meat.done>=0.0 else meat.age),"%.0f°"%rad_to_deg(meat.turn)]
	var points:Array=[int(meat._graph("speed",meat.speed)),int(meat._graph("drop",meat.top-meat.low)),int(meat._graph("air",meat.air)),0,int(meat._graph("tumble",rad_to_deg(meat.turn)))]
	# Original GEO IDs for five authored icon shapes: speed, drop, air, timer, rotation.
	var ids:Array=[41,37,35,33,39]
	for i in range(5):
		var y:float=136.0-float(i)*34.0
		_shape("homscoring",28,Vector2(0,y),Vector2.ONE,Color(1,1,1,0.92))
		_shape("homscoring",int(ids[i]),Vector2(4,y-1))
		_text(str(metrics[i]),Vector2(38,y+5),18,Color(0.72,0.92,1.0))
		_text(str(points[i]),Vector2(150,y+5),18)
	# Actual score backer, glow, split THRASHER logo and score category.
	_shape("homscoring",2,Vector2(-25,169))
	_shape("homscoring",5,Vector2(-25,169))
	_shape("homscoring",18,Vector2(22,170))
	_text("HALL OF MEAT",Vector2(103,224),18,Color(0.96,0.95,0.89),true)
	_text(str(meat.score()),Vector2(103,240),48,Color(0.96,0.95,0.89),true)
	if meat.done>=0.0:_text("FINAL  •  BEST %d"%meat.best,Vector2(103,295),18,Color(0.72,0.92,1.0),true)
	if not meat.broken.is_empty():_text("%d FRACTURES"%meat.broken.size(),Vector2(103,315),18,Color(0.72,0.92,1.0),true)
	# Original injury/bonus icons. Values are the host's original retail scoring graphs.
	var extras:Array=[int(meat._graph("flips",(rad_to_deg(meat.flip)+90.0)/360.0)),int(meat._graph("spins",(rad_to_deg(meat.spin)+90.0)/360.0))]
	for i in range(extras.size()):
		if int(extras[i])<=0:continue
		var at:=Vector2(200,34.0*i)
		_shape("homscoring",47,at)
		_shape("homscoring",59 if i==0 else 63,at)
		_text(str(extras[i]),at+Vector2(38,5),18)
func _trick_display()->void:
	# Original trickdisplay2 GEO backer, Futura glyphs and actual x2/x3 textures.
	var score=mode.combo
	if score.base_points>0:
		var amount:int=score.value()
		var mult:int=int(score.multiplier())
		_shape("trickdisplay2",81,Vector2(0,-43),Vector2(1.55,1.1))
		_text(str(amount),Vector2(12,-43),32)
		if mult>1:_shape("trickdisplay2",72 if mult==2 else 68,Vector2(230,-26),Vector2.ONE*0.72)
		var first:int=maxi(0,score.entries.size()-4)
		for i in range(first,score.entries.size()):
			var e:Dictionary=score.entries[i];var y:float=float(i-first)*32.0
			_shape("trickdisplay2",81,Vector2(0,y),Vector2(1.55,1.0))
			var name_text:String=str(e["name"])
			while name_text.length()>3 and _width(name_text,18)>202:name_text=name_text.left(name_text.length()-1)
			_text(name_text,Vector2(10,y+6),18)
			var points:String=str(e["points"])
			_text(points,Vector2(260-_width(points,18),y+6),18)
		# The reconstructed 3-second line window remains open during manuals/grinds/air.
		var fill:float=score.line_fraction()
		draw_rect(Rect2(2,-7,270,3),Color(0.08,0.16,0.24,0.75))
		draw_rect(Rect2(2,-7,270*fill,3),Color(0.35,0.76,1.0,0.9))
	elif score.result_time>0.0:
		var alpha:float=clampf(score.result_time/0.5,0.0,1.0)
		var tint:=Color(1.0,0.35,0.27,alpha) if score.lost else Color(0.95,0.98,1.0,alpha)
		_shape("trickdisplay2",81,Vector2(0,-43),Vector2(1.55,1.1),Color(1,1,1,alpha))
		_text(("BAILED " if score.lost else "LINE ")+str(score.last_result),Vector2(10,-39),24,tint)
	if score.total>0:_text("TOTAL "+str(score.total),Vector2(0,133),19,Color(0.78,0.91,1.0))
func _manual_meter()->void:
	var state:String=mode.last_state.to_lower()
	var trick:String=mode.last_trick.to_lower()
	if mode.packet.size()!=206 or mode.packet[0]>0.5 or mode.packet[1]>0.5:return
	if not state.contains("manual"):return
	# Existing ABI lacks the original balance scalar. Draw the retail track and
	# a board-pitch indicator derived from the real native nose/tail positions.
	var nose:Vector3=mode._v(mode.packet,80+4*16+12)
	var tail:Vector3=mode._v(mode.packet,80+5*16+12)
	var axis:Vector3=nose-tail
	if not axis.is_finite() or axis.length()<0.01:return
	var pitch:float=clampf(axis.normalized().y,-0.5,0.5)
	_shape("manualmeter",4,Vector2.ZERO)
	_shape("manualmeter",2,Vector2(6,6))
	_shape("manualmeter",7,Vector2(6,51))
	_shape("manualmeter",16,Vector2(-2,85-pitch*130.0))
	_text("NOSE MANUAL" if "nose" in state or "nose" in trick else "MANUAL",Vector2(9,177),16,Color.WHITE,true)
func _map()->void:
	# Original minimap frame and globe texture. The room is custom, not retail Port Carverton.
	_shape("hudminimap",7,Vector2(-1063,-46))
	_shape("hudminimap",2,Vector2.ZERO)
	if not mode.host.agents.has(mode.actor):return
	var pos:Vector3=mode.host.runtime.center(mode.actor)
	var limit:float=80.0 if mode.host.stage=="Delirium Skate District" else maxf(48.0,mode.host.floor_extent*0.5)
	var pt:=Vector2(pos.x,pos.z)/limit*52.0
	pt=pt.limit_length(52.0)
	# Only the owned Homer is a map marker, never the currently inspected actor.
	draw_circle(Vector2(64,64)+pt,4.0,Color(1,0.8,0.2),true,-1,true)
func _draw()->void:
	if mode==null or not mode.active or mode.loading or not mode.host.agents.has(mode.actor):return
	if geometry.is_empty() or fonts.is_empty():return
	var mobile:bool=OS.has_feature("mobile") or mode.host.touch_seen
	var factor:float=minf(size.x/1280.0,size.y/720.0)
	var ui_scale:float=clampf(factor*(0.82 if mobile else 1.0),0.45,1.25)
	# Same original relative layout, moved out of the two-thumb touch zones.
	var left:float=155.0*factor if mobile else 53.0*factor
	var hom:bool=mode.meat.actor==mode.actor and mode.meat.enabled
	if hom and mode.meat.xray(mode.actor) and xray_film!=null:
		draw_texture_rect(xray_film,Rect2(Vector2.ZERO,size),false,Color(1,1,1,0.45))
	if hom:
		draw_set_transform(Vector2(left,75.0*factor if mobile else maxf(60.0,size.y-365.0*ui_scale)),0.0,Vector2.ONE*ui_scale)
		_hom()
	else:
		draw_set_transform(Vector2(left,90.0*factor if mobile else maxf(70.0,size.y-190.0*ui_scale)),0.0,Vector2.ONE*ui_scale)
		_trick_display()
		draw_set_transform(Vector2(size.x*0.76,size.y*0.33),0.0,Vector2.ONE*ui_scale)
		_manual_meter()
	draw_set_transform(Vector2(size.x*0.62,48.0*factor),0.0,Vector2.ONE*ui_scale*0.80)
	_map()
	draw_set_transform(Vector2.ZERO)
