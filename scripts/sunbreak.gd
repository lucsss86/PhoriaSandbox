extends Node3D
# Independent layout. Only primitive construction helpers are shared.
var host
var land
var grass:Material
var stone:Material
var pine:Material
var amber:Material
var steel:Material
var rng:=RandomNumberGenerator.new()
var pendulums:Array=[]
var elapsed:=0.0
var hurt_time:=0.0
var grass_mesh:=ArrayMesh.new()
var canopy:=SphereMesh.new()
var leaves:Array=[]
var bark:Material
var rods:Array=[]

func build(h):
	host=h
	rng.seed=4218
	land=preload("res://scripts/construct_rebuilt.gd").new(h)
	grass=land.material("grass",.39)
	grass.albedo_color=Color("dafa9d")
	stone=land.material("concrete",.28)
	pine=h._material(Color("3e7771"))
	amber=h._material(Color("ffac36"))
	steel=h._material(Color("2d4052"))
	bark=h._material(Color("765441"))
	for color in ["365f36","508343","77a943","a0c951"]:leaves.append(h._material(Color(color)))
	canopy.radial_segments=10
	canopy.rings=5
	land.surface(0,.013,0,118,118,grass)
	# Long, runnable south slope with a lookout, switchback and launch ramp.
	land.bank(-29,14,-24,0,19,16,grass)
	land.slab(-37,-21,-36,-24,19,stone,19)
	land.bank_x(-30,-21,12,19,0,12,grass)
	land.bank_x(-30,-56,-37,0,19,12,stone)
	land.bank(-29,-55,-36,0,19,16,stone)
	for side in [-1,1]:
		for i in 12:
			var z:=12-i*3.0
			var y:float=(14-z)*.5
			var width:=rng.randf_range(4,9)
			var x:float=-29+side*(8+width*.5)
			land.solid(x,y*.43,z,width,y*.86,3.1,stone)
			land.surface(x,y*.86+.02,z,width,3.1,grass)
	land.slab(-25,-16,-29,-25,19,amber)
	for x in [-36,-22]:
		for z in [-35,-25]:land.solid(x,21,z,.27,4,.27,steel)
	land.slab(-37,-21,-36,-24,23,pine)
	land.label_at("RIDGE   /   19 M",Vector3(-29,22.3,-23.8),0)
	# Boulders and layered distant peaks beyond the boundary.
	for i in 52:
		var a:=TAU*i/52
		if sin(a)<-.49:continue
		var height:=rng.randf_range(15,51)
		var peak:=CylinderMesh.new()
		peak.radial_segments=8
		peak.top_radius=.05
		peak.bottom_radius=1
		peak.height=1
		var m:=MeshInstance3D.new()
		m.mesh=peak
		m.material_override=pine if i%3 else stone
		m.scale=Vector3(23,height,24)
		m.position=Vector3(cos(a)*83,height*.5-5,sin(a)*83)
		add_child(m)
	for i in [-1,1]:
		if i>0:land.wall_x(-58,58,58,0,2,stone)
		else:
			land.wall_x(-58,-10,-58,0,4,stone)
			land.wall_x(10,58,-58,0,4,stone)
		land.wall_z(-58,58,i*58,0,2,stone)
	_pool()
	_district()
	_course()
	_plaza()
	_grove()
	_meadow()
	for node in host.scene_nodes:node.add_to_group("map_authored")

