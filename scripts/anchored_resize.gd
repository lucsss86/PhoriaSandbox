extends RefCounted
## Local-space bounding feature resize. Opposite faces stay fixed. Select a
## face, edge or corner by actual hit position; no mesh vertex deformation.
var basis:=Basis.IDENTITY
var centre:=Vector3.ZERO
var dimensions:=Vector3.ONE
var signs:=Vector3.ZERO
var start_screen:=Vector2.ZERO
var projected:Array[Vector2]=[]
var fallback_axis:=Vector2.UP
func begin(body:RigidBody3D,point:Vector3,normal:Vector3,camera:Camera3D,screen:Vector2,view_ratio:Vector2)->void:
	basis=body.global_basis.orthonormalized();centre=body.global_position;dimensions=body.get_meta("half",Vector3.ONE*0.5)*2.0
	var local:Vector3=basis.inverse()*(point-centre);var n:Vector3=basis.inverse()*normal
	var axis:int=n.abs().max_axis_index();signs=Vector3.ZERO;signs[axis]=1.0 if n[axis]>=0 else -1.0
	for i in range(3):
		if i==axis:continue
		if absf(local[i])>=dimensions[i]*0.5*0.76:signs[i]=1.0 if local[i]>=0 else -1.0
	# For round primitives restrict selection to their existing supported dimensions.
	var kind:String=str(body.get_meta("kind","Box"))
	if kind in ["Sphere","Ball","Wrecking ball","Small ball","Large ball"]:
		signs=Vector3.ZERO;signs[axis]=1.0 if n[axis]>=0 else -1.0
	start_screen=screen;projected.clear()
	for i in range(3):
		var d:Vector3=basis[i]*signs[i]
		projected.append((camera.unproject_position(point+d)-camera.unproject_position(point))*view_ratio)
	fallback_axis=Vector2.UP
func label()->String:
	var count:int=0
	for i in range(3):
		if signs[i]!=0.0:count+=1
	return ["","Face","Edge","Corner"][count]
func apply(body:RigidBody3D,maker,screen:Vector2,snap_step:float)->void:
	var delta:=screen-start_screen;var active:Array[int]=[]
	for i in range(3):
		if signs[i]!=0.0:active.append(i)
	var amount:=Vector3.ZERO
	# Damped least-squares screen projection: edge/corner drag solves its local
	# selected dimensions jointly; view-parallel axes get a vertical fallback.
	var cols:Array[Vector2]=projected.duplicate()
	for i in active:
		if cols[i].length()<6.0:cols[i]=fallback_axis*maxf(12.0,projected[0].length()*0.45)
	var a:float=12.0;var b:float=0.0;var c:float=12.0
	for i in active:a+=cols[i].x*cols[i].x;b+=cols[i].x*cols[i].y;c+=cols[i].y*cols[i].y
	var det:float=a*c-b*b
	if det<=0.0001:return
	var x:=Vector2((c*delta.x-b*delta.y)/det,(a*delta.y-b*delta.x)/det)
	var dims:=dimensions
	for i in active:
		amount[i]=cols[i].dot(x);dims[i]=clampf(dimensions[i]+amount[i],0.1,30.0)
		if snap_step>0.0:dims[i]=clampf(snappedf(dims[i],snap_step),0.1,30.0)
	var kind:String=str(body.get_meta("kind","Box"))
	if kind in ["Sphere","Ball","Wrecking ball","Small ball","Large ball"]:dims=Vector3.ONE*dims[active[0]]
	elif kind in ["Cylinder","Barrel","Traffic barrel","Spike"] and (signs.x!=0 or signs.z!=0):
		var radial:float=dims.x if signs.x!=0 else dims.z;dims.x=radial;dims.z=radial
	maker._resize(body,dims)
	var actual:Vector3=body.get_meta("half",Vector3.ONE*0.5)*2.0
	body.global_position=centre+basis*((actual-dimensions)*signs*0.5)
