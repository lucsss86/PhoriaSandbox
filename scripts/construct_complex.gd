extends RefCounted
# Open courtyards, traversable buildings, upper floors, bridge and physical test spaces.
static func build(h,canal:bool)->void:
	var concrete:Material=h._material(Color(0.65,0.66,0.63))
	var trim:Material=h._material(Color(0.28,0.33,0.36))
	var brick:Material=h._material(Color(0.50,0.34,0.27))
	var deck:Material=h._material(Color(0.80,0.77,0.67))
	var grass:Material=h._material(Color(0.33,0.48,0.32))
	var water:Material=h._material(Color(0.25,0.48,0.57))
	# Keep the origin and central arena open. Walkable platforms sit above the base floor.
	h._box_static(Vector3(0,0.05,-3),Vector3(28,0.10,34),deck,true)
	for side in [-1,1]:
		var x:float=side*22.0
		h._box_static(Vector3(x,0.06,6),Vector3(12,0.12,15),grass,true)
		# Warehouse with open bays, real interior, second storey and accessible roof.
		h._box_static(Vector3(x,2.1,-22),Vector3(16,4.2,0.45),brick,true)
		for dx in [-7.8,7.8]:h._box_static(Vector3(x+dx,2.1,-13),Vector3(0.4,4.2,18),concrete,true)
		for dx in [-6.0,0.0,6.0]:h._box_static(Vector3(x+dx,1.85,-4.2),Vector3(0.8,3.7,0.65),brick,true)
		h._box_static(Vector3(x,3.9,-13),Vector3(16,0.35,18),concrete,true)
		h._box_static(Vector3(x,7.5,-20),Vector3(16,0.4,4),concrete,true)
		for dx in [-7.8,7.8]:
			# Leave the bridge and exterior stair doors open at z=-13.
			h._box_static(Vector3(x+dx,5.7,-18.5),Vector3(0.35,3.4,7),brick,true)
		for k in range(19):
			var y:float=0.215*(k+1)
			h._box_static(Vector3(x+side*10,y*0.5,-4.5-k*0.48),Vector3(2.5,y,0.48),concrete,true)
		h._box_static(Vector3(x+side*9.2,4,-13.4),Vector3(3.5,0.25,2.1),deck,true)
		for k in range(17):
			var y:float=4.1+0.20*(k+1)
			h._box_static(Vector3(x+5.7,y-0.10,-12-k*0.47),Vector3(2.0,0.2,0.48),concrete,true)
		for zz in [-21.8,-4.3]:h._box_static(Vector3(x,4.55,zz),Vector3(15.5,0.95,0.18),trim,true)
		# Small obstacle yard and overlooks.
		for i in range(5):
			var ht:float=0.45+float(i%3)*0.45
			h._box_static(Vector3(x+side*9,ht/2,12+i*3),Vector3(2.2,ht,1.4),concrete,true)
	# Elevated bridge; solid columns and rails with room below.
	h._box_static(Vector3(0,3.9,-13),Vector3(28,0.30,3.6),deck,true)
	for z in [-14.7,-11.3]:h._box_static(Vector3(0,4.5,z),Vector3(28,0.85,0.15),trim,true)
	for x in [-10.0,10.0]:h._box_static(Vector3(x,1.9,-13),Vector3(1.0,3.8,1.0),concrete,true)
	# Height test: stepped tower + connected observation decks.
	for i in range(32):
		var y:float=0.25*(i+1)
		h._box_static(Vector3(0,y/2,-28-i*0.43),Vector3(3.6,y,0.43),concrete,true)
	h._box_static(Vector3(0,7.9,-46),Vector3(14,0.35,9),deck,true)
	for x in [-6.0,6.0]:h._box_static(Vector3(x,3.8,-46),Vector3(1.2,7.6,1.2),trim,true)
	for x in [-6.9,6.9]:h._box_static(Vector3(x,8.5,-46),Vector3(0.2,0.9,9),trim,true)
	if canal:
		# A dry canal / water-colored test floor, flanked by walkable raised banks.
		h._box_static(Vector3(0,0.08,31),Vector3(14,0.14,25),water,true)
		for side in [-1,1]:
			h._box_static(Vector3(side*10,1.05,31),Vector3(6,2.1,25),concrete,true)
			for i in range(10):
				var y:float=0.21*(i+1)
				h._box_static(Vector3(side*(6.9+i*0.48),y/2,20),Vector3(0.48,y,3),deck,true)
		h._box_static(Vector3(0,2.05,35),Vector3(14,0.3,4),deck,true)
	else:
		# Open combat/building court with covered side platforms.
		for side in [-1,1]:
			h._box_static(Vector3(side*10,0.6,26),Vector3(7,1.2,13),concrete,true)
			for j in range(6):
				var y:float=0.20*(j+1)
				h._box_static(Vector3(side*10,y/2,17+j*0.45),Vector3(3,y,0.45),deck,true)
