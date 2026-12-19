extends RefCounted
## Official first map. Coordinates in metres. Uses the existing native triangle bridge.
const NAME="Playroom"
const EXTENT=160.0
const STEPS=120
const RISE=0.18
const TREAD=0.32
const TOP=STEPS*RISE
const FRONT=-5.0
const LANDING=FRONT-STEPS*TREAD
const PLINKO_X=-43.0
const PLINKO_Z=-18.0
const PLINKO_WIDTH=11.0
const PLINKO_DEPTH=3.0
const EXIT_Y=3.0
var h
var light:ShaderMaterial
var gray:ShaderMaterial
var dark:ShaderMaterial
var orange:ShaderMaterial
var glass:StandardMaterial3D
func _init(host)->void:
	h=host
	# Only the original Playroom is lightened; inherited obstacle maps stay unchanged.
	var main_room:bool=h.stage=="Room"
	light=grid(Color("9fa5a9") if main_room else Color("93999d"),Color("4b4e52"))
	gray=grid(Color("808387") if main_room else Color("74777b"),Color("262b30"))
	dark=grid(Color("5c6066") if main_room else Color("50545a"),Color("111519"))
	orange=grid(Color("db8849"),Color("fff4de"))
	glass=StandardMaterial3D.new();glass.albedo_color=Color(0.72,0.88,0.96,0.17);glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;glass.roughness=0.18;glass.metallic_specular=0.35;glass.cull_mode=BaseMaterial3D.CULL_DISABLED
static func grid(base:Color,line:Color)->ShaderMaterial:
	var m:=ShaderMaterial.new();m.shader=preload("res://assets/showcase/playroom_grid.gdshader");m.set_shader_parameter("surface_color",base);m.set_shader_parameter("grid_color",line);return m
func solid(label:String,p:Vector3,s:Vector3,m:Material)->StaticBody3D:
	h._box_static(p,s,m,true)
	var body:StaticBody3D=h.scene_nodes.back();body.name=label
	# Authored surfaces must not be recoloured by generic stage presets.
	var mesh:MeshInstance3D=body.get_child(1);mesh.material_override=m
	if mesh.has_meta("baseplate_block"):mesh.remove_meta("baseplate_block")
	for c in body.get_children():
		if c.is_in_group("showcase_contact_ao"):c.set_meta("studio_geometry_only",true);c.visible=h.studio_prop_shadows_only
	return body
func deck(label:String,x:float,z:float,w:float,d:float,y:float,m:Material,thick:float=0.65)->StaticBody3D:
	return solid(label,Vector3(x,y-thick/2,z),Vector3(w,thick,d),m)
# Closed solid wedge, with native triangle winding matching the existing Construct map.
func wedge(label:String,a:Vector3,b:Vector3,width:float,m:Material)->void:
	var direction:=Vector3(b.x-a.x,0,b.z-a.z).normalized()
	var right:=Vector3.UP.cross(direction)*width*0.5
	var origin:=Vector3((a.x+b.x)*0.5,(maxf(a.y,b.y)-0.10)*0.5,(a.z+b.z)*0.5)
	var aa:=a-origin;var bb:=b-origin
	var ab:=Vector3(aa.x,-0.10-origin.y,aa.z);var cb:=Vector3(bb.x,-0.10-origin.y,bb.z)
	var pts:=PackedVector3Array([ab-right,ab+right,aa+right,aa-right,cb-right,cb+right,bb+right,bb-right])
	var ids:Array=[0,2,1,0,3,2,4,5,6,4,6,7,0,1,5,0,5,4,3,7,6,3,6,2,0,4,7,0,7,3,1,2,6,1,6,5]
	var body:=StaticBody3D.new();body.name=label;body.position=origin;h.add_child(body)
	var col:=CollisionShape3D.new();var shape:=ConvexPolygonShape3D.new();shape.points=pts;col.shape=shape;body.add_child(col)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);var tris:=PackedVector3Array()
	for i in range(0,ids.size(),3):
		var p0:Vector3=pts[ids[i]];var p1:Vector3=pts[ids[i+1]];var p2:Vector3=pts[ids[i+2]]
		if (p1-p0).cross(p2-p0).length_squared()<0.0000001:continue
		tris.append_array(PackedVector3Array([p0,p1,p2]));st.add_vertex(p0);st.add_vertex(p2);st.add_vertex(p1)
	st.generate_normals();var mi:=MeshInstance3D.new();mi.mesh=st.commit();mi.material_override=m;body.add_child(mi)
	var half:=Vector3(absf(b.x-a.x)+absf(right.x)*2,maxf(a.y,b.y)+0.10,absf(b.z-a.z)+absf(right.z)*2)*0.5
	body.set_meta("half",half);h.static_boxes.append({"node":body,"half":half,"native_triangles":tris});h.scene_nodes.append(body)
