extends RefCounted
## Authored, extruded silhouettes matching the supplied red/yellow reference.
## Bind once in the physics body's local frame; never derive roll from two joints.
const ZUP=Quaternion(Vector3.RIGHT,-PI/2.0)
static func prism(outline:PackedVector2Array,depth:float)->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris:=Geometry2D.triangulate_polygon(outline)
	for side in [-1.0,1.0]:
		for t in range(0,tris.size(),3):
			var ids:Array=[tris[t],tris[t+1],tris[t+2]]
			if side>0:ids.reverse()
			for index in ids:
				var p:Vector2=outline[index];st.add_vertex(Vector3(p.x,p.y,depth*side*.5))
	for i in range(outline.size()):
		var a:Vector2=outline[i];var b:Vector2=outline[(i+1)%outline.size()]
		for p in [Vector3(a.x,a.y,-depth*.5),Vector3(b.x,b.y,-depth*.5),Vector3(b.x,b.y,depth*.5),Vector3(a.x,a.y,-depth*.5),Vector3(b.x,b.y,depth*.5),Vector3(a.x,a.y,depth*.5)]:st.add_vertex(p)
	st.generate_normals();return st.commit()
static func polygon(points:Array,width:float,height:float)->PackedVector2Array:
	var result:=PackedVector2Array()
	for point in points:result.append(Vector2(point[0]*width,point[1]*height))
	return result
static func bind(part:Dictionary,parts:Array)->Dictionary:
	var name:String=str(part.name).to_lower()
	var raw:Array=part.get("bind",[0,0,0,1])
	var rest:=Basis(ZUP*Quaternion(raw[0],raw[1],raw[2],raw[3]).normalized())
	var anchor:Array=part.get("anchor",[0,0,0]);var a:=Vector3(anchor[0],anchor[1],anchor[2])
	var local:=Transform3D(rest.inverse(),Vector3.ZERO)
	var distal:Vector3=Vector3.ZERO
	var kind:String="limb";var outline:=PackedVector2Array();var depth:float=.055
	var actor_scale:float=maxf(.15,float(parts[0].get("radius",.1325))/.1325)
	var scale_factor:float=maxf(.15,float(part.get("radius",.11))/.11)
	if name.contains("pelvis"):
		kind="pelvis";outline=polygon([[-.5,.5],[.5,.5],[.5,-.5],[-.5,-.5]],float(part.get("radius",.1325))*1.95,.012*scale_factor);depth=.012*scale_factor
	elif name.contains("spine"):
		kind="plate"
		if name.ends_with("spine3"):
			kind="shoulders";a=Vector3.ZERO;outline=polygon([[-.5,.5],[0,.10],[.5,.5],[.5,-.2],[0,-.5],[-.5,-.2]],.36*scale_factor,.05*scale_factor)
		elif name.ends_with("spine2"):
			a=rest.inverse()*Vector3(0,-.070*scale_factor,0)
			outline=polygon([[-.45,.5],[.45,.5],[.5,-.25],[0,-.5],[-.5,-.25]],.29*scale_factor,.125*scale_factor)
		elif name.ends_with("spine1"):
			a=rest.inverse()*Vector3(0,-.055*scale_factor,0)
			outline=polygon([[-.42,.5],[0,.12],[.42,.5],[.5,.02],[.15,-.25],[.20,-.5],[-.20,-.5],[-.15,-.25],[-.5,.02]],.27*scale_factor,.085*scale_factor)
		else:
			a=rest.inverse()*Vector3(0,-.055*scale_factor,0)
			outline=polygon([[-.45,.5],[0,.32],[.45,.5],[.5,-.18],[.12,-.4],[.12,-.5],[-.12,-.5],[-.12,-.4],[-.5,-.18]],.29*scale_factor,.085*scale_factor)
		depth=.065*scale_factor
	elif name.contains("head"):
		kind="head"
	elif name.contains("neck"):
		kind="neck";outline=polygon([[-.32,.5],[.32,.5],[.5,-.5],[-.5,-.5]],.065*actor_scale,.15*actor_scale);depth=.045*actor_scale
		local.origin=rest.inverse()*Vector3(0,-.045*actor_scale,0)
	elif name.contains("clavicle"):
		kind="clavicle" # shoulder plate spans these; no diagonal red links to the neck
	else:
		var b:=Vector3.ZERO;var found:=false
		for child in parts:
			if child.get("parent")==parts.find(part):
				var end:Array=child.get("anchor_parent",[0,0,0]);b=Vector3(end[0],end[1],end[2]);found=true;break
		if not found:b=-a
		var axis:Vector3=(a-b).normalized()
		if axis.length_squared()<.5:axis=Vector3.UP
		var front:Vector3=rest.inverse()*Vector3.BACK
		front=(front-axis*front.dot(axis)).normalized()
		if front.length_squared()<.5:front=axis.cross(Vector3.RIGHT).normalized()
		var right:Vector3=axis.cross(front).normalized();front=right.cross(axis).normalized()
		local=Transform3D(Basis(right,axis,front),(a+b)*.5)
		var length:float=maxf(.025,a.distance_to(b)-.045)
		var ratio:float=.32 if name.contains("thigh") else .25 if name.contains("calf") else .31 if name.contains("upperarm") else .20
		var width:float=length*ratio
		if name.contains("hand"):
			length=.105*actor_scale;width=.045*actor_scale;kind="hand";distal=b
		if name.contains("foot"):
			length=.065*actor_scale;width=.05*actor_scale;kind="foot";local.origin+=rest.inverse()*Vector3(0,.035*actor_scale,0);distal=rest.inverse()*Vector3(0,-.012*actor_scale,.065*actor_scale)
		outline=polygon([[-.25,.5],[.25,.5],[.5,.4],[.46,-.4],[0,-.5],[-.46,-.4],[-.5,.4]],width,length)
		depth=width*.65
	return {"local":local,"mesh":prism(outline,depth) if outline.size()>2 else null,"kind":kind,"anchor":a,"head_base":rest.inverse()*Vector3(0,-.035*actor_scale,0),"distal":distal,"head_top":rest.inverse()*Vector3(0,.007*actor_scale,0),"joint_radius":.023*actor_scale}
static func update(group:Node3D,body:Node3D,part:Dictionary,parts:Array)->void:
	if not group.has_meta("muscle_binding"):group.set_meta("muscle_binding",bind(part,parts))
	var binding:Dictionary=group.get_meta("muscle_binding")
	var segment:MeshInstance3D=group.get_child(2);var end:MeshInstance3D=group.get_child(3);var joint:MeshInstance3D=group.get_child(4)
	if binding.mesh!=null:
		segment.mesh=binding.mesh;segment.transform=body.transform*binding.local;segment.show()
		if binding.kind=="pelvis":segment.material_override=joint.material_override
	if binding.kind not in ["clavicle","neck"]:
		joint.position=body.transform*binding.anchor;joint.scale=Vector3.ONE*float(binding.joint_radius);joint.show()
	if binding.kind=="head":
		joint.position=body.transform*binding.head_base
		end.mesh=joint.mesh;end.material_override=joint.material_override
		end.transform=Transform3D(Basis.from_scale(Vector3.ONE*float(binding.joint_radius)),body.transform*binding.head_top);end.show()

	if binding.kind in ["hand","foot"]:
		end.mesh=joint.mesh;end.material_override=joint.material_override
		end.transform=Transform3D(Basis.from_scale(Vector3.ONE*float(binding.joint_radius)*.85),body.transform*binding.distal);end.show()