func _pool():
	land.surface(37,.04,24,20,23,stone)
	var water:=StandardMaterial3D.new()
	water.albedo_color=Color(.08,.64,.75,.57)
	water.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness=.16
	land.surface(37,1.55,24,20,23,water)
	var lake=host.scene_nodes.back()
	var sky=preload("res://scripts/morning_vale.gd").new()
	add_child(sky)
	sky.setup(host,lake,land)
	for x in [25,49]:land.solid(x,.86,24,4,1.72,31,stone)
	for z in [10.5,37.5]:land.solid(37,.86,z,20,1.72,4,stone)
	land.bank_x(24,13,23,0,1.72,10,grass)
	land.bank(37,47,39.5,0,1.72,12,grass)
	_steps(30,12.5,18.5,1.72,.04,5)
	_steps(42,35.5,29,1.72,.04,5)
	_steps(49,37,22,1.72,7,3)
	land.slab(41,51,19,22,7,amber)
	land.slab(38,43,20,21.5,7.15,pine,.16)
	for z in [16,24,32]:
		land.solid(25,2.25,z,.18,1.1,.18,steel)
		land.decor(Vector3(25,2.85,z),Vector3(3,.12,2.5),amber)

func _course():
	var bed:=CylinderMesh.new()
	bed.top_radius=0;bed.bottom_radius=.41;bed.height=1.28;bed.radial_segments=8
	var spikes:=MultiMesh.new()
	spikes.transform_format=MultiMesh.TRANSFORM_3D;spikes.mesh=bed;spikes.instance_count=96
	for i in 96:spikes.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(20.5+i%6,.64,-16.5-floori(i/6.0))))
	var field:=MultiMeshInstance3D.new()
	field.multimesh=spikes;field.material_override=steel;add_child(field)
	# Raised course around an open pit; the native world floor remains intact.
	land.bank(23,0,-10,0,3,8,stone)
	land.slab(19,27,-16,-10,3,pine,3)
	land.slab(19,27,-39,-32,3,pine,3)
	land.bank(23,-39,-51,3,0,8,stone)
	for x in [19.5,26.5]:land.solid(x,1.5,-24,1,3,16,steel)
	for i in 4:
		land.slab(21.8,24.2,-19.8-4*i,-16.2-4*i,3,amber,.28)
		for j in [i%2*2]:
			var spike=host.map_maker.spawn_geometry("Spike",Vector3(21+j*2,0,-18-i*4))
			if is_instance_valid(spike):host.map_maker._resize(spike,Vector3(1.4,1.65,1.4))
		for x in [17,29]:land.solid(x,5,-18-4*i,.46,10,.46,pine)
		land.solid(23,10,-18-4*i,13,.42,.42,steel)
		var head=host.map_maker.spawn_geometry("Box",Vector3(23,3,-18-4*i))
		if not is_instance_valid(head):continue
		host.map_maker._resize(head,Vector3(2.75,1.55,1.5))
		host.map_maker._mesh(head).material_override=amber
		head.mass=90
		head.set_meta("map_motion",{"mode":2})
		var rod:=MeshInstance3D.new()
		var shaft:=CylinderMesh.new()
		shaft.height=6
		shaft.top_radius=.14
		shaft.bottom_radius=.14
		rod.mesh=shaft
		rod.material_override=steel
		add_child(rod)
		pendulums.append([head,rod,Vector3(23,10,-18-4*i),i*1.53])
	land.label_at("THE SWEEP",Vector3(23,9.45,-17.7),0)

func _physics_process(dt):
	if not host.running or host.frontend_active:return
	elapsed+=dt
	var game=host.direct_sandbox
	if game.enabled and is_instance_valid(game.player) and game.ragdoll<0:
		var p:Vector3=game.player.global_position
		if absf(p.x-23)<3 and absf(p.z+24)<8 and p.y<1.25 and elapsed>=hurt_time:
			hurt_time=elapsed+.6
			game.damage(45);game._native_reaction()
	for pair in pendulums:
		var head=pair[0]
		var rod:MeshInstance3D=pair[1]
		if not is_instance_valid(head) or not head.freeze:
			rod.hide()
			continue
		var rotation_basis:=Basis(Vector3.BACK,.99*sin(elapsed*1.48+float(pair[3])))
		var offset:=rotation_basis*Vector3.DOWN*6.1
		rod.global_transform=Transform3D(rotation_basis,pair[2]+offset*.5)
		var speed:=1.4652*cos(elapsed*1.48+float(pair[3]))
		head.set_meta("map_velocity",Vector3.BACK.cross(offset)*speed)
		head.set_meta("map_angular",Vector3.BACK*speed)
		head.global_transform=Transform3D(rotation_basis,pair[2]+offset)

