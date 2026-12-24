extends RefCounted
## 160 x 160 m park, kept below the existing native static-mesh bridge limits.
const NAME="Delirium Skate District"
const HALF=80
static func _box(host,p:Vector3,s:Vector3,mat:Material)->void:
	host._box_static(p,s,mat,true)
static func _bank(host,x:float,z0:float,z1:float,h0:float,h1:float,w:float,mat:Material)->void:
	var a:=Vector3(x,h0,z0);var b:=Vector3(x,h1,z1)
	var angle:float=atan2(h0-h1,z1-z0)
	var basis:=Basis(Vector3.RIGHT,angle)
	var thickness:=0.20
	_box(host,(a+b)*0.5-basis.y*thickness*0.5,Vector3(w,thickness,a.distance_to(b)),mat)
	host.scene_nodes.back().rotation.x=angle
static func _rail(host,x:float,z:float,length:float,height:float,mat:Material)->void:
	_box(host,Vector3(x,height,z),Vector3(0.13,0.13,length),mat)
	host.static_boxes.back()["node"].set_meta("skate_grind_rail",true)
	for side in [-1,1]:_box(host,Vector3(x,height*0.5,z+side*(length*0.38)),Vector3(0.12,height,0.12),mat)
static func build(host)->void:
	var concrete:Material=host._material(Color(0.52,0.54,0.57))
	var dark:Material=host._material(Color(0.27,0.30,0.34))
	var steel:Material=host._material(Color(0.64,0.68,0.72))
	var accent:Material=host._material(Color(0.43,0.48,0.54))
	# Four flush extensions surround the original 100 m floor; no duplicate interior faces.
	for e in [[Vector3(-65,-0.15,0),Vector3(30,0.30,160)],[Vector3(65,-0.15,0),Vector3(30,0.30,160)],[Vector3(0,-0.15,-65),Vector3(100,0.30,30)],[Vector3(0,-0.15,65),Vector3(100,0.30,30)]]:
		_box(host,e[0],e[1],host.floor_material)
		var floor:StaticBody3D=host.scene_nodes.back()
		floor.set_meta("skate_floor_extension",true)
		# A 160 m contact-shadow quad is both inaccurate and expensive on mobile.
		for child in floor.get_children():
			if child.is_in_group("showcase_contact_ao"):
				child.hide();child.queue_free()
	# West: 18 m wide halfpipe, smoothly increasing slope approximated by six segments per side.
	var hx:float=-39.0
	# Steep final segments meet stock handplant minimum slope; true coping
	# supplies both physical contact geometry and the edge investigator.
	var distances:Array[float]=[4.0,5.8,7.6,9.2,10.55,11.45,12.1]
	for side in [-1,1]:
		for i in range(6):
			var d0:float=distances[i];var d1:float=distances[i+1]
			var h0:float=4.4*pow(float(i)/6.0,2.0);var h1:float=4.4*pow(float(i+1)/6.0,2.0)
			if side==1:_bank(host,hx,d0,d1,h0,h1,18.0,concrete)
			else:_bank(host,hx,-d1,-d0,h1,h0,18.0,concrete)
		_box(host,Vector3(hx,4.4-0.16,side*14.1),Vector3(18,0.32,4),accent)
		_box(host,Vector3(hx,4.4,side*12.1),Vector3(18,0.10,0.10),steel)
		host.static_boxes.back()["node"].set_meta("skate_grind_rail",true)
		host.static_boxes.back()["node"].set_meta("skate_coping",true)
	# North: street plaza, stair set, ledges and rails.
	for i in range(8):
		var h:float=0.24*(i+1)
		_box(host,Vector3(0,h*0.5,-30.0-i*0.50),Vector3(9,h,0.50),concrete)
	_box(host,Vector3(0,0.96,-38),Vector3(9,1.92,12.0),concrete)
	_bank(host,0,-48,-44,0,1.92,9,concrete)
	for x in [-13.0,13.0]:
		_rail(host,x,-35,12,0.60,steel)
		_box(host,Vector3(x,0.32,-50),Vector3(2.2,0.64,9),accent)
	# East: raised funboxes with opposing banks and a central manual pad.
	for x in [32.0,53.0]:
		_bank(host,x,-17,-9,0,2.1,8,concrete)
		_box(host,Vector3(x,1.05,-5),Vector3(8,2.1,8),concrete)
		_bank(host,x,-1,7,2.1,0,8,concrete)
	_rail(host,43,15,13,0.48,steel)
	_box(host,Vector3(43,0.18,29),Vector3(8,0.36,12),accent)
	# South: long banks, step-up boxes, low manual pads and launch area.
	_bank(host,-18,27,37,0,3.0,12,concrete)
	_box(host,Vector3(-18,1.5,41),Vector3(12,3,8),concrete)
	_bank(host,-18,45,55,3.0,0,12,concrete)
	for i in range(4):
		_box(host,Vector3(6+i*7,0.16+0.10*i,43),Vector3(4,0.32+0.20*i,6),accent)
	_rail(host,17,57,14,0.72,steel)
	# Low perimeter barriers keep the native solver and Godot ragdolls on the map.
	for side in [-1,1]:
		_box(host,Vector3(side*79.5,0.6,0),Vector3(0.5,1.2,160),dark)
		_box(host,Vector3(0,0.6,side*79.5),Vector3(159,1.2,0.5),dark)
