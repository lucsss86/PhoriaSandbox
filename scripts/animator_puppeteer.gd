extends RefCounted
## CCD in native rig coordinates. Reconstruct child transforms from the two
## authored joint anchors; clamp swing/twist relative to the authored rest.
static func v(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
static func p(f:PackedFloat32Array,i:int)->Vector3:return Vector3(f[i*7],f[i*7+1],f[i*7+2])
static func q(f:PackedFloat32Array,i:int)->Quaternion:return Quaternion(f[i*7+3],f[i*7+4],f[i*7+5],f[i*7+6]).normalized()
static func write(f:PackedFloat32Array,i:int,pos:Vector3,rot:Quaternion)->void:
	for j in range(3):f[i*7+j]=pos[j]
	f[i*7+3]=rot.x;f[i*7+4]=rot.y;f[i*7+5]=rot.z;f[i*7+6]=rot.w
static func rest(r:Array,i:int)->Quaternion:
	# The exported joint rest is in constraint space, not necessarily in body space.
	# Bind orientations are native world-space body rotations; derive their local rest.
	if i>0 and r[i].has("bind") and r[int(r[i].parent)].has("bind"):
		var a:Array=r[i].bind;var b:Array=r[int(r[i].parent)].bind
		return (Quaternion(b[0],b[1],b[2],b[3]).normalized().inverse()*Quaternion(a[0],a[1],a[2],a[3]).normalized()).normalized()
	var a:Array=r[i].get("rest",[0,0,0,1]);return Quaternion(a[0],a[1],a[2],a[3]).normalized()
static func short(q0:Quaternion)->Quaternion:
	var x:=q0.normalized();return -x if x.w<0 else x
static func clamp_local(r:Array,i:int,local:Quaternion)->Quaternion:
	var ref:=rest(r,i);var lim:Variant=r[i].get("limit","locked")
	if not lim is Dictionary:return ref if lim=="locked" else local
	var cone:Dictionary=lim.get("cone",{})
	if cone.is_empty():return local
	# Longitudinal body axis, in the child rest frame, derived from its proximal anchor.
	var axis:=v(r[i].get("anchor",[0,1,0])).normalized()
	if axis.length_squared()<.001:axis=Vector3.UP
	var delta:=short(ref.inverse()*local);var projected:=axis*Vector3(delta.x,delta.y,delta.z).dot(axis)
	var twist:=Quaternion(projected.x,projected.y,projected.z,delta.w)
	if twist.length_squared()<.000001:twist=Quaternion.IDENTITY
	else:twist=short(twist)
	var swing:=short(delta*twist.inverse())
	var sa:=swing.get_angle();var ta:=twist.get_angle()
	var smax:=maxf(0,float(cone.get("swing",PI)));var tmax:=maxf(0,float(cone.get("twist",PI)))
	if sa>smax and sa>.00001:swing=Quaternion.IDENTITY.slerp(swing,smax/sa)
	if ta>tmax and ta>.00001:twist=Quaternion.IDENTITY.slerp(twist,tmax/ta)
	return (ref*swing*twist).normalized()
static func solve(r:Array,base:PackedFloat32Array,tip:int,grab:Vector3,goal:Vector3,blocked:Array=[])->Dictionary:
	if tip<=0 or tip>=r.size() or base.size()!=r.size()*7 or not goal.is_finite():return {"pose":base,"parts":[]}
	if blocked.has(tip):return {"pose":base,"parts":[]}
	var f:=base.duplicate();var local:Array[Quaternion]=[];local.append(q(base,0))
	for i in range(1,r.size()):
		var par:int=r[i].parent;local.append((q(base,par).inverse()*q(base,i)).normalized())
	var offset:=q(base,tip).inverse()*(grab-p(base,tip))
	var chain:Array[int]=[];var joint:int=tip
	while joint>0 and not blocked.has(joint):
		chain.append(joint);joint=int(r[joint].parent)
	# Legs terminate at the pelvis; upper-body chains may include the spine.
	var changed:Dictionary={}
	for iteration in range(18):
		if (p(f,tip)+q(f,tip)*offset).distance_to(goal)<.006:break
		for j in chain:
			var par:int=r[j].parent;var pivot:=p(f,par)+q(f,par)*v(r[j].anchor_parent)
			var u:Vector3=p(f,tip)+q(f,tip)*offset-pivot;var w:Vector3=goal-pivot
			if u.length_squared()<.000001 or w.length_squared()<.000001:continue
			var axis:=u.cross(w);var angle:=u.angle_to(w)
			if axis.length_squared()<.00000001:
				if angle<.0001:continue
				axis=u.cross(Vector3.RIGHT if absf(u.normalized().x)<.9 else Vector3.UP)
			var turn:=Quaternion(axis.normalized(),minf(angle,.30))
			var wanted:Quaternion=(q(f,par).inverse()*turn*q(f,j)).normalized()
			var limited:=clamp_local(r,j,wanted)
			if local[j].angle_to(limited)<.00001:continue
			local[j]=limited
			# Only recompute descendants of the changed joint. Preserve other branches.
			var subtree:Dictionary={j:true}
			for i in range(j,r.size()):
				var parent:int=r[i].parent
				if blocked.has(i) or (i!=j and not subtree.has(parent)):continue
				subtree[i]=true;changed[i]=true
				var rot:Quaternion=(q(f,parent)*local[i]).normalized()
				var pos:Vector3=p(f,parent)+q(f,parent)*v(r[i].anchor_parent)-rot*v(r[i].anchor)
				write(f,i,pos,rot)
	var parts:Array=changed.keys();parts.sort()
	return {"pose":f,"parts":parts,"error":(p(f,tip)+q(f,tip)*offset).distance_to(goal)}
