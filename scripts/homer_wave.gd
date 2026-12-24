extends RefCounted
## Shared physical Wave target from the existing Homer action. No AI state or clips.
static func target(chest:Vector3,forward:Vector3,t:float)->Vector3:
	return chest+forward*0.38+Vector3.UP*(0.35+sin(t*8.0)*0.13)
static func native_vector(v:Vector3)->String:
	return "%.4f,%.4f,%.4f"%[v.x,-v.z,v.y]
static func point_message(at:Vector3,left:bool,start:bool)->String:
	return ("pointArm start=true " if start else "pointArm ")+"target="+native_vector(at)+" useLeftArm="+str(left).to_lower()+" armStraightness=0.7 armStiffness=10 armDamping=1"
