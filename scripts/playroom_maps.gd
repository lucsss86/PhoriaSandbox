extends "res://scripts/expanded_playroom.gd"
## Authored obstacle campuses sharing Playroom's exact grid materials/collision helpers.
const FLOOR_EXTENT=280.0
const NAMES:Array[String]=["Cascade Foundry","Spiral Observatory","Canal Laboratories","Freight Gauntlet","Skybridge Citadel","Quarry Descent","Plinko Pavilion","Momentum Works"]
const DESCRIPTIONS={
 "Cascade Foundry":"Three cascading terraces, spillways, a stair tower and beam practice routes.",
 "Spiral Observatory":"A four-level spiral ascent around an observation tower with alternate ramps.",
 "Canal Laboratories":"Raised laboratories, dry canals, service tunnels and cross-channel balance routes.",
 "Freight Gauntlet":"Container stacks, warehouse lanes, loading ramps and overhead gantries.",
 "Skybridge Citadel":"Nine roof towers connected by bridges, slopes, stairs and long drops.",
 "Quarry Descent":"Six quarry terraces with switchbacks, ledges and a deep central runout.",
 "Plinko Pavilion":"Three peg chambers with different patterns, roof access and open exits.",
 "Momentum Works":"Parallel gravity ramps, banked runouts, jump decks and precision obstacles."}
func build(which:String="Cascade Foundry")->void:
	match which:
		"Cascade Foundry":_cascade()
		"Spiral Observatory":_spiral()
		"Canal Laboratories":_canals()
		"Freight Gauntlet":_freight()
		"Skybridge Citadel":_citadel()
		"Quarry Descent":_quarry()
		"Plinko Pavilion":_pavilion()
		"Momentum Works":_momentum()
	_practice_routes()
	# Forecourt x=-2..11,z=10..28 is deliberately clear for NPC/player spawns.
	for x in [-13.0,16.0]:
		solid("SpawnMarker",Vector3(x,.08,13),Vector3(.8,.16,5),orange)
func _stairs(label:String,at:Vector3,count:int=32,w:float=5.0,rise:float=.2,tread:float=.38,axis:Vector3=Vector3.FORWARD)->void:
	for i in range(count):
		var ht:float=(i+1)*rise;var p:Vector3=at+axis*(i+.5)*tread
		var wh:Vector3=Vector3(w,ht,tread) if absf(axis.z)>.5 else Vector3(tread,ht,w)
		solid(label+"Step",Vector3(p.x,at.y+ht*.5,p.z),wh,light)
		for side in [-1.0,1.0]:
			var guard:Vector3=p+Vector3(-axis.z,0,axis.x)*side*(w*.5+.18)
			var size:Vector3=Vector3(.3,ht+.7,tread) if absf(axis.z)>.5 else Vector3(tread,ht+.7,.3)
			solid(label+"Guard",Vector3(guard.x,at.y+(ht+.7)*.5,guard.z),size,orange)
func _roof(label:String,x:float,z:float,w:float,d:float,y:float)->void:
	solid(label+"Core",Vector3(x,(y-.3)*.5,z),Vector3(w-.7,y-.3,d-.7),gray)
	deck(label+"Roof",x,z,w,d,y,light,.3)
	for side in [-1.0,1.0]:
		solid(label+"Rail",Vector3(x+side*(w*.5-.18),y+.4,z),Vector3(.3,.8,d*.65),orange)
func _practice_routes()->void:
	# Different heights, toppling props, narrow beams and broad safe landing pads.
	for lane in range(3):
		for i in range(8):
			var height:float=.45+(i%4)*(.3+lane*.18)
			solid("PracticeBlock",Vector3(-38+lane*8,height*.5,8+i*4.5),Vector3(3.6-lane*.5,height,2.8),gray if i%3==0 else light)
	for i in range(5):
		deck("PrecisionBeam",36+i*5,30,1.0+i*.18,13,1.2+i*.8,dark,.35)
		for z in [25.0,35.0]:solid("BeamLeg",Vector3(36+i*5,(1+i*.8)*.5,z),Vector3(.65,1+i*.8,.65),orange)
	deck("DropLanding",46,51,26,12,.4,gray,.4)
	wedge("PracticeBank",Vector3(46,.02,64),Vector3(46,3,57),14,light)
	for i in range(8):
		solid("PracticeWall",Vector3(-58+i*7,.6+(i%3)*.35,50),Vector3(.6,1.2+(i%3)*.7,6),orange if i%2 else gray)
