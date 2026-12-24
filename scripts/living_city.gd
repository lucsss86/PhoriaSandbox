extends RefCounted
## Standalone fictional city playground. Native collisions use the existing static mesh bridge.
const NAME="Living City XXL"
const RadicalPark=preload("res://scripts/radical_skate_park.gd")
var host
var benches:Array[Dictionary]=[]
var destinations:Array[Vector3]=[]
var decor:Array[Node3D]=[]
var hammer:Node3D
var age:=0.0
var cooldown:Dictionary={}
var pools:Dictionary={}
var next_lod:=0.0
var next_hazard:=0.0
var next_dispatch:=0.0
var dispatched:Dictionary={}
var mats:Dictionary={}
var detail_batches:Dictionary={}
var detail_count:=0
var organic_batches:Dictionary={}
func _init(owner)->void:host=owner
func clear()->void:
	for n in decor:
		if is_instance_valid(n):n.queue_free()
	decor.clear();benches.clear();destinations.clear();cooldown.clear();pools.clear();detail_batches.clear();organic_batches.clear();detail_count=0
func mat(c:Color)->Material:
	if not mats.has(c):mats[c]=host._material(c)
	return mats[c]
func box(p:Vector3,s:Vector3,c:Color)->void:
	host._box_static(p,s,mat(c),true)
func visual(p:Vector3,s:Vector3,c:Color,parent:Node3D=null)->MeshInstance3D:
	var m:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=s;m.mesh=mesh;m.material_override=mat(c)
	if parent==null:host.add_child(m);decor.append(m)
	else:parent.add_child(m)
	m.position=p;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m
func sign_at(p:Vector3,t:String)->void:
	var l:=Label3D.new();l.text=t;l.font_size=80;l.pixel_size=0.022;l.outline_size=8;l.modulate=Color.WHITE;l.billboard=BaseMaterial3D.BILLBOARD_ENABLED;host.add_child(l);l.position=p;decor.append(l)
func bench(at:Vector3)->void:
	var wood:=Color(0.49,0.30,0.17);var dark:=Color(0.18,0.23,0.27)
	box(at+Vector3(0,.31,0),Vector3(2.2,.13,.66),wood)
	box(at+Vector3(0,.67,-.30),Vector3(2.2,.48,.12),wood)
	for x in [-.85,.85]:box(at+Vector3(x,.14,0),Vector3(.15,.28,.45),dark)
	benches.append({"seat":at+Vector3(0,.40,0),"approach":at+Vector3(0,0,1.05),"facing":Vector3.BACK})
# Decorative geometry is grouped by spatial chunk and material, so window grids do not
# add a draw call per window. Collision remains in the native static mesh.
func detail(p:Vector3,s:Vector3,c:Color)->void:
	var chunk:=Vector2i(floori(p.x/40.0),floori(p.z/40.0))
	var key:String="%s/%s"%[str(chunk),c.to_html()]
	if not detail_batches.has(key):detail_batches[key]={"origin":Vector3(chunk.x*40.0,0,chunk.y*40.0),"color":c,"items":[]}
	var group:Dictionary=detail_batches[key]
	group.items.append(Transform3D(Basis.IDENTITY.scaled(s),p-Vector3(group.origin)));detail_count+=1
func flush_details()->void:
	var unit:=BoxMesh.new();unit.size=Vector3.ONE
	for group in detail_batches.values():
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=unit;mm.instance_count=group.items.size()
		for i in range(group.items.size()):mm.set_instance_transform(i,group.items[i])
		var n:=MultiMeshInstance3D.new();n.multimesh=mm;n.material_override=mat(group.color);n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(n);n.position=group.origin;decor.append(n)
	detail_batches.clear()
