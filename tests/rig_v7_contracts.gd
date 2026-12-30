extends SceneTree
const I=preload("res://scripts/rig_intelligence.gd")
const Idle=preload("res://scripts/rig_idle_driver.gd")
var failures:int=0
func check(ok:bool,label:String)->void:
 print("RIG V7 ","PASS " if ok else "FAIL ",label)
 if not ok:failures+=1
func _initialize()->void:
 for row in [["Phoria_L_upper_arm",14],["SKEL_Spine2_09",9],["mixamorig:LeftArm",14],["J_Bip_R_LowerArm",19],["DEF_forearm.L",15],["mixamorig:LeftArm_09",14],["mixamorig:Spine_02",7],["mixamorig:Spine1_03",8],["Hip_04",0],["Elbow_R_0324",19],["Knee_L_068",2],["ValveBiped.Bip01_L_UpperArm",14]]:
  check(I.JointMapper.named_role(row[0])==row[1],"name "+row[0])
 for name in ["VB hand_l_to_hand_r","ik_foot_l","bip_hairR02_11","head lip upper middle_049","bip_handL_index01_30","middle_02_l","Head_Handle_0277","Ankle_offset_L_070","Wrist_L_Target_0394"]:check(I.JointMapper.auxiliary(name),"helper excluded "+name)
 check(I.semantic_role("VB hand_l_to_hand_r")==-1,"virtual hand cannot replace real wrist")
 check(Idle.valid_tuning({"enabled":true,"upright":.8,"strength":.5,"arms":.4,"head":.2}),"saved posture controls accepted")
 for bad in [{"head":NAN},{"arms":-1.0},{"strength":2.0},{"enabled":1},{"unknown":1.0}]:check(not Idle.valid_tuning(bad),"invalid posture data rejected")
 var old:Dictionary=Idle.configure({"rig_mapping_version":6},[])
 var modern:Dictionary=Idle.configure({"rig_mapping_version":7},[])
 var disabled:Dictionary=Idle.configure({"rig_mapping_version":7,"posture_tuning":{"enabled":false}},[])
 check(not old.universal_idle and old.source=="player","saved legacy idle retained")
 check(modern.universal_idle and modern.source=="gta4","new import gets fitted native posture")
 check(not disabled.universal_idle and disabled.source=="player","adaptive tuning can be disabled")
 check(not Idle.configure({"rig_mapping_version":7,"idle_mode":"player"},[]).source=="gta4","explicit player animation respected")
 print("RIG V7 CONTRACT FAILURES ",failures);quit(failures)