func _cascade()->void:
	for i in range(3):
		var y:float=6+i*6;var z:float=-20-i*24
		_roof("Terrace",0,z,45,18,y)
		wedge("TerraceRamp",Vector3(-10 if i%2==0 else 10,y-6,z+28),Vector3(-10 if i%2==0 else 10,y,z+9),9,light)
		for x in [-31.0,31.0]:
			_roof("SpillwayTower",x,z,10,12,y+3)
			wedge("Spillway",Vector3(x,.02,z+14),Vector3(x,y+3,z-6),6,dark)
		bridge_x("TerraceAccess",-26,-22,z,y,3)
		bridge_x("TerraceAccess",22,26,z,y,3)
	_stairs("FoundryAscent",Vector3(-48,0,-5),60,6,.3,.7)
	_roof("StairTower",-48,-53,13,12,18)
	bridge_x("UpperTraverse",-41.5,-22.5,-52,18,3)
	for i in range(14):solid("RunoutBaffle",Vector3(-20+(i%7)*6,.7,-90+(i/7)*8),Vector3(2,1.4,2),orange)
func _spiral()->void:
	# Clockwise square switchback, with flat landings between each ascent.
	for i in range(4):
		var y:float=4.8+i*4.8
		bridge_x("NorthOrbit",-29,29,-70,y,5)
		bridge_x("SouthOrbit",-29,29,-24,y,5)
		bridge_z("WestOrbit",-70,-24,-29,y,5)
		bridge_z("EastOrbit",-70,-24,29,y,5)
		var x:float=-38 if i%2==0 else 38
		var start_z:float=-6.0 if i==0 else -24.0
		_stairs("SpiralAscent",Vector3(x,y-4.8,start_z),24,4,.2,.75)
		bridge_x("SpiralLanding",minf(x,x*.763),maxf(x,x*.763),start_z-19.5,y,3)
		if i>0:bridge_x("SpiralEntry",minf(x,x*.763),maxf(x,x*.763),start_z+1.5,y-4.8,3)
		for px in [-29.0,29.0]:
			for pz in [-70.0,-24.0]:solid("OrbitPillar",Vector3(px,y*.5,pz),Vector3(1.2,y,1.2),gray)
	_roof("ObservationTower",0,-47,16,16,29)
	wedge("ObservationAccess",Vector3(-29,19.2,-50),Vector3(0,29,-50),5,light)
	deck("Lookout",0,-47,25,25,29,light)
	for i in range(10):solid("RooftopLedge",Vector3(-10+i*2.2,29.45,-38),Vector3(1,.9,.7),orange)
	wedge("OuterDescent",Vector3(48,.02,0),Vector3(48,19.2,-70),9,gray)
	bridge_x("DescentLink",29,48,-70,19.2,4)
func _canals()->void:
	for x in [-48.0,-16.0,16.0,48.0]:
		for row in range(3):
			var z:float=-20-row*28;var y:float=3+row*3
			_roof("Laboratory",x,z,20,20,y)
			for i in range(5):solid("LabBaffle",Vector3(x-7+i*3.5,y+.5,z-6),Vector3(.5,1,5),orange)
		if x<40:bridge_x("CanalCrossing",x+10,x+22,-20,3,3)
		wedge("LabEntry",Vector3(x,.02,-1),Vector3(x,3,-10),7,light)
	for row in range(3):
		var z:float=-34-row*28
		for x in [-32.0,0.0,32.0]:
			solid("CanalWall",Vector3(x,1.1,z),Vector3(1,2.2,22),dark)
			bridge_z("ServiceBridge",z-10,z+8,x+6,5+row*3,1.8)
		_stairs("ServiceStairs",Vector3(-62,0,z+10),20,3,.2,.4)
	for i in range(9):deck("CanalStep",-55+i*13,-104,6,4,1+(i%3)*.75,light)