func _plaza():
	land.surface(0,.03,0,17,22,stone)
	land.surface(0,.033,20,5,22,stone)
	land.surface(10,.03,0,18,4,stone)
	# Open-air testing pavilion and drive-through service bays.
	land.slab(-14,14,31,47,.14,stone,.14)
	for x in [-13,-5,5,13]:
		for z in [32,46]:land.solid(x,3.2,z,.55,6.4,.55,pine)
	land.slab(-15,15,30,48,6.4,stone)
	land.solid(0,6.52,30,30,.36,.32,amber)
	land.label_at("SUNBREAK   /   WORKS",Vector3(0,5.6,30),PI)
	land.bank_x(39,-34,-14,0,6.4,6,pine)
	for i in 9:
		var height:=.5+i*.38
		land.solid(-11,height*.5,8+i*2.25,2,height,1.7,amber if i%2 else pine)
	land.bank_x(27,-9,5,3.6,0,4,stone)
	land.bank(43,-5,-18,0,5.5,10,stone)
	land.bank(43,-32,-45,0,4,10,stone)
	land.label_at("JUMP   /   14 M",Vector3(43,4.8,-17.7),0)

func _grove():
	# Forked trunks under layered crowns. Trunk collisions stay active past visual LOD.
	for i in 45:
		var p:=Vector3(-51+rng.randf_range(-3,3),0,-19+i*3.1)
		if i>=21:p=Vector3(-43+(i-21)*4.2,0,52+rng.randf_range(-2,2))
		if i<6:p=Vector3(11+rng.randf_range(-.8,.8),0,5+i*2.55)
		var height:=rng.randf_range(3.1,5.6)
		land.solid(p.x,height*.5,p.z,.46,height,.46,bark)
		for j in 6:
			var a:=j*2.4+i
			var v:=Vector3(cos(a),.42+j*.21,sin(a))
			var branch:=MeshInstance3D.new()
			var limb:=CylinderMesh.new()
			limb.radial_segments=6
			limb.top_radius=.055
			limb.bottom_radius=.18
			limb.height=v.length()*1.55
			branch.mesh=limb
			branch.material_override=bark
			branch.position=p+Vector3.UP*height*.67+v*.775
			branch.quaternion=Quaternion(Vector3.UP,v.normalized())
			branch.visibility_range_end=42
			add_child(branch)
			var leaf:=MeshInstance3D.new()
			leaf.mesh=canopy
			leaf.material_override=leaves[int(j*.6)]
			leaf.position=p+Vector3.UP*height*.67+v*1.55
			leaf.scale=Vector3(3.3,2.6,3.4)*rng.randf_range(.86,1.21)
			leaf.rotation.y=a
			add_child(leaf)

func _meadow():
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 4:
		var side:=Vector3(cos(j*2.4),0,sin(j*2.4))
		var base:=side.cross(Vector3.UP)*.065
		for pt in [base-side*.023,base+side*.023,base*1.85+Vector3.UP*(.12+.023*j)]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(pt)
	grass_mesh=surface.commit()
	var blades:=ShaderMaterial.new()
	blades.shader=preload("res://scripts/blades.gdshader")
	for x in range(-52,53,8):
		for z in range(-52,53,8):
			var transforms:Array[Transform3D]=[]
			for j in 410:
				var a:=rng.randf_range(-4,4)
				var b:=rng.randf_range(-4,4)
				var u:float=x+a
				var v:float=z+b
				if absf(u)<6.75 and v< -45.25:continue
				if absf(u)<8.6 and absf(v)<11.1 or absf(u)<2.6 and v>10 and v<32 or u>0 and u<20 and absf(v)<2:continue
				if u>22 and u<52 and v>8 and v<40 or absf(u)<15 and v>30 and v<48:continue
				transforms.append(Transform3D(Basis(Vector3.UP,a*10).scaled(Vector3.ONE*rng.randf_range(.55,1.18)),Vector3(a,.015,b)))
			if transforms.is_empty():continue
			var patch:=MultiMeshInstance3D.new()
			var mm:=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=grass_mesh
			mm.instance_count=transforms.size()
			for k in transforms.size():mm.set_instance_transform(k,transforms[k])
			patch.multimesh=mm
			patch.material_override=blades
			patch.position=Vector3(x,0,z)
			patch.visibility_range_end=26 if OS.has_feature("mobile") else 37
			patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(patch)

