extends Node
const Mods=preload("res://scripts/creator_mods.gd")
func _ready()->void:
	var hints:Dictionary={}
	var names=["Root","LowerSpineJoint","MiddleSpineJoint","UpperSpineJoint","LowerNeckJoint","UpperNeckJoint","LeftShoulderJoint","RightShoulderJoint","LeftHipJoint","RightHipJoint","LeftMidfootJoint","RightMidfootJoint"]
	for i in range(names.size()):hints["Rig:"+names[i]+"_"+str(i)]=Vector3.ZERO
	var positive:=Mods.endorphin_source(hints)
	hints.erase("Rig:UpperSpineJoint_3")
	var missing:=not Mods.endorphin_source(hints)
	var generic:=not Mods.endorphin_source({"hips":Vector3.ZERO,"chest":Vector3.UP})
	print("ENDORPHIN SOURCE COMPAT ",positive," ",missing," ",generic)
	get_tree().quit(0 if positive and missing and generic else 1)