func _freight()->void:
	for row in range(4):
		var z:float=-18-row*24
		for col in range(6):
			var x:float=-48+col*19;var levels:int=1+(row+col)%3
			for level in range(levels):
				solid("Container",Vector3(x,1.7+level*3.4,z),Vector3(13,3.2,9),gray if (col+level)%2 else light)
				for side in [-1.0,1.0]:solid("ContainerEdge",Vector3(x+side*6.3,1.7+level*3.4,z),Vector3(.25,3.2,9),orange)
		_roof("LoadingGantry",0,z-8,112,4,12)
		wedge("LoadingRamp",Vector3(-58,.02,z+10),Vector3(-48,3.4,z),6,light)
		for x in [-53.0,53.0]:solid("GantryPost",Vector3(x,6,z-8),Vector3(1,12,1),dark)
	_stairs("FreightStairs",Vector3(62,0,-2),48,5,.25,.7)
	bridge_z("FreightSkywalk",-90,-35.6,62,12,3)
	bridge_x("FreightLink",50,62,-50,12,3)
func _citadel()->void:
	for row in range(3):
		for col in range(3):
			var x:float=-42+col*42;var z:float=-25-row*38;var y:float=8+(row+col)*4
			_roof("CitadelTower",x,z,19,19,y)
			if col<2:slope_deck("RisingBridge",Vector3(x+9.5,y,z),Vector3(x+32.5,y+4,z),4,light)
			if row<2:slope_deck("RisingBridge",Vector3(x,y,z-9.5),Vector3(x,y+4,z-28.5),4,gray)
			for i in range(5):solid("RoofTeeth",Vector3(x-7+i*3.5,y+.5,z+8.5),Vector3(1,1,1),orange)
	wedge("CitadelEntry",Vector3(-42,.02,0),Vector3(-42,8,-15.5),10,light)
	_stairs("CitadelStairs",Vector3(0,0,0),40,6,.3,.38)
	wedge("CitadelRunout",Vector3(62,.02,4),Vector3(62,24,-101),9,dark)
	bridge_x("CitadelRunoutAccess",51.5,62,-101,24,4)
func _quarry()->void:
	for row in range(6):
		var z:float=-12-row*16;var y:float=3+row*3
		for x in [-45.0,45.0]:
			_roof("QuarryTerrace",x,z,23,15,y)
			for i in range(4):solid("QuarryTooth",Vector3(x-8+i*5,y+.4,z-6),Vector3(2,.8,2),orange)
		wedge("Switchback",Vector3(-45 if row%2==0 else 45,y-3,z+16),Vector3(-45 if row%2==0 else 45,y,z),9,gray)
		if row%2==1:bridge_x("QuarryCrossing",-33.5,33.5,z,y,2.5)
	wedge("CentralScree",Vector3(0,.02,-4),Vector3(0,21,-108),25,light)
	_roof("QuarryCrown",0,-113,124,9,21)
	for i in range(18):solid("RunoutLedge",Vector3(-24+(i%6)*9,.25+(i/6)*.4,1+(i/6)*3),Vector3(3,.5+(i/6)*.8,1.5),dark)
	_stairs("QuarryExit",Vector3(-65,0,0),70,4,.3,.9)
	bridge_z("QuarryCrownAccess",-113,-63,-65,21,3)
	bridge_x("QuarryCrownLink",-65,-62,-113,21,3)
