extends RefCounted
## Evaluated ALS Skeleton3D -> native physical centers, with calibrated joint frames.
## No animation resampling, guessed clip selection, or alteration of native bind/skin data.
const NAMES:Array[String]=["pelvis","thigh_l","calf_l","foot_l","thigh_r","calf_r","foot_r","","","","","neck_01","head","clavicle_l","upperarm_l","lowerarm_l","hand_l","clavicle_r","upperarm_r","lowerarm_r","hand_r"]
const CHILD:Array[int]=[-1,2,3,-1,5,6,-1,8,9,10,11,12,-1,14,15,16,-1,18,19,20,-1]
const AXIS:=Quaternion(0.70710678118655,0,0,0.70710678118655)
const AXIS_INV:=Quaternion(-0.70710678118655,0,0,0.70710678118655)
var skeleton:Skeleton3D
var indices:Array[int]=[]
var spine:Array[int]=[]
var spine_t:Array[float]=[]
var spine_lengths:Array[float]=[]
var spine_segments:Array[int]=[]
var spine_weights:Array[float]=[]
var spine_current:Array[Transform3D]=[]
var source_rest:Array[Transform3D]=[]
var current:Array[Transform3D]=[]
var offsets:Array[Quaternion]=[]
var anchors:Array[Vector3]=[]
var own:Array[Vector3]=[]
var parents:Array[int]=[]
var positions:Array[Vector3]=[]
var rotations:Array[Quaternion]=[]
var hip_offset:=Vector3.ZERO
var leg_scale:=1.0
var output:=PackedFloat32Array()
var foot_bottom:Array[Vector3]=[]
var fingers:Array[int]=[]
var last_error:=""

static func vec(a:Array)->Vector3:return Vector3(float(a[0]),float(a[1]),float(a[2]))
static func quat(a:Array)->Quaternion:return Quaternion(float(a[0]),float(a[1]),float(a[2]),float(a[3])).normalized()
static func native(v:Vector3)->Vector3:return Vector3(v.x,-v.z,v.y)
static func world(v:Vector3)->Vector3:return Vector3(v.x,v.z,-v.y)
static func nq(q:Quaternion)->Quaternion:return (AXIS*q*AXIS_INV).normalized()
static func rest_joint(rig:Array,i:int)->Vector3:
	return vec(rig[i].frame.pos)+quat(rig[i].frame.rot)*vec(rig[i].anchor) if i>0 else vec(rig[0].frame.pos)
static func extent(rig:Array,i:int)->float:
	var q:Quaternion=quat(rig[i].frame.rot)
	if rig[i].get("boxed")!=null:
		var b:Array=rig[i].boxed
		return absf((q*Vector3.RIGHT).z)*float(b[0])+absf((q*Vector3.UP).z)*float(b[1])+absf((q*Vector3.BACK).z)*float(b[2])
	return float(rig[i].radius)+float(rig[i].half)*absf((q*Vector3.UP).z)

func _spine_pose(index:int,rest:bool)->Transform3D:
	var distance:float=spine_t[index-7]*spine_lengths[-1]
	for j in range(1,spine.size()):
		if distance<=spine_lengths[j] or j==spine.size()-1:
			var a:Transform3D=skeleton.get_bone_global_rest(spine[j-1]) if rest else skeleton.get_bone_global_pose(spine[j-1])
			var b:Transform3D=skeleton.get_bone_global_rest(spine[j]) if rest else skeleton.get_bone_global_pose(spine[j])
			var weight:float=clampf((distance-spine_lengths[j-1])/maxf(.0001,spine_lengths[j]-spine_lengths[j-1]),0,1)
			return a.interpolate_with(b,weight)
	return Transform3D.IDENTITY

