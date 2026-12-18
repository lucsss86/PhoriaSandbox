extends RefCounted
## Authoring profile for the native state's layered binding table.
## The existing native state machine selects the row; no host physics loop.
const STATES = ["Idle", "Disturbed", "Airborne", "Fallen", "Get-up"]
const LANES = ["Attention", "Left arm placement", "Right arm placement", "Left brace", "Right brace", "Shield", "Balance recovery", "Windmill", "Ledge grab"]
const MAX_NODES = 128
const MAX_DEPTH = 8

static func default_profile() -> Dictionary:
	var children: Array = []
	for i in LANES.size():
		children.append({"kind":"behavior","name":LANES[i],"lane":i,"weight":1.0})
	var roots: Array = []
	for state in STATES:
		var row:Array=children.duplicate(true)
		if state!="Airborne":row[7].weight=0.0
		roots.append({"kind":"group","name":state,"weight":1.0,"children":row})
	return {"version":2,"states":roots}

static func _walk(node: Variant, row: Array, inherited: float, depth: int, count: Array) -> bool:
	if not node is Dictionary or depth > MAX_DEPTH:
		return false
	count[0] += 1
	if count[0] > MAX_NODES or not node.get("name") is String or str(node.name).length() > 80:
		return false
	var w: Variant = node.get("weight")
	if not (w is int or w is float) or not is_finite(float(w)) or float(w) < 0.0 or float(w) > 1.0:
		return false
	var effective: float = inherited * float(w)
	if node.get("kind") == "native":
		return node.get("params",{}) is Dictionary
	if node.get("kind") == "behavior":
		var lane: Variant = node.get("lane")
		# JSON numbers are floats; accept exact integer IDs only.
		if not (lane is int or lane is float) or not is_finite(float(lane)) or float(lane) != floorf(float(lane)) or float(lane) < 0 or float(lane) >= LANES.size():
			return false
		row[int(lane)] = maxf(float(row[int(lane)]),effective)
		return true
	if node.get("kind") != "group" or not node.get("children") is Array:
		return false
	for child in node.children:
		if not _walk(child,row,effective,depth+1,count):
			return false
	return true

static func compile(profile: Variant) -> PackedFloat32Array:
	if not profile is Dictionary or (profile.get("version") != 1 and profile.get("version") != 2) or not profile.get("states") is Array or profile.states.size() != STATES.size():
		return PackedFloat32Array()
	var result := PackedFloat32Array()
	var count: Array = [0]
	for root in profile.states:
		if not root is Dictionary or root.get("kind") != "group":
			return PackedFloat32Array()
		var row: Array = []
		row.resize(LANES.size())
		row.fill(0.0)
		if profile.version==1:row[7]=1.0;row[8]=1.0
		if not _walk(root,row,1.0,0,count):
			return PackedFloat32Array()
		if result.size()/LANES.size()!=2:row[7]=0.0
		result.append_array(PackedFloat32Array(row))
	return result


static func _native_nodes(node:Dictionary, inherited:float, row:Array)->void:
	var weight:float=inherited*float(node.weight)
	if weight<=0.0:return
	if node.kind=="native":
		row.append({"name":node.name,"params":node.get("params",{})})
	elif node.kind=="group":
		for child in node.children:_native_nodes(child,weight,row)

static func program(profile:Dictionary)->String:
	var rows:Array=[]
	for root in profile.states:
		var row:Array=[]
		_native_nodes(root,1.0,row)
		if rows.size()!=2:row=row.filter(func(n):return n.name!="armsWindmillAdaptive")
		rows.append(row)
	return JSON.stringify(rows)