# Batch repeating facade details by building so the renderer can reject whole blocks.
var details:Dictionary={}
func _piece(pos:Vector3,size:Vector3,mat:Material):
	if not details.has(mat):details[mat]=[]
	details[mat].append(Transform3D(Basis.from_scale(size),pos))
func _finish_block():
	for mat in details:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=BoxMesh.new()
		mm.instance_count=details[mat].size()
		for i in mm.instance_count:mm.set_instance_transform(i,details[mat][i])
		var group:=MultiMeshInstance3D.new()
		group.multimesh=mm
		group.material_override=mat
		group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group)
	details.clear()

func _district():
	var brick=land.material("brick",.8)
	var road=land.material("asphalt",.35)
	var cream=host._material(Color("e4dfcb"))
	var glass=host._material(Color("446478"))
	glass.roughness=.21
	land.surface(0,.014,-84,116,52,grass)
	land.surface(0,.028,-66,13,41,road)
	land.surface(0,.031,-81,91,10,road)
	land.surface(0,.034,-91,52,10,stone)
	land.wall_x(-58,58,-110,0,5,brick)
	for sign_x in [-1,1]:
		land.wall_z(-110,-58,sign_x*58,0,5,brick)
		land.solid(sign_x*8,3,-58,2,6,3,brick)
		land.solid(sign_x*8,6,-58,2.5,.26,3.4,cream)
	land.solid(0,5.7,-58,15,1.2,.5,pine)
	land.label_at("NORTH   /   EXCHANGE",Vector3(0,5.7,-57.7),0)
	for i in 9:_piece(Vector3(0,.035,-48-3*i),Vector3(.16,.01,1.55),cream)
	for x in [-37,-20,20,37]:
		for z in [-74,-88]:
			land.solid(x,2.7,z,.16,5.4,.16,steel)
			_piece(Vector3(x,5.4,z+signf(-81-z)),Vector3(.21,.17,2.3),steel)
			_piece(Vector3(x,5.25,z+signf(-81-z)*2),Vector3(.44,.14,1.2),cream)
	_finish_block()
	# Motor court with four open service bays, lintels and roll-up door housings.
	land.slab(-43,-10,-76,-61,.13,stone,.13)
	land.wall_x(-43,-10,-61,0,5,brick)
	for i in 5:
		var x:float=-42+i*7.8
		land.wall_z(-75,-61,x,0,5,brick)
		land.solid(x,2.5,-75,.76,5,.8,cream)
		if i<4:
			land.solid(x+3.9,4.45,-75,7.2,1.1,.45,pine)
			land.label_at("BAY  0"+str(i+1),Vector3(x+3.9,4.4,-75.26),180)
			for dx in [1.2,6.6]:land.solid(x+dx,.46,-75.8,.19,.92,.19,amber)
			for k in 6:_piece(Vector3(x+3.9,3.95+k*.16,-74.72),Vector3(6.95,.055,.08),steel)
	land.slab(-43,-10,-76,-60.5,5.24,stone)
	land.bank_x(-68,-56,-43,0,5.24,6,stone)
	_finish_block()
	# Two accessible office blocks with open balconies and exterior stair flights.
	for spec in [[-13,6],[16,4]]:
		var cx:float=spec[0]
		var floors:int=spec[1]
		var x0:=cx-10
		var x1:=cx+10
		var roof:=floors*3.6
		land.wall_x(x0,x1,-106,0,roof,brick)
		land.wall_z(-106,-93,x0,0,roof,brick)
		for k in floors:
			var y:=3.6*k
			land.slab(x0,x1,-106,-91,y+3.6,stone,.24)
			land.wall_z(-106,-96,x1,y,3.6,brick)
			land.wall_x(x0,cx-1.5,-93,y,.86,brick)
			land.wall_x(cx+1.5,x1,-93,y,.86,brick)
			land.solid(cx,y+3.18,-93,20,.42,.42,cream)
			for col in 9:
				var x:=x0+col*2.5
				if col!=4:_piece(Vector3(x,y+1.7,-93),Vector3(.22,3.4,.44),cream)
				if col<8:
					_piece(Vector3(x+1.25,y+1.78,-105.74),Vector3(2.28,1.85,.12),glass)
					_piece(Vector3(x+1.25,y+1.78,-105.64),Vector3(.07,1.88,.09),cream)
					_piece(Vector3(x+1.25,y+.8,-105.59),Vector3(2.4,.12,.28),cream)
			land.slab(x1,x1+3,-96,-91,y+3.6,stone)
			_steps(x1+1.5,-104,-96,y,y+3.6,2.85)
			land.slab(x1,x1+6,-106,-104,y+.02,stone)
			land.slab(x1+3,x1+6,-104,-93,y+.02,stone)
			land.label_at("0"+str(k+1),Vector3(x1-.65,y+1.5,-105.46),0)
			_piece(Vector3(cx,y+3.53,-90.91),Vector3(20,.14,.18),pine)
		land.solid(cx,roof+.75,-101,5,1.5,2,steel)
		for j in 9:_piece(Vector3(cx-2+j*.5,roof+.78,-99.95),Vector3(.18,1.15,.1),cream)
		_finish_block()
	# Residential skyline with grouped glazing, alternating balcony stacks and cap bands.
	for i in 5:
		var x:float=14+i*9
		var height:float=17+(i*7)%17
		land.solid(x,height*.5,-65,8,height,9,stone)
		for k in int(height/3):
			for j in 3:
				var p:=Vector3(x-2.5+j*2.5,1.7+k*3,-69.55)
				_piece(p,Vector3(2.15,1.6,.12),glass)
				_piece(p+Vector3(0,0,-.1),Vector3(.11,1.65,.13),cream)
				_piece(p+Vector3(0,-.87,-.22),Vector3(2.4,.16,.67),cream)
			_piece(Vector3(x,1.6+k*3,-60.44),Vector3(7.6,1.5,.13),glass)
			_piece(Vector3(x,.68+k*3,-60.26),Vector3(8.2,.2,.6),cream)
		_piece(Vector3(x,height,-65),Vector3(8.5,.35,9.5),cream)
		_piece(Vector3(x,height+.9,-65),Vector3(3,1.8,3),steel)
		_finish_block()

func _steps(x:float,z0:float,z1:float,y0:float,y1:float,w:float):
	# Keep individual stair treads for player feet, one inclined surface for native bodies.
	var start:int=host.static_boxes.size()
	land.stairs(x,z0,z1,y0,y1,w,stone)
	var first:Dictionary=host.static_boxes[start]
	host.static_boxes.resize(start+1)
	var a:=Vector3(x-w*.5,y0,z0)
	var b:=Vector3(x+w*.5,y0,z0)
	var c:=Vector3(x+w*.5,y1,z1)
	var d:=Vector3(x-w*.5,y1,z1)
	var tris:=PackedVector3Array()
	for v in [a,c,b,a,d,c,a,b,c,a,c,d]:tris.append(v-first.node.position)
	first.native_triangles=tris