func bind(source:Skeleton3D,rig:Array)->bool:
	last_error="";skeleton=source
	indices.clear();spine.clear();spine_t.clear();spine_lengths.clear();spine_segments.clear();spine_weights.clear();source_rest.clear();offsets.clear();anchors.clear();own.clear();parents.clear();foot_bottom.clear();fingers.clear()
	if source==null or rig.size()!=21:last_error="Expected 21 physical parts";return false
	for name in ["pelvis","spine_01","spine_02","spine_03","neck_01"]:
		var index:int=source.find_bone(name)
		if index<0:last_error="Missing source spine bone "+name;return false
		spine.append(index)
	spine_lengths.append(0.0)
	for j in range(1,spine.size()):spine_lengths.append(spine_lengths[-1]+source.get_bone_global_rest(spine[j-1]).origin.distance_to(source.get_bone_global_rest(spine[j]).origin))
	var hip:Vector3=rest_joint(rig,0);var neck:Vector3=rest_joint(rig,11)
	var target_up:Vector3=(neck-hip).normalized()
	for i in range(7,11):spine_t.append(clampf((rest_joint(rig,i)-hip).dot(target_up)/maxf(.001,(neck-hip).length()),0,1))
	for ratio in spine_t:
		var distance:float=ratio*spine_lengths[-1]
		for j in range(1,spine.size()):
			if distance<=spine_lengths[j] or j==spine.size()-1:
				spine_segments.append(j);spine_weights.append(clampf((distance-spine_lengths[j-1])/maxf(.0001,spine_lengths[j]-spine_lengths[j-1]),0,1));break
	spine_current.resize(spine.size())
	for i in range(21):
		var index:int=-1 if i in [7,8,9,10] else source.find_bone(NAMES[i])
		if index<0 and i not in [7,8,9,10]:last_error="Missing source bone "+NAMES[i];return false
		indices.append(index);source_rest.append(_spine_pose(i,true) if index<0 else source.get_bone_global_rest(index))
		var parent:int=-1 if i==0 else int(rig[i].parent)
		if i>0 and (parent<0 or parent>=i):last_error="Invalid physical parent";return false
		parents.append(parent);own.append(vec(rig[i].anchor));anchors.append(vec(rig[i].anchor_parent))
	# Match anatomical up and left/right axes, not arbitrary hard-coded yaw flips.
	var source_up:Vector3=native((source_rest[11].origin-source_rest[0].origin).normalized())
	var source_right:Vector3=native(source_rest[18].origin-source_rest[14].origin)
	source_right=(source_right-source_up*source_right.dot(source_up)).normalized()
	var target_right:Vector3=rest_joint(rig,18)-rest_joint(rig,14)
	target_right=(target_right-target_up*target_right.dot(target_up)).normalized()
	var sb:=Basis(source_right,source_up,source_right.cross(source_up)).orthonormalized()
	var tb:=Basis(target_right,target_up,target_right.cross(target_up)).orthonormalized()
	var alignment:Quaternion=(sb*tb.inverse()).get_rotation_quaternion().normalized()
	for i in range(21):
		var src:Quaternion=nq(source_rest[i].basis.orthonormalized().get_rotation_quaternion())
		var target:Quaternion=(alignment*quat(rig[i].frame.rot)).normalized()
		var child:int=CHILD[i]
		if child>=0:
			var axis:Vector3=anchors[child]-own[i]
			var desired:Vector3=native(source_rest[child].origin-source_rest[i].origin)
			if axis.length_squared()>.000001 and desired.length_squared()>.000001:
				target=(Quaternion((target*axis).normalized(),desired.normalized())*target).normalized()
		if i in [3,6] and rig[i].get("boxed")!=null:
			# An ankle frame is not a foot collision-box frame. Map the actual
			# box sole and toe axes to a flat source sole, then transfer ankle deltas.
			var box:Array=rig[i].boxed
			var up_index:int=0;var toe_index:int=0
			for axis in range(1,3):
				if float(box[axis])<float(box[up_index]):up_index=axis
				if float(box[axis])>float(box[toe_index]):toe_index=axis
			var axes:Array[Vector3]=[Vector3.RIGHT,Vector3.UP,Vector3.BACK]
			if up_index==toe_index:
				# A cubical/custom foot has no unique long or thin axis.
				# Use its authored orientation and keep the two axes distinct.
				var best:float=-1.0
				for axis in range(3):
					var amount:float=absf((target*axes[axis]).dot(Vector3.BACK))
					if amount>best:best=amount;up_index=axis
				toe_index=(up_index+1)%3
			var local_up:Vector3=axes[up_index]
			if (target*local_up).dot(Vector3.BACK)<0:local_up=-local_up
			var ball:int=source.find_bone("ball_l" if i==3 else "ball_r")
			var toe:Vector3=native(source.get_bone_global_rest(ball).origin-source_rest[i].origin)
			toe.z=0.0;toe=toe.normalized()
			var local_toe:Vector3=axes[toe_index]
			if (target*local_toe).dot(toe)<0:local_toe=-local_toe
			var source_frame:=Basis(toe.cross(Vector3.BACK),Vector3.BACK,-toe)
			var local_frame:=Basis(local_toe.cross(local_up),local_up,-local_toe)
			target=(source_frame*local_frame.inverse()).get_rotation_quaternion().normalized()
		offsets.append((src.inverse()*target).normalized())
	var source_length:=0.0;var target_length:=0.0
	for thigh in [1,4]:
		for part in [thigh,thigh+1]:
			source_length+=source_rest[part].origin.distance_to(source_rest[part+1].origin)
			target_length+=(anchors[part+1]-own[part]).length()
	leg_scale=clampf(target_length/maxf(.001,source_length),.2,3.0)
	# Recompute floor clearance from the calibrated, connected reference pose,
	# not the old pose whose bent limbs/foot orientation have just been remapped.
	var calibrated_positions:Array[Vector3]=[];var calibrated_rotations:Array[Quaternion]=[]
	for i in range(21):
		var q:Quaternion=(nq(source_rest[i].basis.orthonormalized().get_rotation_quaternion())*offsets[i]).normalized()
		calibrated_rotations.append(q)
		calibrated_positions.append(alignment*vec(rig[0].frame.pos) if i==0 else calibrated_positions[parents[i]]+calibrated_rotations[parents[i]]*anchors[i]-q*own[i])
	var floor_height:=INF
	for foot in [3,6]:
		var shape_rig:Array=rig.duplicate(true)
		var q:Quaternion=calibrated_rotations[foot]
		shape_rig[foot].frame.rot=[q.x,q.y,q.z,q.w]
		floor_height=minf(floor_height,calibrated_positions[foot].z-extent(shape_rig,foot))
	hip_offset=calibrated_positions[0]-Vector3.BACK*floor_height-native(source_rest[0].origin)
	for foot in [3,6]:
		var rest:Transform3D=source_rest[foot]
		foot_bottom.append(rest.basis.inverse()*(Vector3.DOWN*rest.origin.y))
	fingers.append(source.find_bone("middle_03_l"));fingers.append(source.find_bone("middle_03_r"))
	current.resize(21);positions.resize(21);rotations.resize(21);output.resize(147)
	return true