func building(at:Vector3,w:float,d:float,h:float,col:Color,shop:bool)->void:
	box(at+Vector3.UP*h*.5,Vector3(w,h,d),col)
	visual(at+Vector3(0,h+.15,0),Vector3(w+.4,.30,d+.4),Color(.22,.27,.32))
	var glass:=Color(.19,.38,.49)
	var frame:=Color(.27,.30,.33);var trim:=col.darkened(.16)
	for level in range(1,mini(8,int(h/3.2))):
		var y:float=level*3.2
		for x in range(-2,3):
			var px:float=x*w*.16
			detail(at+Vector3(px,y,d*.5+.045),Vector3(w*.135,1.55,.10),frame)
			detail(at+Vector3(px,y+.02,d*.5+.105),Vector3(w*.113,1.34,.04),glass.lightened(.10 if posmod(x+level,3)==0 else 0.0))
		for side in [-1.0,1.0]:
			for z in [-.26,0.0,.26]:detail(at+Vector3(side*(w*.5+.05),y,d*z),Vector3(.1,1.4,d*.15),glass)
		detail(at+Vector3(0,y-1.0,d*.5+.07),Vector3(w,.14,.13),trim)
	for x in [-.45,.45]:detail(at+Vector3(w*x,h*.5,d*.5+.08),Vector3(.28,h,.25),trim)
	detail(at+Vector3(w*.25,h+.55,-d*.20),Vector3(w*.17,.8,d*.2),frame)
	if shop:
		visual(at+Vector3(0,1.55,d*.5+.055),Vector3(w*.82,2.35,.12),glass)
		visual(at+Vector3(0,3.1,d*.5+.72),Vector3(w*.95,.25,1.6),Color(.73,.39,.19))
		detail(at+Vector3(0,1.05,d*.5+.13),Vector3(1.35,2.10,.16),frame)
		detail(at+Vector3(0,1.18,d*.5+.23),Vector3(1.08,1.7,.06),glass.lightened(.18))
		for x in [-.32,-.16,.16,.32]:detail(at+Vector3(w*x,1.55,d*.5+.14),Vector3(.11,2.45,.12),frame)
		for x in range(-4,5):detail(at+Vector3(w*x*.10,3.24,d*.5+.72),Vector3(w*.045,.04,1.6),Color(.88,.78,.56))
# Natural crowns and forked trunks are spatially batched by mesh and palette.
func organic(kind:String,p:Vector3,basis:Basis,c:Color)->void:
	var chunk:=Vector2i(floori(p.x/40.0),floori(p.z/40.0))
	var key:String="%s/%s/%s"%[str(chunk),kind,c.to_html()]
	if not organic_batches.has(key):organic_batches[key]={"origin":Vector3(chunk.x*40.0,0,chunk.y*40.0),"kind":kind,"color":c,"items":[]}
	var g:Dictionary=organic_batches[key];g.items.append(Transform3D(basis,p-Vector3(g.origin)));detail_count+=1
func branch(a:Vector3,b:Vector3,r:float,c:Color)->void:
	var direction:Vector3=(b-a).normalized();var axis:Vector3=Vector3.UP.cross(direction)
	var orient:=Basis.IDENTITY if axis.length_squared()<.0001 else Basis(axis.normalized(),Vector3.UP.angle_to(direction))
	organic("branch",(a+b)*.5,orient.scaled_local(Vector3(r*2,a.distance_to(b),r*2)),c)
func flush_organic()->void:
	var leaf:=SphereMesh.new();leaf.radius=.5;leaf.height=1.0;leaf.radial_segments=9;leaf.rings=5
	var limb:=CylinderMesh.new();limb.top_radius=.27;limb.bottom_radius=.5;limb.height=1;limb.radial_segments=7
	for g in organic_batches.values():
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=leaf if g.kind=="leaf" else limb;mm.instance_count=g.items.size()
		for i in range(g.items.size()):mm.set_instance_transform(i,g.items[i])
		var n:=MultiMeshInstance3D.new();n.multimesh=mm;n.material_override=mat(g.color);n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if OS.has_feature("mobile") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON;host.add_child(n);n.position=g.origin;decor.append(n)
	organic_batches.clear()
