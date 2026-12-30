extends Node
const Mods=preload("res://scripts/creator_mods.gd")
const I=Mods.Intelligence
const SOURCE=["pelvis","thigh_l","calf_l","foot_l","thigh_r","calf_r","foot_r","spine_01","spine_02","","spine_03","neck_01","head","clavicle_l","upperarm_l","lowerarm_l","hand_l","clavicle_r","upperarm_r","lowerarm_r","hand_r"]
const JP=["下半身","左足","左ひざ","左足首","右足","右膝","右足首","上半身","上半身２","","上半身３","首","頭","左肩","左腕","左ひじ","左手首","右肩","右腕","右肘","右手首"]
var failures:=0
func check(ok:bool,label:String):
	print(label," ",ok)
	if not ok:failures+=1
func variant_bytes(src:PackedByteArray,mode:String)->PackedByteArray:
	var end:=20+src.decode_u32(12)
	var meta:Dictionary=JSON.parse_string(src.slice(20,end).get_string_from_utf8())
	meta.erase("animations")
	var modern:Dictionary={}
	var old:Array=[]
	for i in meta.nodes.size():
		var node:Dictionary=meta.nodes[i]
		var r:=SOURCE.find(node.get("name","?"))
		if node.has("mesh"):node.name="Body_Dress"
		if r<0 or r==9:continue
		var label:String=I.Human.ROLES[r]
		modern[label]={"node":i}
		old.append({"bone":label,"node":i})
		node.name="joint"+str(i) if mode.begins_with("vrm") or (mode=="partial" and r in [2,15]) else JP[r]
		if mode=="stylized":
			if r==12:node.scale=[1.45,1.45,1.45]
			if r in [1,4]:node.scale=[1.18,1.18,1.18]
			if r in [14,18]:node.scale=[.8,.8,.8]
		if mode=="vroid":
			var side:="L" if label.begins_with("left") else "R" if label.begins_with("right") else "C"
			node.name="J_Bip_"+side+"_"+label.trim_prefix("left").trim_prefix("right").capitalize().replace(" ","")
	if mode.begins_with("vrm"):
		var key:="VRM" if mode=="vrm0" else "VRMC_vrm"
		meta["extensions"]={key:{"humanoid":{"humanBones":old if mode=="vrm0" else modern}}}
		meta["extensionsUsed"]=[key]
	var buf:=JSON.stringify(meta).to_utf8_buffer()
	while buf.size()%4:buf.append(32)
	var out:=src.slice(0,20)
	out.encode_u32(12,buf.size())
	out.append_array(buf)
	out.append_array(src.slice(end))
	out.encode_u32(8,out.size())
	return out
func _ready():
	var sk:=Skeleton3D.new()
	for label in ["頭","髪左","耳右","右腕","右腕捩","右ひじ","右手首","右中指"]:
		sk.add_bone(label)
	for i in [1,2,4,5,6,7]:sk.set_bone_parent(i,0 if i<3 else i-1)
	var reverse:={0:12,3:18,5:19,6:20}
	check(I.Arch.part(sk,1,reverse)==12 and I.Arch.part(sk,2,reverse)==12,"hair and ears follow head")
	check(I.Arch.part(sk,4,reverse)==18 and I.Arch.part(sk,7,reverse)==20,"twist and finger follow parents")
	sk.free()
	var src:=FileAccess.get_file_as_bytes("res://addons/godot_als/character/als_character.glb")
	var mods:=Mods.new()
	var ref:Dictionary={}
	for mode in ["original","jp","vroid","partial","vrm0","vrm1","stylized"]:
		var data:=mods.load_model(src if mode=="original" else variant_bytes(src,mode),"character")
		check(not data.is_empty(),mode+" import "+mods.error)
		if data.is_empty():continue
		print(mode,data.mapping_report)
		check(data.mapping_report[0].ready,mode+" complete")
		check(not data.hints.has("phoria_body_0"),mode+" clothing")
		var fit:=I.fit(data,Mods.default_bones(data.bounds,data.hints))
		if mode=="original":ref=data.hints
		var good:=true
		for r in I.JointMapper.REQUIRED:
			var key:="rigx_"+str(r)
			if not ref.has(key) or not data.hints.has(key) or I.point(fit.bones[r]).distance_to(ref[key])>.001:good=false
		if mode=="stylized":
			var arm:=I.point(fit.bones[14]).distance_to(I.point(fit.bones[15]))
			var leg:=I.point(fit.bones[1]).distance_to(I.point(fit.bones[2]))
			var reference:float=ref.rigx_14.distance_to(ref.rigx_15)/ref.rigx_1.distance_to(ref.rigx_2)
			good=absf(arm/leg-reference*.8/1.18)<.001
		check(good,mode+" reference pivots")
		var mesh:=mods.make_mesh(data,fit.bones,{"rig_mapping_version":8})
		var seen:Dictionary={}
		var valid:=mesh.get_surface_count()>0
		for i in mesh.get_surface_count():
			var arrays:=mesh.surface_get_arrays(i)
			var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
			for j in range(0,weights.size(),4):
				var total:=0.0
				for k in 4:
					total+=weights[j+k]
					if weights[j+k]>.1:seen[arrays[Mesh.ARRAY_BONES][j+k]]=true
				if absf(total-1.0)>.001:valid=false
		check(valid and seen.has(12) and seen.has(16) and seen.has(20),mode+" skin")
	print("IMPORT FAILURES ",failures)
	get_tree().quit(failures)
