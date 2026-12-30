extends RefCounted
## Bind VRM roles to actual glTF node indices, independent of translated names.
const ROLES = ["hips","leftUpperLeg","leftLowerLeg","leftFoot","rightUpperLeg","rightLowerLeg","rightFoot","spine","chest","","upperChest","neck","head","leftShoulder","leftUpperArm","leftLowerArm","leftHand","rightShoulder","rightUpperArm","rightLowerArm","rightHand"]
const CORE = {"下半身":0,"上半身":7,"上半身2":9,"上半身3":10,"首":11,"頭":12,"koshi":0,"kahanshin":0,"jouhanshin":7,"jouhanshin2":9,"kubi":11,"atama":12}
const LIMB = {"足":1,"脚":1,"ひざ":2,"膝":2,"足首":3,"肩":13,"腕":14,"ひじ":15,"肘":15,"手首":16,"ashi":1,"hiza":2,"ashikubi":3,"kata":13,"ude":14,"hiji":15,"tekubi":16,"legup":1,"leglow":2,"armup":14,"armlow":15,"uparm":14,"loarm":15,"upleg":1,"loleg":2}
static func role(label:String)->int:
	var s:=label.to_lower().get_slice(":",label.count(":")).replace("２","2").replace("３","3")
	var suffix:=s.rfind("_")
	if suffix>0 and s.substr(suffix+1).is_valid_int() and s.substr(suffix+1).length()>1:s=s.left(suffix)
	s=s.replace("_","").replace(" ","").replace(".","").replace("-","").trim_prefix("def").trim_prefix("jbip")
	if CORE.has(s):return CORE[s]
	for side in ["左","右","hidari","migi","left","right","l","r"]:
		var stem:=s.trim_prefix(side) if s.begins_with(side) else s.trim_suffix(side)
		if stem==s or not LIMB.has(stem):continue
		var r:int=LIMB[stem]
		return r+(0 if side in ["左","hidari","left","l"] else (3 if r<7 else 4))
	return -1

static func attach(state:GLTFState,meta:Dictionary)->void:
	var ext=meta.get("extensions",{})
	if not ext is Dictionary:return
	for key in ["VRMC_vrm","VRM"]:
		if not ext.get(key) is Dictionary:continue
		var human=ext[key].get("humanoid")
		if not human is Dictionary:continue
		var entries=human.get("humanBones")
		if not (entries is Dictionary or entries is Array):continue
		var nodes:Dictionary={}
		for item in entries:
			var entry=item if entries is Array else entries[item]
			if not entry is Dictionary:continue
			var label=entry.get("bone") if entries is Array else item
			var idx=entry.get("node")
			if not label is String or label.is_empty() or typeof(idx) not in [TYPE_FLOAT,TYPE_INT]:continue
			var r:=ROLES.find(label)
			if r>=0 and idx>=0 and idx==int(idx):nodes[int(idx)]=r
		var gltf_nodes:=state.get_nodes()
		var skeletons:=state.get_skeletons()
		for sid in skeletons.size():
			var skin:GLTFSkeleton=skeletons[sid]
			var sk:Skeleton3D=skin.get_godot_skeleton()
			if sk==null or sk.has_meta("human_roles"):continue
			# Import can leave godot_bone_node empty. Use the importer's
			# unique node names, scoped to this skeleton, even for duplicate labels.
			var mapped:Dictionary={}
			for idx in nodes:
				if idx>=gltf_nodes.size() or gltf_nodes[idx].get_skeleton()!=sid:continue
				var bone:=sk.find_bone(gltf_nodes[idx].resource_name)
				if bone>=0:mapped[nodes[idx]]=bone
			if mapped.has(0) and mapped.size()>=4:sk.set_meta("human_roles",mapped)

# Recover an unlabeled knee or elbow only between two verified ends.
# Require a unique internal pivot to half the limb, ignoring roll helpers.
static func bridge(sk:Skeleton3D,known:Dictionary,mapper:GDScript)->Array:
	var found:Array=[]
	for r in [2,5,15,19]:
		if known.has(r) or not known.has(r-1) or not known.has(r+1):continue
		var a:int=known[r-1]
		var b:int=known[r+1]
		var start:=sk.get_bone_global_rest(a).origin
		var span:=sk.get_bone_global_rest(b).origin-start
		if span.length_squared()<1e-10:continue
		var i:=sk.get_bone_parent(b)
		var candidate:=-1
		var count:=0
		while i>=0 and i!=a and count<16:
			count+=1
			var p:=sk.get_bone_global_rest(i).origin-start
			var fraction:=p.dot(span)/span.length_squared()
			if fraction>.28 and fraction<.72 and not mapper.auxiliary(str(sk.get_bone_name(i))) and not i in known.values():
				if candidate!=-1:
					candidate=-1
					break
				candidate=i
			i=sk.get_bone_parent(i)
		if i==a and candidate>=0:
			known[r]=candidate
			found.append({"role":r,"bone":str(sk.get_bone_name(candidate)),"method":"chain"})
	return found
