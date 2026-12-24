extends RefCounted
## Built entirely from native collision geometry; no second skate solver.
const NAME="Radical Skate Park XL"
const Park=preload("res://scripts/skate_park.gd")
static func box(host,p:Vector3,s:Vector3,m:Material)->void:
	Park._box(host,p,s,m)
static func bank(host,x:float,z0:float,z1:float,h0:float,h1:float,w:float,m:Material)->void:
	if z0<=z1:Park._bank(host,x,z0,z1,h0,h1,w,m)
	else:Park._bank(host,x,z1,z0,h1,h0,w,m)
static func vert(host,x:float,z:float,w:float,r:float,flat:float,m:Material,steel:Material,deck:Material)->void:
	# Circular quarterpipe profile, with a flat bottom and coping.
	for side in [-1.0,1.0]:
		for i in range(10):
			var a:float=float(i)*PI/20.0;var b:float=float(i+1)*PI/20.0
			var za:float=z+side*(flat+r*sin(a));var zb:float=z+side*(flat+r*sin(b))
			var ha:float=r*(1.0-cos(a));var hb:float=r*(1.0-cos(b))
			# Last segment is near vertical, not perfectly vertical, for a valid ramp surface.
			bank(host,x,za,zb,ha,hb,w,m)
		box(host,Vector3(x,r-.2,z+side*(flat+r+2.0)),Vector3(w,.4,4),deck)
		box(host,Vector3(x,r,z+side*(flat+r)),Vector3(w,.12,.12),steel)
		host.static_boxes.back().node.set_meta("skate_grind_rail",true)
		host.static_boxes.back().node.set_meta("skate_coping",true)
static func park_sign(host,p:Vector3,t:String)->void:
	# Attach to static map geometry so changing maps frees the label as well.
	var parent:Node3D=host.scene_nodes.back()
	var l:=Label3D.new();l.text=t;l.font_size=80;l.pixel_size=.027;l.outline_size=8;l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l);l.global_position=p
static func build(host)->void:
	var concrete:Material=host._material(Color(.52,.54,.53));var teal:Material=host._material(Color(.13,.39,.44));var orange:Material=host._material(Color(.91,.40,.14));var steel:Material=host._material(Color(.64,.72,.76));var asphalt:Material=host._material(Color(.27,.30,.32))
	# Mega line: deck at 16m, drop, launch, 7m gap, broad landing, runout.
	box(host,Vector3(-46,15.7,78),Vector3(20,.6,18),teal)
	bank(host,-46,69,26,16,0,20,concrete)
	bank(host,-46,26,6,0,5,20,concrete)
	bank(host,-46,6,0,5,7,20,orange)
	bank(host,-46,-7,-23,7,3,22,concrete)
	bank(host,-46,-23,-42,3,0,22,concrete)
	bank(host,-46,-62,-82,0,9,22,teal)
	box(host,Vector3(-46,8.75,-87),Vector3(22,.5,10),teal)
	park_sign(host,Vector3(-46,19,78),"MEGA DROP / 16M")
	# Side access climbs to the start deck without intersecting the main line.
	bank(host,-72,20,69,0,16,9,concrete)
	box(host,Vector3(-59,15.75,73),Vector3(18,.5,9),teal)
	for z in [71.0,83.0]:
		for x in [-54.0,-38.0]:box(host,Vector3(x,7.5,z),Vector3(1.1,15,1.1),asphalt)
	# 8m vert superpipe and a smaller progression pipe.
	vert(host,30,-44,28,8,7,concrete,steel,teal)
	park_sign(host,Vector3(30,10,-44),"SUPERPIPE / 8M")
	vert(host,69,-44,18,4,4,concrete,steel,orange)
	# Technical plaza: twelve stairs with parallel down rail, banks and ledges.
	for i in range(12):
		var h:float=.22*(i+1)
		box(host,Vector3(35,h*.5,12+i*.5),Vector3(12,h,.5),concrete)
	box(host,Vector3(35,1.32,24),Vector3(12,2.64,12),teal)
	bank(host,35,30,42,2.64,0,12,concrete)
	bank(host,41,11.75,18,0.65,3.25,.14,steel)
	host.static_boxes.back().node.set_meta("skate_grind_rail",true)
	for x in [17.0,54.0,74.0]:
		Park._rail(host,x,50,14,.75,steel)
		box(host,Vector3(x,.24,68),Vector3(4,.48,9),teal)
	park_sign(host,Vector3(35,5,24),"TECHNICAL PLAZA")
	# Rhythm line: rollers and transfer banks in series.
	for i in range(4):
		var z:float=32.0+i*13.0;var h:float=1.5+i*.45
		bank(host,-6,z,z+5,0,h,11,concrete)
		bank(host,-6,z+5,z+10,h,0,11,concrete)
	park_sign(host,Vector3(-6,5,54),"RHYTHM LINE")
	# Long ground-level skateable ledges and rails.
	for x in [-9.0,8.0]:
		Park._rail(host,x,-18,16,.55,steel)
		box(host,Vector3(x,.4,-43),Vector3(2.4,.8,12),orange)
	for side in [-1.0,1.0]:
		box(host,Vector3(side*99.5,.5,0),Vector3(.5,1,200),asphalt)
		box(host,Vector3(0,.5,side*99.5),Vector3(199,1,.5),asphalt)
static func city_district(city)->void:
	var h=city.host;var concrete:Material=city.mat(Color(.52,.54,.53));var teal:Material=city.mat(Color(.14,.42,.45));var steel:Material=city.mat(Color(.65,.70,.73))
	city.visual(Vector3(160,.03,80),Vector3(62,.06,62),Color(.34,.37,.39))
	vert(h,149,80,19,4.5,4,concrete,steel,teal)
	bank(h,173,59,70,0,2.6,10,concrete)
	box(h,Vector3(173,1.3,74),Vector3(10,2.6,8),teal)
	bank(h,173,78,89,2.6,0,10,concrete)
	Park._rail(h,175,95,12,.6,steel)
	city.sign_at(Vector3(160,4,52),"RADICAL SKATE DISTRICT")
	city.destinations.append(Vector3(160,0,54))
