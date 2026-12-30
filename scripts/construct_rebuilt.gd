extends RefCounted
# Delirium's own Construct-style level, not an imported Source map.
# All walkable structural solids use the existing native static triangle bridge.
var h
var mats:Dictionary={}
func _init(host)->void:
	h=host
func material(name:String,scale:float=1.0)->StandardMaterial3D:
	if mats.has(name):return mats[name]
	var m:=StandardMaterial3D.new();m.albedo_texture=load("res://assets/construct/"+name+".png");m.roughness=0.96;m.metallic_specular=0.06
	m.uv1_triplanar=true;m.uv1_world_triplanar=true;m.uv1_scale=Vector3.ONE*scale;m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mats[name]=m;return m
func solid(x:float,y:float,z:float,sx:float,sy:float,sz:float,mat:Material)->Node3D:
	h._box_static(Vector3(x,y,z),Vector3(sx,sy,sz),mat,true)
	var node:Node3D=h.scene_nodes.back()
	# Architectural surfaces do not need a giant per-box blob shadow.
	for c in node.get_children():
		if c.is_in_group("showcase_contact_ao"):c.hide();c.queue_free()
	return node
func surface(x:float,y:float,z:float,sx:float,sz:float,mat:Material)->void:
	var mi:=MeshInstance3D.new();var mesh:=PlaneMesh.new();mesh.size=Vector2(sx,sz);mi.mesh=mesh;mi.material_override=mat;mi.position=Vector3(x,y,z);mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;h.add_child(mi);h.scene_nodes.append(mi)
func decor(p:Vector3,s:Vector3,mat:Material)->void:
	var mi:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=s;mi.mesh=mesh;mi.material_override=mat;mi.position=p;mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;h.add_child(mi);h.scene_nodes.append(mi)
# Solid terrain wedge: real sloped surface and solid sides, not a floating ramp.
func wedge(a:Vector3,b:Vector3,width:float,mat:Material)->void:
	var dir:=Vector3(b.x-a.x,0,b.z-a.z).normalized();var right:=Vector3.UP.cross(dir)*width*0.5
	var origin:=Vector3((a.x+b.x)*0.5,0,(a.z+b.z)*0.5)
	var aa:=a-origin;var bb:=b-origin
	var ab:=Vector3(aa.x,-0.15,aa.z);var cb:=Vector3(bb.x,-0.15,bb.z)
	var pts:=PackedVector3Array([ab-right,ab+right,aa+right,aa-right,cb-right,cb+right,bb+right,bb-right])
	var ids:Array=[0,2,1,0,3,2,4,5,6,4,6,7,0,1,5,0,5,4,3,7,6,3,6,2,0,4,7,0,7,3,1,2,6,1,6,5]
	var body:=StaticBody3D.new();body.position=origin;h.add_child(body)
	var col:=CollisionShape3D.new();var shape:=ConvexPolygonShape3D.new();shape.points=pts;col.shape=shape;body.add_child(col)
	var mesh:=SurfaceTool.new();mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris:=PackedVector3Array()
	for i in range(0,ids.size(),3):
		for k in [ids[i],ids[i+1],ids[i+2]]:tris.append(pts[k])
		for k in [ids[i],ids[i+2],ids[i+1]]:mesh.add_vertex(pts[k])
	mesh.generate_normals();var mi:=MeshInstance3D.new();mi.mesh=mesh.commit();mi.material_override=mat;body.add_child(mi)
	var half:=Vector3(absf(b.x-a.x)+absf(right.x)*2,maxf(a.y,b.y)+0.15,absf(b.z-a.z)+absf(right.z)*2)*0.5
	body.set_meta("half",half);h.static_boxes.append({"node":body,"half":half,"native_triangles":tris});h.scene_nodes.append(body)
func bank(x:float,z0:float,z1:float,y0:float,y1:float,width:float,mat:Material)->void:
	wedge(Vector3(x,y0,z0),Vector3(x,y1,z1),width,mat)
func bank_x(z:float,x0:float,x1:float,y0:float,y1:float,width:float,mat:Material)->void:
	wedge(Vector3(x0,y0,z),Vector3(x1,y1,z),width,mat)
func wall_x(x0:float,x1:float,z:float,base:float,height:float,mat:Material)->void:
	solid((x0+x1)*0.5,base+height*0.5,z,x1-x0,height,0.40,mat)
func wall_z(z0:float,z1:float,x:float,base:float,height:float,mat:Material)->void:
	solid(x,base+height*0.5,(z0+z1)*0.5,0.40,height,z1-z0,mat)
