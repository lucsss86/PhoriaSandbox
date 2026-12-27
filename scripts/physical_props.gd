extends RefCounted
## Original low-cost peel and hollow cone meshes (no external artwork).
static func mat(c:Color)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=.85;m.cull_mode=BaseMaterial3D.CULL_DISABLED;return m
static func peel()->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for arm in range(3):
		var yaw:=float(arm)*TAU/3.0
		var forward:=Vector3(sin(yaw),0,cos(yaw));var lateral:=Vector3(forward.z,0,-forward.x)
		for band in range(12):
			for strip in range(5):
				for corner in [[0,0],[1,0],[0,1],[1,0],[1,1],[0,1]]:
					var t:float=float(band+corner[0])/12.0
					var u:float=float(strip+corner[1])/5.0*2.0-1.0
					var width:=.044*sin(PI*pow(t,.55))+.004
					var height:=.008+.035*pow(1.0-t,4)+.018*pow(t,5)+.011*u*u
					st.set_color(Color("#e5bc26").lerp(Color("#fbdd5c"),1.0-absf(u)).lerp(Color("#79501d"),pow(t,16)*.7))
					st.add_vertex(forward*(.018+.15*t)+lateral*(u*width)+Vector3.UP*height)
	st.generate_normals()
	var m:=mat(Color.WHITE);m.vertex_color_use_as_albedo=true;st.set_material(m)
	return st.commit()
static func cone()->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:Array=[[0.0,.235],[.035,.235],[.04,.164],[.14,.145],[.16,.140],[.23,.114],[.25,.108],[.46,.035],[.47,.027],[.45,.023],[.04,.153],[0.0,.153],[0.0,.235]]
	for j in range(rings.size()-1):
		var color:=Color("#f3f3e7") if j in [4,5] else Color("#ff6615")
		if j<=1:color=Color("#373839")
		for i in range(24):
			for corner in [[0,0],[1,0],[0,1],[1,0],[1,1],[0,1]]:
				var r:Array=rings[j+corner[1]];var angle:=TAU*float(i+corner[0])/24.0
				st.set_color(color);st.add_vertex(Vector3(cos(angle)*r[1],r[0]-.235,sin(angle)*r[1]))
	st.generate_normals();var m:=mat(Color.WHITE);m.vertex_color_use_as_albedo=true;st.set_material(m)
	return st.commit()