func tree(at:Vector3)->void:
	var rng:=RandomNumberGenerator.new();rng.seed=absi(hash(at))
	var height:float=rng.randf_range(4.8,7.2);var bark:=Color(.32,.24,.17)
	# A simple invisible trunk collider; visual trunk is tapered and branched.
	box(at+Vector3.UP*1.25,Vector3(.40,2.5,.40),bark)
	var body:Node3D=host.static_boxes.back().node
	body.get_child(1).hide()
	branch(at,at+Vector3.UP*(height*.80),.25,bark)
	var palette:Array[Color]=[Color(.19,.36,.16),Color(.26,.46,.19),Color(.35,.53,.23),Color(.43,.58,.27)]
	for i in range(8):
		var angle:float=float(i)*TAU/8.0+rng.randf_range(-.22,.22)
		var out:=Vector3(cos(angle),0,sin(angle));var end:Vector3=at+out*rng.randf_range(1.0,2.0)+Vector3.UP*(height*rng.randf_range(.61,.90))
		branch(at+Vector3.UP*(height*.38),end,.085,bark)
		for j in range(4):
			var p:Vector3=end+Vector3(rng.randf_range(-.75,.75),rng.randf_range(-.15,1.1),rng.randf_range(-.75,.75))
			var size:float=rng.randf_range(1.25,2.15)
			organic("leaf",p,Basis.IDENTITY.scaled(Vector3(size,size*rng.randf_range(.68,1.0),size)),palette[(i+j)%4])
	organic("leaf",at+Vector3.UP*height*.93,Basis.IDENTITY.scaled(Vector3(2.5,2.0,2.4)),palette[2])
func civic_places()->void:
	# Distinct neighborhoods with open walking areas instead of repeated towers.
	var cream:=Color(.77,.72,.63);var glass:=Color(.25,.43,.50);var brick:=Color(.59,.35,.26)
	visual(Vector3(-160,.035,-80),Vector3(62,.07,62),Color(.45,.51,.34))
	building(Vector3(-160,0,-94),32,18,9,brick,false)
	sign_at(Vector3(-160,4,-83),"COMMUNITY LIBRARY")
	for x in [-177.0,-143.0]:tree(Vector3(x,0,-70))
	for x in [-173.0,-147.0]:
		detail(Vector3(x,.09,-65),Vector3(11,.07,5),cream)
	visual(Vector3(160,.035,-80),Vector3(62,.07,62),Color(.45,.47,.45))
	building(Vector3(160,0,-94),38,17,7,cream,true)
	sign_at(Vector3(160,4,-83),"TRANSIT MARKET")
	for x in [139.0,151.0,163.0,175.0]:
		detail(Vector3(x,2.8,-69),Vector3(9,.23,5),Color(.19,.40,.42))
		for dx in [-4.0,4.0]:detail(Vector3(x+dx,1.4,-69),Vector3(.16,2.8,.16),glass)
	visual(Vector3(-160,.035,80),Vector3(62,.07,62),Color(.32,.45,.30))
	# Outdoor basketball court, lines and goals.
	visual(Vector3(-160,.075,80),Vector3(30,.045,17),Color(.29,.40,.45))
	for z in [72.0,88.0]:detail(Vector3(-160,.105,z),Vector3(29,.02,.11),cream)
	for x in [-174.5,-160.0,-145.5]:detail(Vector3(x,.105,80),Vector3(.11,.02,16),cream)
	for x in [-174.0,-146.0]:
		box(Vector3(x,1.7,80),Vector3(.22,3.4,.22),brick)
		detail(Vector3(x,3.2,80),Vector3(.13,1.1,1.8),cream)
	for x in [-180.0,-140.0]:tree(Vector3(x,0,96))
	sign_at(Vector3(-160,4,58),"COMMUNITY SPORTS COURT")
	destinations.append_array([Vector3(-160,0,-64),Vector3(160,0,-58),Vector3(-160,0,65)])
