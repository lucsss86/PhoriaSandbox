extends RefCounted
## A single depth-tested surface overlay, with RGBA8 vertex weights updated in-place.
## No per-vertex Canvas draw calls. Camera movement only invalidates the brush lookup.
const CELL: float = 32.0
const SELECTED := Color("6cd5ff")
const ASSIGNED := Color("f3cf80")
var node: MeshInstance3D
var mesh: ArrayMesh
var colors := PackedByteArray()
var count: int = 0
var surface_index: int = -1
var buckets: Dictionary = {}
var screens := PackedVector2Array()
var depths := PackedFloat32Array()
var projected: bool = false
var dirty: bool = true
var color_updates: int = 0
var changed:=PackedInt32Array()
var raw_cache:=PackedByteArray()

func setup(stage: Node3D) -> void:
	node=MeshInstance3D.new();node.name="MeshPaintSurface";node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader:=Shader.new()
	shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
varying vec4 paint_color;
void vertex() {
    paint_color = COLOR;
    POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
    POSITION.z += POSITION.w * 0.00006;
}
void fragment() { ALBEDO = paint_color.rgb / max(paint_color.a, 0.0001); ALPHA = paint_color.a; }
"""
	var material:=ShaderMaterial.new();material.shader=shader;material.render_priority=2;node.material_override=material
	stage.add_child(node);node.hide()

func reset() -> void:
	surface_index=-1;mesh=null;colors.clear();changed.clear();raw_cache.clear();count=0;dirty=true;invalidate_view()
	if is_instance_valid(node):node.mesh=null;node.hide()

func invalidate_view() -> void:
	projected=false;buckets.clear()

func prepare(data: Dictionary, s: int) -> void:
	if surface_index==s and mesh!=null:return
	reset()
	if s<0 or s>=data.get("surfaces",[]).size():return
	var src: Array=data.surfaces[s].a
	var pts: PackedVector3Array=src[Mesh.ARRAY_VERTEX]
	if pts.is_empty():return
	var arrays: Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pts
	arrays[Mesh.ARRAY_INDEX]=src[Mesh.ARRAY_INDEX]
	var initial:=PackedColorArray();initial.resize(pts.size());initial.fill(Color(0,0,0,0))
	arrays[Mesh.ARRAY_COLOR]=initial
	mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	count=pts.size();colors.resize(count*4);colors.fill(0);surface_index=s;node.mesh=mesh;dirty=true

func needs_update() -> bool:
	return dirty or not changed.is_empty()

func _color_vertex(i:int,flags:PackedByteArray,selected:int)->void:
	var c:Color=Color(0,0,0,0)
	if flags[i]:c=Color(SELECTED,0.76)
	elif raw_cache[i*2]==selected:c=Color(ASSIGNED,0.24+0.50*float(raw_cache[i*2+1])/255.0)
	var off:int=i*4
	colors[off]=roundi(c.r*c.a*255);colors[off+1]=roundi(c.g*c.a*255);colors[off+2]=roundi(c.b*c.a*255);colors[off+3]=c.a8

func refresh_colors(flags: PackedByteArray, raw: PackedByteArray, selected: int) -> void:
	if mesh==null or not needs_update() or flags.size()!=count:return
	if dirty:
		if raw.size()!=count*2:return
		raw_cache=raw
		for i in range(count):_color_vertex(i,flags,selected)
		mesh.surface_update_attribute_region(0,0,colors)
	else:
		var first:int=count;var last:int=-1
		for i in changed:
			_color_vertex(i,flags,selected);first=mini(first,i);last=maxi(last,i)
		if last>=first:mesh.surface_update_attribute_region(0,first*4,colors.slice(first*4,(last+1)*4))
	dirty=false;changed.clear();color_updates+=1

func _project_all(cam: Camera3D, pts: PackedVector3Array) -> void:
	buckets.clear();screens.resize(pts.size());depths.resize(pts.size())
	var front: Vector3=-cam.global_basis.z
	var camera_at: Vector3=cam.global_position
	for i in range(pts.size()):
		if cam.is_position_behind(pts[i]):continue
		var p: Vector2=cam.unproject_position(pts[i]);screens[i]=p;depths[i]=(pts[i]-camera_at).dot(front)
		var key:=Vector2i(floori(p.x/CELL),floori(p.y/CELL))
		if not buckets.has(key):buckets[key]=[]
		buckets[key].append(i)
	projected=true

func brush(cam: Camera3D, pts: PackedVector3Array, at: Vector2, radius: float, flags: PackedByteArray, erase: bool, through: bool) -> PackedByteArray:
	if not projected:_project_all(cam,pts)
	var lo:=Vector2i(floori((at.x-radius)/CELL),floori((at.y-radius)/CELL))
	var hi:=Vector2i(floori((at.x+radius)/CELL),floori((at.y+radius)/CELL))
	var closest:float=INF;var hits:=PackedInt32Array();var rr:float=radius*radius
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			for i in buckets.get(Vector2i(x,y),[]):
				if screens[i].distance_squared_to(at)>rr:continue
				hits.append(i);closest=minf(closest,depths[i])
	var value:int=0 if erase else 1
	for i in hits:
		if (through or depths[i]<=closest+0.055) and flags[i]!=value:flags[i]=value;changed.append(i)
	return flags