func slope_deck(label:String,a:Vector3,b:Vector3,w:float,m:Material)->void:
	var d:=b-a;var horizontal:=Vector3(d.x,0,d.z).normalized()
	var axis:=Vector3.UP.cross(horizontal).normalized()
	var along:=d.normalized();var normal:=along.cross(axis).normalized()
	var thickness:=0.55
	var body:=solid(label,(a+b)*0.5-normal*thickness*0.5,Vector3(w,thickness,d.length()),m)
	body.basis=Basis(axis,normal,along).orthonormalized()
func peg(label:String,p:Vector3,r:float,length:float)->void:
	var body:=StaticBody3D.new();body.name=label;body.position=p;body.rotation.x=PI*0.5;h.add_child(body)
	var shape:=CylinderShape3D.new();shape.radius=r;shape.height=length
	var col:=CollisionShape3D.new();col.shape=shape;body.add_child(col)
	var mesh:=CylinderMesh.new();mesh.top_radius=r;mesh.bottom_radius=r;mesh.height=length;mesh.radial_segments=8;mesh.rings=0
	var mi:=MeshInstance3D.new();mi.mesh=mesh;mi.material_override=orange;body.add_child(mi)
	var faces:=mesh.get_faces();var native:=PackedVector3Array()
	for i in range(0,faces.size(),3):native.append_array(PackedVector3Array([faces[i],faces[i+2],faces[i+1]]))
	var half:=Vector3(r,length*0.5,r);body.set_meta("half",half);h.static_boxes.append({"node":body,"half":half,"native_triangles":native});h.scene_nodes.append(body)
func bridge_x(label:String,x0:float,x1:float,z:float,y:float,w:float=4.0)->void:
	deck(label,(x0+x1)*0.5,z,x1-x0,w,y,light)
	for side in [-1.0,1.0]:solid(label+"Rail",Vector3((x0+x1)*0.5,y+0.48,z+side*(w*0.5-0.15)),Vector3(x1-x0,0.96,0.30),orange)
func bridge_z(label:String,z0:float,z1:float,x:float,y:float,w:float=4.0)->void:
	deck(label,x,(z0+z1)*0.5,w,z1-z0,y,light)
	for side in [-1.0,1.0]:solid(label+"Rail",Vector3(x+side*(w*0.5-0.15),y+0.48,(z0+z1)*0.5),Vector3(0.30,0.96,z1-z0),orange)