func build()->void:
	var road:=Color(.19,.22,.25);var pavement:=Color(.49,.49,.46);var grass:=Color(.36,.53,.31);var cream:=Color(.81,.76,.65)
	# 400m x 400m, orthogonal districts separated by broad streets.
	for x in [-120.0,-40.0,40.0,120.0]:
		visual(Vector3(x,.008,0),Vector3(12,.016,390),road)
		for z in range(-180,181,16):visual(Vector3(x,.020,z),Vector3(.15,.02,5),Color(.94,.86,.58))
	for z in [-120.0,-40.0,40.0,120.0]:
		for segment in [[-195.0,-126.0],[-114.0,-46.0],[-34.0,34.0],[46.0,114.0],[126.0,195.0]]:
			visual(Vector3((segment[0]+segment[1])*.5,.008,z),Vector3(segment[1]-segment[0],.016,12),road)
		for x in range(-180,181,16):
			if absf(fposmod(x+40.0,80.0))>8.0:visual(Vector3(x,.021,z),Vector3(5,.02,.15),Color(.94,.86,.58))
	for x in [-160.0,-80.0,0.0,80.0,160.0]:
		for z in [-160.0,-80.0,0.0,80.0,160.0]:
			var at:=Vector3(x,0,z)
			if (absf(x)==160.0 and absf(z)==80.0) or at==Vector3.ZERO or (x==80.0 and z==0.0) or (x==-80.0 and z==0.0) or (x==0.0 and z==80.0) or (x==0.0 and z==-80.0):continue
			visual(at+Vector3.UP*.035,Vector3(62,.07,62),pavement)
			for offset in [-16.0,16.0]:
				var seed:int=posmod(roundi(x*7+z*13+offset*5),23)
				var h:float=6.0+float(seed%7)*3.3
				var width:float=20.0+float(seed%4)*1.6;var depth:float=19.0+float(seed%5)*1.8
				var palette:Array[Color]=[cream,Color(.56,.38,.30),Color(.53,.64,.66),Color(.64,.61,.54),Color(.82,.83,.79)]
				building(at+Vector3(offset,0,-10),width,depth,h,palette[seed%5],seed%3!=0)
				if seed%3==0:detail(at+Vector3(offset,h+.8,-10),Vector3(width*.60,1.6,depth*.60),palette[seed%5].darkened(.18))
				if seed%3==1:
					for level in range(1,int(h/3.3)):detail(at+Vector3(offset,level*3.3-.8,depth*.5-9.4),Vector3(width*.85,.24,1.2),Color(.31,.34,.35))
			if posmod(roundi(x/80.0+z/80.0),3)!=0:tree(at+Vector3(-25,0,19))
			destinations.append(at+Vector3(0,0,19))
	# Central plaza, shops and park.
	visual(Vector3(0,.03,0),Vector3(62,.06,62),pavement);sign_at(Vector3(0,3,-14),"CENTRAL PLAZA")
	for x in [-18.0,-10.0,10.0,18.0]:bench(Vector3(x,0,-8));tree(Vector3(x,0,-13))
	for x in [-20.0,20.0]:building(Vector3(x,0,-24),14,10,7,cream,true)
	sign_at(Vector3(-20,4,-18),"CAFÉ");sign_at(Vector3(20,4,-18),"MARKET")
	destinations.append_array([Vector3(0,0,12),Vector3(-17,0,-5),Vector3(17,0,-5)])
	building(Vector3(0,0,23),18,10,6,Color(.44,.55,.66),true)
	sign_at(Vector3(0,4,29),"POLICE STATION")
	visual(Vector3(-80,.03,0),Vector3(62,.06,62),grass);sign_at(Vector3(-80,3,-25),"HOMER PARK")
	for x in [-100.0,-90.0,-70.0,-60.0]:tree(Vector3(x,0,-18));bench(Vector3(x,0,-12))
	for x in [-87.0,-73.0]:
		box(Vector3(x,.8,4),Vector3(4,1.6,4),Color(.83,.47,.22))
		box(Vector3(x,1.95,4),Vector3(4,.3,4),Color(.26,.61,.74))
	for i in range(6):box(Vector3(-90+i*3,.2+i*.11,12),Vector3(2,.4+i*.22,2),Color(.85,.66,.26))
	destinations.append(Vector3(-80,0,-8))
	# Pedestrian hierarchy: crosswalks at the intersections, continuous curb bands,
	# plaza promenade, small landscaped islands and street furniture.
	var stripe:=Color(.90,.89,.82);var metal:=Color(.22,.26,.28)
	for x in [-120.0,-40.0,40.0,120.0]:
		for z in [-120.0,-40.0,40.0,120.0]:
			for offset in range(-4,5,2):
				for side in [-1.0,1.0]:
					detail(Vector3(x+offset,.029,z+side*7.4),Vector3(1.1,.02,2.7),stripe)
					detail(Vector3(x+side*7.4,.029,z+offset),Vector3(2.7,.02,1.1),stripe)
		for side in [-1.0,1.0]:
			for z in [-160.0,-80.0,0.0,80.0,160.0]:
				detail(Vector3(x+side*6.2,.06,z),Vector3(.32,.12,60),pavement.lightened(.12))
				for k in [-20.0,20.0]:street_lamp(Vector3(x+side*8.5,0,z+k))
	for z in [-120.0,-40.0,40.0,120.0]:
		for side in [-1.0,1.0]:
			for x in [-160.0,-80.0,0.0,80.0,160.0]:detail(Vector3(x,.06,z+side*6.2),Vector3(60,.12,.32),pavement.lightened(.12))
	# A readable central square, with an open pedestrian axis and low planting beds.
	for i in range(-28,29,4):
		detail(Vector3(i,.065,0),Vector3(.07,.018,58),Color(.50,.52,.51))
		detail(Vector3(0,.065,i),Vector3(58,.018,.07),Color(.50,.52,.51))
	for x in [-24.0,24.0]:
		for z in [-2.0,12.0]:
			box(Vector3(x,.22,z),Vector3(3.6,.44,3.6),Color(.50,.49,.44))
			detail(Vector3(x,.46,z),Vector3(3.3,.08,3.3),grass)
			street_lamp(Vector3(x+3.0,0,z))
	for x in [-12.0,12.0]:
		for z in [9.0,17.0]:
			detail(Vector3(x,.55,z),Vector3(.48,1.1,.48),metal)
			detail(Vector3(x,1.12,z),Vector3(.58,.08,.58),Color(.38,.44,.45))
	# Park circulation, brightly colored playground frame and sand court.
	detail(Vector3(-80,.065,-3),Vector3(4,.05,49),pavement)
	detail(Vector3(-80,.065,-10),Vector3(49,.05,4),pavement)
	detail(Vector3(-80,.065,15),Vector3(19,.05,15),Color(.78,.69,.47))
	for x in [-85.0,-75.0]:
		for z in [15.0,19.0]:box(Vector3(x,1.65,z),Vector3(.20,3.3,.20),Color(.20,.48,.60))
		box(Vector3(x,3.3,17),Vector3(.24,.24,4.3),Color(.91,.57,.18))
		for offset in [-.9,.9]:
			detail(Vector3(x+offset,2.0,17),Vector3(.055,2.4,.055),metal)
			detail(Vector3(x+offset,.82,17),Vector3(.60,.10,.40),Color(.85,.45,.18))
	for x in [-14.0,-9.0,-4.0,4.0,9.0,14.0]:detail(Vector3(x,.035,33),Vector3(.10,.02,6),stripe)
	sign_at(Vector3(-80,3,9),"PLAYGROUND")
	# Raised pool has a true open interior over the native base floor.
	var water:=Color(.18,.62,.80,.85)
	for x in [66.0,94.0]:box(Vector3(x,1.5,0),Vector3(2,3,32),pavement)
	for z in [-15.0,15.0]:box(Vector3(80,1.5,z),Vector3(26,3,2),pavement)
	for i in range(10):box(Vector3(80,0.15*(i+1),20-i*.45),Vector3(5,.30*(i+1),.45),pavement)
	visual(Vector3(80,2.65,0),Vector3(26,.035,28),water);sign_at(Vector3(80,4,-17),"AQUATIC TEST POOL")
	# Fictional test arenas, deliberately stylized.
	visual(Vector3(0,.03,80),Vector3(62,.06,62),Color(.35,.36,.40));sign_at(Vector3(0,4,56),"PHYSICS TEST ARENA")
	box(Vector3(0,1.4,80),Vector3(1.8,2.8,1.8),Color(.26,.28,.31))
	hammer=Node3D.new();host.add_child(hammer);hammer.position=Vector3(0,1.45,80);decor.append(hammer)
	visual(Vector3(4.7,0,0),Vector3(9.4,.40,.45),Color(.91,.61,.13),hammer)
	visual(Vector3(9.4,0,0),Vector3(2.8,2.3,2.8),Color(.27,.30,.34),hammer)
	for x in [-15.0,15.0]:box(Vector3(x,.5,80),Vector3(.6,1,28),Color(.85,.64,.18))
	for x in [-13.0,13.0]:box(Vector3(x,2,-80),Vector3(2,4,28),pavement)
	for z in [-93.0,-67.0]:box(Vector3(0,2,z),Vector3(24,4,2),pavement)
	for x in range(-10,11,4):
		for z in range(-90,-69,4):
			var m:=MeshInstance3D.new();var cone:=CylinderMesh.new();cone.top_radius=0;cone.bottom_radius=.7;cone.height=2.2;cone.radial_segments=8;m.mesh=cone;m.material_override=host._material(Color(.36,.39,.43));host.add_child(m);m.position=Vector3(x,1.1,z);decor.append(m)
	for i in range(10):box(Vector3(0,.2*(i+1),-60-i*.6),Vector3(4,.4*(i+1),.6),pavement)
	sign_at(Vector3(0,5,-94),"OBSTACLE PIT")
	# Large stunt ramps in the southern district.
	for x in [-80.0,80.0]:
		for i in range(12):box(Vector3(x,.6*(i+1),80+i*3),Vector3(12,1.2*(i+1),3),Color(.45,.51,.57))
		sign_at(Vector3(x,17,115),"STUNT TOWER")
	civic_places()
	RadicalPark.city_district(self)
	flush_details()
	flush_organic()