func _chamber(x:float,z:float,rows:int,height:float,wide:float)->void:
	_roof("PegRoof",x,z-4,wide+4,5,height+1)
	solid("PegBack",Vector3(x,height*.5+2,z-2),Vector3(wide,height,.5),dark)
	for side in [-1.0,1.0]:solid("PegSide",Vector3(x+side*(wide*.5+.2),height*.5+2,z),Vector3(.4,height,4.4),orange)
	var front:=solid("PegGlass",Vector3(x,height*.5+2,z+2.1),Vector3(wide,height,.15),glass)
	front.get_child(1).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for row in range(rows):
		var n:int=4 if row%2==0 else 3
		for i in range(n):peg("PavilionPeg",Vector3(x+(i-(n-1)*.5)*(wide/4.3),height+1-row*(height-2)/rows,z),.24+(row%3)*.05,3.8)
	deck("PegRunout",x,z+6,wide+5,7,.12,light,.12)
	wedge("PegAccess",Vector3(x-10,.02,z+16),Vector3(x-10,height+1,z-4),5,gray)
	bridge_x("PegEntry",x-10,x,z-4,height+1,3)
func _pavilion()->void:
	_chamber(-42,-34,7,18,12)
	_chamber(0,-63,10,27,15)
	_chamber(42,-34,8,21,13)
	slope_deck("PavilionWestLink",Vector3(-42,19,-38),Vector3(0,28,-67),4,light)
	slope_deck("PavilionEastLink",Vector3(0,28,-67),Vector3(42,22,-38),4,light)
	_stairs("PavilionGrandStair",Vector3(-62,0,-10),64,6,.3,.65)
	bridge_x("PavilionStairExit",-68,-62,-53.6,19.2,4)
	bridge_z("PavilionStairWalk",-53.6,-38,-68,19.2,4)
	bridge_x("PavilionLanding",-68,-42,-38,19.2,4)
	for i in range(9):solid("PavilionScatter",Vector3(-28+i*7,.6,-7+(i%2)*3),Vector3(1.5,1.2,1.5),orange)
func _momentum()->void:
	for i in range(5):
		var x:float=-52+i*25;var height:float=12+i*4
		wedge("GravitySlope",Vector3(x,.02,-6),Vector3(x,height,-65),13,light if i%2 else gray)
		_roof("StartDeck",x,-73,17,16,height)
		wedge("RunoutBank",Vector3(x,.02,-3),Vector3(x,4+i*.5,5),13,dark)
		for j in range(5):solid("LaneBump",Vector3(x,(j%2)*.25+.2,-20-j*7),Vector3(4,.4+(j%2)*.5,1.2),orange)
		for side in [-1.0,1.0]:solid("LaneEntryGuard",Vector3(x+side*7,height+.6,-73),Vector3(.4,1.2,14),orange)
	for i in range(4):slope_deck("StartDeckLink",Vector3(-43.5+i*25,12+i*4,-73),Vector3(-35.5+i*25,16+i*4,-73),4,light)
	_stairs("MomentumAccess",Vector3(-68,0,-11),60,5,.2,.9)
	bridge_x("MomentumLanding",-68,-60.5,-65,12,3)
	for i in range(12):deck("BalanceIslands",-54+i*9,-98,3.4,8,2+(i%4)*2,gray)

# Same visible eight-sided pegs, but triangulate each cap as a six-triangle
# rim fan instead of redundant center/degenerate triangles from CylinderMesh.
# This keeps all Pavilion collisions below the existing 6,144-triangle bridge cap.
func peg(label:String,p:Vector3,r:float,length:float)->void:
	super.peg(label,p,r,length)
	var ring_bottom:Array[Vector3]=[];var ring_top:Array[Vector3]=[]
	for i in range(8):
		var angle:float=TAU*float(i)/8.0
		ring_bottom.append(Vector3(cos(angle)*r,-length*.5,sin(angle)*r))
		ring_top.append(Vector3(cos(angle)*r,length*.5,sin(angle)*r))
	var triangles:=PackedVector3Array()
	for i in range(8):
		var next:int=(i+1)%8
		triangles.append_array(PackedVector3Array([ring_bottom[i],ring_top[i],ring_top[next],ring_bottom[i],ring_top[next],ring_bottom[next]]))
	for i in range(1,7):
		triangles.append_array(PackedVector3Array([ring_bottom[0],ring_bottom[i],ring_bottom[i+1],ring_top[0],ring_top[i+1],ring_top[i]]))
	h.static_boxes.back()["native_triangles"]=triangles