func build()->void:
	# Main landmark: small step risers, full stepped orange side protection,
	# a broad long ramp and a narrower ramp, all meeting the same upper deck.
	for i in range(STEPS):
		var y:float=(i+1)*RISE;var z:float=FRONT-(i+0.5)*TREAD
		var step:=solid("Stair_%03d"%i,Vector3(-18,y*0.5,z),Vector3(9.4,y,TREAD),light)
		step.set_meta("playroom_stair",i)
		for side in [-1.0,1.0]:
			var wall_h:float=y+0.78
			var wall:=solid("StairGuard_%03d"%i,Vector3(-18+side*5.0,wall_h*0.5,z),Vector3(0.6,wall_h,TREAD),orange)
			wall.set_meta("playroom_stair_guard",i)
	wedge("CentralRamp",Vector3(-1.5,0.02,1),Vector3(-1.5,TOP,LANDING),21.6,light)
	wedge("RightRamp",Vector3(16.5,0.02,FRONT),Vector3(16.5,TOP,LANDING),12,gray)
	solid("SharedLanding",Vector3(-0.6,TOP*0.5,LANDING-5),Vector3(47.2,TOP,10),light)
	solid("LandmarkBackWall",Vector3(-0.6,(TOP+6)*0.5,LANDING-10.8),Vector3(49.2,TOP+6,1.6),dark)
	# Towers with walkable roofs, connected to the landmark and one another.
	for x in [-43.0,36.0,58.0]:
		var top:float=TOP+6.0 if x>50 else TOP
		solid("TowerCore",Vector3(x,(top-0.25)*0.5,LANDING-5),Vector3(12,top-0.25,12),gray if x<50 else dark)
		deck("TowerRoof",x,LANDING-5,13,13,top,light,0.25)
		for side in [-1.0,1.0]:
			solid("RoofBackGuard",Vector3(x+side*6.25,top+0.45,LANDING-9),Vector3(0.35,0.9,4.5),orange)
	bridge_x("WestBridge",-37,-24.2,LANDING-5,TOP)
	bridge_x("EastBridge",23.0,30.0,LANDING-5,TOP)
	slope_deck("TowerRise",Vector3(42,TOP,LANDING-5),Vector3(52,TOP+6,LANDING-5),5,light)
	# Ground-level access ramp to west tower, plus smaller parkour routes.
	wedge("WestAccessRamp",Vector3(-43,0.02,-78),Vector3(-43,TOP,LANDING-11),8,gray)
	for i in range(12):
		var height:float=0.45+float(i%5)*0.34
		solid("ParkourBlock",Vector3(27+float(i%4)*5.2,height*0.5,2+float(i / 4)*5.5),Vector3(2.8,height,3),light if i%3 else gray)
	for i in range(5):
		var ht:float=2.0+float(i)*1.2
		solid("LargeParkour",Vector3(24+i*7,ht*0.5,24),Vector3(5,ht,6),gray)
	deck("BalanceBeam",42,33,13,1.2,6.8,dark)
	for x in [36.0,48.0]:solid("BeamSupport",Vector3(x,3.1,33),Vector3(1,6.2,1),gray)
	# West foreground: large flat platforms and a low interconnected parkour route.
	for i in range(4):
		var x:float=-20.0-i*7.0;var ht:float=0.8+i*0.6
		solid("WestParkour",Vector3(x,ht*0.5,19),Vector3(5,ht,5),gray if i%2 else light)
		if i<3:slope_deck("ParkourLink",Vector3(x-2.5,ht,19),Vector3(x-4.5,ht+0.6,19),2.5,light)
	deck("PracticePlatform",-24,35,16,10,1.2,gray)
	wedge("PracticeRamp",Vector3(-24,0.02,45),Vector3(-24,1.2,40),8,light)
	for i in range(4):solid("PracticeLedge",Vector3(-10+i*4.0,0.4+i*0.22,36),Vector3(2.8,0.8+i*0.44,2.6),light)
	# Plinko: open top entry, full collision on clear front, no exit floor.
	bridge_z("PlinkoAccess",LANDING+1,-24,PLINKO_X,TOP)
	deck("PlinkoEntry",PLINKO_X,-21.6,PLINKO_WIDTH+1,4.2,TOP,light)
	var mid:float=(TOP+EXIT_Y)*0.5;var height:float=TOP-EXIT_Y
	var back:=solid("PlinkoBack",Vector3(PLINKO_X,mid,PLINKO_Z-PLINKO_DEPTH*0.5-0.22),Vector3(PLINKO_WIDTH+0.6,height,0.44),dark)
	back.set_meta("plinko_back",true)
	var pane:=solid("PlinkoGlass",Vector3(PLINKO_X,mid,PLINKO_Z+PLINKO_DEPTH*0.5+0.09),Vector3(PLINKO_WIDTH,height,0.18),glass)
	pane.set_meta("plinko_glass",true);pane.get_child(1).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1.0,1.0]:
		var sx:float=PLINKO_X+side*(PLINKO_WIDTH*0.5+0.24)
		solid("PlinkoSide",Vector3(sx,mid,PLINKO_Z),Vector3(0.48,height,PLINKO_DEPTH+0.62),orange)
		solid("PlinkoSupport",Vector3(sx,EXIT_Y*0.5,PLINKO_Z-1.25),Vector3(0.55,EXIT_Y,0.55),dark)
		# Thin front frame does not cover the open exit.
		solid("PlinkoGlassFrame",Vector3(sx,mid,PLINKO_Z+1.6),Vector3(0.32,height,0.35),orange)
	for y in [EXIT_Y,TOP]:solid("PlinkoFrame",Vector3(PLINKO_X,y,PLINKO_Z+1.63),Vector3(PLINKO_WIDTH+0.5,0.22,0.28),orange)
	for row in range(6):
		var count:int=3 if row%2==0 else 2
		for j in range(count):
			var px:float=PLINKO_X+(j-(count-1)*0.5)*3.5
			peg("PlinkoPeg_%d_%d"%[row,j],Vector3(px,TOP-2.4-row*2.95,PLINKO_Z),0.27,PLINKO_DEPTH-0.04)
	# A short open runout below the chamber, no blocker beneath the pegs.
	deck("PlinkoRunout",PLINKO_X,PLINKO_Z+4.5,13,6,0.08,gray,0.08)