func street_lamp(at:Vector3)->void:
	detail(at+Vector3.UP*2.35,Vector3(.12,4.7,.12),Color(.26,.29,.32))
	detail(at+Vector3(.38,4.65,0),Vector3(.88,.13,.18),Color(.26,.29,.32))
	detail(at+Vector3(.68,4.57,0),Vector3(.38,.09,.23),Color(.95,.89,.65))
func tick(dt:float)->void:
	age+=dt
	if is_instance_valid(hammer):hammer.rotation.y=age*0.85
	if age>=next_lod and host.cam!=null:
		next_lod=age+.5
		for n in decor:
			if is_instance_valid(n):n.visible=n.global_position.distance_squared_to(host.cam.global_position)<(95.0*95.0 if OS.has_feature("mobile") else 180.0*180.0)
	if age>=next_dispatch:
		next_dispatch=age+3.0
		_dispatch()
	if age<next_hazard:return
	next_hazard=age+.12
	for id in host.agents:
		var p:Vector3=host.runtime.center(id)
		if p.x>67 and p.x<93 and absf(p.z)<14 and p.y<2.6 and host.sandbox._alive(id):
			pools[id]=float(pools.get(id,0.0))+.12
			if pools[id]>6.0:host.sandbox.brain._damage(id,1.5,-1,p,false,-1,true)
		else:pools.erase(id)
		if age<float(cooldown.get(id,0.0)):continue
		if is_instance_valid(hammer) and p.distance_to(hammer.to_global(Vector3(9.4,0,0)))<1.7:
			var direction:Vector3=Vector3(p.x,0,p.z-80).normalized().cross(Vector3.UP)
			host.sandbox.brain.living.motion.physical_interrupt(id)
			host.runtime.impulse(id,10,p,(direction+Vector3.UP*.22)*95.0);cooldown[id]=age+1.0
		elif absf(p.x)<11 and p.z>-92 and p.z<-68 and p.y<1.8 and host.sandbox._alive(id):
			host.sandbox.brain._damage(id,10.0,-1,p,true,-1,true);cooldown[id]=age+1.0

func _dispatch()->void:
	if host.sandbox==null or not host.sandbox.ai_enabled or host.session_mode in [3,4] or (host.lan!=null and (host.lan.ready_for_clients or host.lan.world_ready)):return
	var living=host.sandbox.brain.living
	if not living.enabled:return
	for e in living.incidents:
		if e.closed or int(e.severity)<2 or dispatched.has(e.id) or living.brain.time-float(e.last)<2.0:continue
		if e.assigned.size()>=2:continue
		var available:=0
		for id in living.profiles:
			if living.is_officer(id) and host.sandbox._alive(id) and not living.vehicles.owns(id) and int(living.profiles[id].incident)<0:available+=1
		if available>0:continue
		var station:=Vector3(-12,0,31)
		if host.agents.size()>=host.MAX_AGENTS-2:continue
		var previous:int=host.selected
		var new_id:int=host.sandbox.spawn("Smart Cop",station)
		if new_id>=0:
			dispatched[e.id]=true
			if dispatched.size()>64:dispatched.erase(dispatched.keys()[0])
			if living.vehicles.candidate(station)==null and host._can_add_prop(5):host._spawn_prop("Police cruiser",station+Vector3(4,0,2))
		if host.agents.has(previous):host.selected=previous
		break
