extends RefCounted
## Original low-poly vehicle bodywork. Closed cross-section mesh with enough
## subdivisions for localized permanent crumpling, separate lamps and glass.
static func mat(c:Color,metal:float=0.0,rough:float=.5)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=c;m.metallic=metal;m.roughness=rough;return m
static func mesh_part(root:Node3D,mesh:Mesh,at:Vector3,material:Material,label:String)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.name=label;n.mesh=mesh;n.material_override=material;n.position=at;root.add_child(n);return n
static func box(root:Node3D,at:Vector3,size:Vector3,material:Material,label:String)->MeshInstance3D:
	var m:=BoxMesh.new();m.size=size;return mesh_part(root,m,at,material,label)
static func shell(root:Node3D,rows:Array,material:Material,label:String)->MeshInstance3D:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts:Array[PackedVector3Array]=[]
	for i in range(rows.size()-1):
		for j in 5:
			var a:Vector4=rows[i];var b:Vector4=rows[i+1];var r:Vector4=a.lerp(b,float(j)/5)
			pts.append(_ring(r))
	pts.append(_ring(rows[-1]))
	for i in range(pts.size()-1):
		for k in 8:
			var next:int=(k+1)%8
			for p in [pts[i][k],pts[i+1][k],pts[i][next],pts[i][next],pts[i+1][k],pts[i+1][next]]:st.add_vertex(p)
	for end in [0,pts.size()-1]:
		var ring:PackedVector3Array=pts[end];var center:=Vector3.ZERO
		for p in ring:center+=p/8
		for i in 8:
			var a:Vector3=ring[i];var b:Vector3=ring[(i+1)%8]
			for p in ([center,a,b] if end==0 else [center,b,a]):st.add_vertex(p)
	st.generate_normals();return mesh_part(root,st.commit(),Vector3.ZERO,material,label)
static func _ring(r:Vector4)->PackedVector3Array:
	# row = longitudinal z, width, bottom, top
	var w:=r.y;var lo:=r.z;var hi:=r.w;var z:=r.x
	return PackedVector3Array([Vector3(-w*.78,lo,z),Vector3(w*.78,lo,z),Vector3(w,lo+.075,z),Vector3(w,hi-.08,z),Vector3(w*.82,hi,z),Vector3(-w*.82,hi,z),Vector3(-w,hi-.08,z),Vector3(-w,lo+.075,z)])
static func create(parent:Node3D,variant:String)->Node3D:
	var root:=Node3D.new();root.name="OriginalVehicleBody";parent.add_child(root)
	var sport:bool=variant=="Sport coupe";var utility:bool=variant=="Utility wagon" or variant=="Off-road SUV";var police:bool=variant=="Police cruiser"
	var paint:=mat(Color("#254b6c") if police else Color("#ac3931") if sport else Color("#637a55") if utility else Color("#527e9d"),.55,.31)
	var trim:=mat(Color("#22282c"),.23,.57)
	var glass:=mat(Color("#253641"),.35,.16);var silver:=mat(Color("#afb8bd"),.82,.29);var head:=mat(Color("#eeead9"),.1,.25);var tail:=mat(Color("#a3141a"),.1,.35)
	shell(root,[Vector4(-2.36,.68,-.37,.03),Vector4(-2.19,.82,-.39,.15),Vector4(-1.42,.89,-.39,.18),Vector4(-.42,.89,-.38,.23),Vector4(.75,.88,-.38,.20),Vector4(1.52,.88,-.39,.13),Vector4(2.21,.78,-.37,.08),Vector4(2.38,.64,-.31,-.04)],paint,"BodyShell")
	var roof:float=.58 if sport else .69 if utility else .63
	shell(root,[Vector4(-1.45 if utility else -1.22,.72,.12,.18),Vector4(-.93,.70,.15,roof-.03),Vector4(.25,.68,.15,roof),Vector4(.89,.72,.12,.19)],glass,"CabinGlazing")
	shell(root,[Vector4(-.98 if utility else -.86,.58,roof-.065,roof),Vector4(-.48,.65,roof-.055,roof+.035),Vector4(.23,.60,roof-.055,roof),Vector4(.33,.52,roof-.07,roof-.01)],paint,"Roof")
	for side in [-1,1]:
		var edge:float=side*.86
		# Side molding, door handles, sill and mirror.
		box(root,Vector3(edge,-.13,-.12),Vector3(.038,.08,2.28),trim,"Sill")
		for z in [-.62,.48]:
			box(root,Vector3(edge,.125,z),Vector3(.045,.044,.19),silver,"Handle")
			box(root,Vector3(edge,-.07,z-.29),Vector3(.013,.38,.012),trim,"DoorSeam")
		var mirror:=box(root,Vector3(side*.94,.29,.68),Vector3(.21,.13,.17),paint,"Mirror")
		mirror.rotation.y=side*.08
		box(root,Vector3(side*.62,.015,2.23),Vector3(.35,.105,.12),head,"Headlamp")
		box(root,Vector3(side*.64,.06,-2.2),Vector3(.32,.10,.11),tail,"TailLamp")
	box(root,Vector3(0,-.12,2.27),Vector3(1.20,.16,.10),trim,"FrontIntake")
	for x in range(-5,6):box(root,Vector3(x*.093,-.12,2.33),Vector3(.018,.13,.018),silver,"Grille")
	box(root,Vector3(0,-.19,-2.28),Vector3(.38,.13,.09),silver,"Plate")
	box(root,Vector3(0,-.265,2.25),Vector3(1.48,.075,.13),trim,"Splitter")
	box(root,Vector3(0,-.255,-2.23),Vector3(1.48,.075,.12),trim,"RearBumper")
	if police:
		box(root,Vector3(0,roof+.11,-.23),Vector3(.95,.09,.26),trim,"BeaconBase")
		box(root,Vector3(-.24,roof+.17,-.23),Vector3(.43,.09,.24),mat(Color("#d53030")),"BeaconRed")
		box(root,Vector3(.24,roof+.17,-.23),Vector3(.43,.09,.24),mat(Color("#327adf")),"BeaconBlue")
	if utility:
		for x in [-.48,.48]:box(root,Vector3(x,roof+.09,-.27),Vector3(.055,.08,1.20),trim,"RoofRail")
	return root