func slab(x0:float,x1:float,z0:float,z1:float,top:float,mat:Material,thick:float=0.35)->void:
	solid((x0+x1)*0.5,top-thick*0.5,(z0+z1)*0.5,x1-x0,thick,z1-z0,mat)
func stairs(x:float,z0:float,z1:float,y0:float,y1:float,w:float,mat:Material)->void:
	var n:int=ceili(absf(y1-y0)/0.20);var dz:float=(z1-z0)/n
	for i in range(n):
		var top:float=lerpf(y0,y1,float(i+1)/n);solid(x,top-0.16,z0+dz*(i+0.5),w,0.32,absf(dz)+0.01,mat)
func label_at(text:String,p:Vector3,rot:float)->void:
	var l:=Label3D.new();l.text=text;l.font_size=48;l.pixel_size=0.012;l.modulate=Color(0.84,0.84,0.76);l.outline_size=0;l.position=p;l.rotation_degrees.y=rot;h.add_child(l);h.scene_nodes.append(l)
func build()->void:
	var grass:=material("grass",0.8);var con:=material("concrete",0.42);var brick:=material("brick",1.10);var asphalt:=material("asphalt",0.33);var plaster:=material("plaster",0.5);var dark:=material("dark",0.4)
	var steel:Material=h._material(Color(0.23,0.28,0.29));var trim:Material=h._material(Color(0.57,0.58,0.53));var white:Material=h._material(Color(0.90,0.90,0.87))
	dark.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var lum:=StandardMaterial3D.new();lum.albedo_color=Color(0.93,0.97,1);lum.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	# Central open lawn and connected paths, not a gridded floor.
	surface(0,0.015,0,120,120,grass)
	surface(0,0.025,30,34,29,con)
	surface(0,0.025,-17,44,8,con)
	surface(20,0.025,4,6,46,con)
	surface(-19,0.025,5,6,45,con)
	# Enclosing walls give the playable space an actual boundary.
	wall_x(-54,54,-47,0,4.5,brick);wall_x(-54,54,47,0,3.5,brick)
	wall_z(-47,47,-54,0,4.5,brick);wall_z(-47,47,54,0,4.5,brick)
	for z in [-47.0,47.0]:solid(0,4.55 if z<0 else 3.55,z,108,0.14,0.7,con)
	for x in [-54.0,54.0]:solid(x,4.55,0,0.7,0.14,94,con)
	# North hangar: real high interior, broad opening, side access, rear workshop.
	slab(-17,18,-44,-20,0.06,asphalt,0.10)
	wall_x(-17,18,-44,0,7.0,brick);wall_z(-44,-20,-17,0,7,brick)
	wall_z(-44,-28,18,0,7,brick);wall_z(-24,-20,18,0,7,brick);wall_z(-28,-24,18,3.0,4,brick)
	wall_x(-17,-11,-20,0,7,brick);wall_x(11,18,-20,0,7,brick);wall_x(-11,11,-20,4.6,2.4,brick)
	slab(-17.5,18.5,-44.5,-19.5,7.35,con)
	solid(0,4.75,-19.75,22.5,0.4,0.7,con);solid(0,6.9,-19.65,35,0.3,0.7,con)
	for x in [-12.0,12.0]:
		for z in [-40.0,-30.0]:solid(x,3.4,z,0.5,6.8,0.6,con)
	for z in [-38.0,-28.0]:
		decor(Vector3(0,7.0,z),Vector3(35,0.32,0.30),steel)
		for x in [-8.0,8.0]:decor(Vector3(x,6.8,z),Vector3(3,0.08,0.2),lum)
	label_at("HANGAR",Vector3(0,5.7,-19.48),0)
	# Rear service mezzanine, with real stair access and a balcony over the hall.
	slab(-16.7,16.7,-43.7,-36,3.25,con)
	stairs(-13.4,-24,-36,0.06,3.25,2.8,con)
	for x in [-7.0,0.0,7.0,15.0]:solid(x,1.45,-36.3,0.35,2.9,0.4,con)
	solid(2,3.72,-36.15,28.5,0.08,0.10,steel)
	for x in range(-12,17,4):solid(x,3.48,-36.15,0.08,0.48,0.08,steel)
	# A roofed service passage joins hangar and east building, with no dead-end wall.
	wall_x(18,29,-28.2,0,3.15,brick);wall_x(18,29,-23.8,0,3.15,brick)
	slab(18,29,-28.4,-23.6,3.45,con);surface(23.5,0.04,-26,10.8,4.2,con)
	decor(Vector3(23.5,3.03,-26),Vector3(2.6,0.1,0.18),lum)
	# West raised grass terrace / bunker; traversable corridor and three actual rooms.
	var bx0:float=-50;var bx1:float=-24;var bz0:float=-33;var bz1:float=9
	slab(bx0,bx1,bz0,bz1,4.7,con,0.5);surface(-37,4.715,-12,26,42,grass)
	wall_z(bz0,bz1,bx0,0,4.2,con);wall_x(bx0,bx1,bz0,0,4.2,con);wall_x(bx0,bx1,bz1,0,4.2,con)
	# Open entry at z=1..5. Elevated lawn rises to roof from adjacent field.
	wall_z(bz0,1,bx1,0,4.2,con);wall_z(5,bz1,bx1,0,4.2,con);wall_z(1,5,bx1,2.8,1.4,con)
	bank_x(-13,-24,-14,4.7,0.02,18,grass)
	# Solid retaining cheeks support the terrain, without blocking tunnel access.
	wall_x(-50,-24,9.3,0,4.7,con);slab(-50,-24,9,11,4.7,con)
	# Corridor runs along east side; rooms enter from the corridor.
	wall_z(-33,-27,-31,0,4.2,con);wall_z(-23,-15,-31,0,4.2,con);wall_z(-11,-3,-31,0,4.2,con);wall_z(1,9,-31,0,4.2,con)
	for z in [-25.0,-13.0,-1.0]:wall_z(z-2,z+2,-31,2.7,1.5,con)
	wall_x(-50,-31,-19,0,4.2,con);wall_x(-50,-31,-7,0,4.2,con)
	surface(-27.5,0.04,-12,6.6,41.6,con)
	surface(-24,0.041,3,1.2,4,con)
	for z in [-25.0,-13.0,-1.0]:surface(-31,0.042,z,1.2,4,con)
	# A short light baffle inside the dim room, leaving a 6 m route around it.
	wall_x(-49.5,-37,-24,0,4.1,dark)
	# Wall/floor finish panels (inside only); dim test chamber, white room, gallery.
	for area in [[-33.0,-19.0,dark],[-19.0,-7.0,white],[-7.0,9.0,plaster]]:
		var za:float=area[0];var zb:float=area[1];var m:Material=area[2]
		surface(-40.5,0.035,(za+zb)*0.5,18.8,zb-za-0.4,m)
		decor(Vector3(-49.77,2.1,(za+zb)*0.5),Vector3(0.035,4.15,zb-za-0.45),m)
		var door_z:float=(za+zb)*0.5+1.0 if za==-33.0 else ((za+zb)*0.5 if za==-19.0 else -1.0)
		if za==-33.0:door_z=-25.0
		for r in [[za+0.25,door_z-2.0],[door_z+2.0,zb-0.25]]:
			if r[1]>r[0]:decor(Vector3(-31.23,2.1,(r[0]+r[1])*0.5),Vector3(0.035,4.15,r[1]-r[0]),m)
		for z in [za+0.23,zb-0.23]:decor(Vector3(-40.5,2.1,z),Vector3(18.8,4.15,0.035),m)
		decor(Vector3(-40.5,4.17,(za+zb)*0.5),Vector3(18.8,0.035,zb-za-0.45),m)
		if m!=dark:
			for z in [za+3,zb-3]:decor(Vector3(-40.5,4.10,z),Vector3(4.5,0.10,0.18),lum)
	for z in [-27.0,-19.0,-11.0,-3.0,5.0]:decor(Vector3(-27.5,4.10,z),Vector3(2.4,0.10,0.18),lum)
	label_at("TEST LABS",Vector3(-23.76,3.35,3),90)
	# South end of the hill: physical exterior ramp and lookout connection.
	bank(-37,11,24,4.7,0.02,12,grass)
	# East brick block: multi-level open facade, window openings, real stairs and roof.
	var ex0:float=29;var ex1:float=49;var ez0:float=-40;var ez1:float=-9
	surface(39,0.04,-24.5,20,31,con)
	wall_x(ex0,ex1,ez0,0,13.2,brick);wall_z(ez0,ez1,ex1,0,13.2,brick)
	for level in range(3):
		var y:float=level*4.3
		# Floor split around the rear staircase, with a connected landing.
		if level>0:
			slab(ex0,ex1,ez0,-29,y,con);slab(ex0,41,-29,ez1,y,con);slab(45,ex1,-29,ez1,y,con)
		for z in [-38.5,-30.5,-22.5,-14.5]:solid(ex0,y+2.15,z,0.50,4.3,1.0,brick)
		wall_z(ez0,ez1,ex0,y+3.45,0.85,brick)
		if level>0:
			wall_z(ez0,ez1,ex0,y,1.25,brick)
			for z in [-35.0,-27.0,-19.0,-11.0]:solid(ex0,y+2.35,z,0.40,2.3,2.0,brick)
			for z in [-34.0,-26.0,-18.0]:decor(Vector3(ex0-0.25,y+1.26,z),Vector3(0.35,0.12,5.6),trim)
		for x in [30.0,37.0,48.0]:solid(x,y+2.15,ez1,1.0,4.3,0.45,brick)
		wall_x(ex0,ex1,ez1,y+3.45,0.85,brick)
		if level>0:
			wall_x(ex0,ex1,ez1,y,1.25,brick)
			for x in [33.5,42.5]:solid(x,y+2.35,ez1,2.2,2.3,0.45,brick)
		stairs(43,-10,-28,y,y+4.3,3.4,con)
		# Return to the next flight along the east-side walkway.
		if level<2:slab(41,45,-29,-27,y+4.3,con)
	# Roof slab leaves the stair opening, with accessible landing.
	slab(ex0,ex1,ez0,-29,12.9,con);slab(ex0,41,-29,ez1,12.9,con);slab(45,ex1,-29,ez1,12.9,con);slab(41,45,-29,-27,12.9,con)
	wall_x(ex0,ex1,ez0,12.9,0.8,con);wall_x(ex0,ex1,ez1,12.9,0.8,con);wall_z(ez0,ez1,ex0,12.9,0.8,con);wall_z(ez0,ez1,ex1,12.9,0.8,con)
	# Waterfront: basin floor at y=0, banks at y=2.4, visual water at y=1.55.
	# Native SDK's default ground is retained as the real basin bottom.
	var water:=StandardMaterial3D.new();water.albedo_color=Color(0.18,0.42,0.48,0.63);water.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;water.roughness=0.28;water.metallic_specular=0.35
	surface(37,0.04,24,20,23,con)
	surface(37,1.55,24,20,23,water)
	if h.stage=="Morning Vale":
		var lake=h.scene_nodes.back()
		var vale=preload("res://scripts/morning_vale.gd").new()
		h.add_child(vale);h.scene_nodes.append(vale);vale.setup(h,lake,self)
	for x in [25.0,49.0]:solid(x,1.2,24,4,2.4,31,con)
	for z in [10.5,37.5]:solid(37,1.2,z,20,2.4,4,con)
	surface(25,0.035,-3,4,10,con)
	bank(25,-2,9,0.02,2.4,4,con);bank(49,39,46,2.4,0.02,4,con)
	# Broad steps down into the basin itself.
	stairs(37,12.5,18.5,2.4,0.2,4,con)
	# Near entry plaza: substantial gatehouse facades and covered passage.
	slab(-17,17,37,44,4.0,con)
	for x in [-15.0,-7.0,7.0,15.0]:solid(x,1.85,42,0.65,3.7,0.75,brick)
	wall_x(-17,-7,44,0,3.7,brick);wall_x(7,17,44,0,3.7,brick)
	label_at("DELIRIUM  /  CONSTRUCT",Vector3(0,3.72,36.77),180)
	# Distant city silhouettes outside the enclosure, purely visual (no solver cost).
	surface(0,-0.16,0,310,310,asphalt)
	# Visible exterior streets and city blocks establish a grounded horizon.
	surface(0,-0.12,-57,140,8,con);surface(59,-0.12,0,5,126,con)
	var skyline:Material=material("skyline",0.28);var skyline2:StandardMaterial3D=skyline.duplicate();skyline2.albedo_color=Color(0.77,0.82,0.85)
	for i in range(9):
		var height:float=8.0+float((i*7)%13)
		decor(Vector3(-63+i*15,height*0.5,-64-float(i%2)*5),Vector3(10,height,9),skyline if i%2==0 else skyline2)
	for i in range(5):
		var height:float=9.0+float((i*5)%12)
		decor(Vector3(66,height*0.5,-32+i*16),Vector3(8,height,11),skyline)

	for i in range(8):
		var height:float=10.0+float((i*11)%18)
		decor(Vector3(-78+i*22,height*0.5,-91-float(i%2)*9),Vector3(15,height,13),skyline2 if i%2==0 else skyline)
	for i in range(5):
		var height:float=14.0+float((i*7)%10)
		decor(Vector3(-68,height*0.5,-36+i*19),Vector3(10,height,13),skyline)