func sample()->PackedFloat32Array:
	if offsets.size()!=21:return PackedFloat32Array()
	# Each caller owns the snapshot. Replacing the buffer avoids copying the previous sample.
	output=PackedFloat32Array()
	output.resize(147)
	var transform:Transform3D=skeleton.global_transform if skeleton.is_inside_tree() else Transform3D.IDENTITY
	var world_q:Quaternion=nq(transform.basis.orthonormalized().get_rotation_quaternion())
	for j in range(spine.size()):spine_current[j]=skeleton.get_bone_global_pose(spine[j])
	for i in range(21):
		if indices[i]<0:
			var j:int=spine_segments[i-7]
			current[i]=spine_current[j-1].interpolate_with(spine_current[j],spine_weights[i-7])
		elif i==0:current[i]=spine_current[0]
		elif i==11:current[i]=spine_current[-1]
		else:current[i]=skeleton.get_bone_global_pose(indices[i])
		# Only rotation is consumed here; avoid computing unused world translations.
		var basis:Basis=transform.basis*current[i].basis
		var q:Quaternion=(nq(basis.orthonormalized().get_rotation_quaternion())*offsets[i]).normalized()
		rotations[i]=q
		if i==0:
			var scaled:Vector3=source_rest[0].origin+(current[0].origin-source_rest[0].origin)*leg_scale
			positions[i]=native(transform*scaled)+world_q*hip_offset
		else:positions[i]=positions[parents[i]]+rotations[parents[i]]*anchors[i]-q*own[i]
		var p:Vector3=positions[i]
		if not p.is_finite() or not q.is_finite():last_error="Non-finite mapped pose";return PackedFloat32Array()
		var at:int=i*7
		output[at]=p.x;output[at+1]=p.y;output[at+2]=p.z;output[at+3]=q.x;output[at+4]=q.y;output[at+5]=q.z;output[at+6]=q.w
	return output

func sole_goal(side:int,feet:Vector3)->Vector3:
	var foot:int=3 if side==0 else 6
	var src:Transform3D=skeleton.global_transform*current[foot]
	var point:Vector3=src*foot_bottom[side]
	return feet+(point-feet)*leg_scale

func hand_axis(side:int)->Vector3:
	var hand:int=16 if side==0 else 20
	var wrist:Vector3=skeleton.to_global(current[hand].origin)
	var finger:Vector3=skeleton.to_global(skeleton.get_bone_global_pose(fingers[side]).origin)
	return (finger-wrist).normalized()
func palm_goal(side:int)->Vector3:
	var hand:int=16 if side==0 else 20
	return skeleton.to_global(current[hand].origin)+hand_axis(side)*own[hand].length()
