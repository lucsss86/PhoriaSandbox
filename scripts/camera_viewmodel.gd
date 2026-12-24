extends RefCounted
## Presentation-only viewmodel: a shared camera-local coordinate system for arms
## and held props. No physics nodes, raycasts, or solver state are changed.
const ARM_PARTS:Array[int]=[13,14,15,16,17,18,19,20]
const VIEW_LAYER:int=1<<18
const BODY_LAYER:int=1<<19
var sway:=Vector2.ZERO
var last_angles:=Vector2.ZERO
var initialized:=false
var stride:=0.0

static func part(f:PackedFloat32Array,i:int)->Transform3D:
	var j:int=i*7
	var q:=Quaternion(f[j+3],f[j+4],f[j+5],f[j+6])
	return Transform3D(Basis(Quaternion(Vector3.RIGHT,-PI/2.0)*q),Vector3(f[j],f[j+2],-f[j+1]))

static func projection(f:PackedFloat32Array,armed:bool,aim_basis:Basis,scale_factor:float)->Transform3D:
	var left:Vector3=part(f,14).origin
	var right:Vector3=part(f,18).origin
	var middle:Vector3=(left+right)*0.5
	var side:Vector3=right-left
	side.y=0.0
	side=side.normalized() if side.length_squared()>0.0001 else Vector3.RIGHT
	# For unarmed animation, discard body heading but preserve the relative
	# arm motion (including punches). Armed poses were authored in aim space.
	var reference:Basis=aim_basis.orthonormalized() if armed else Basis(side,Vector3.UP,side.cross(Vector3.UP))
	var lift:Basis=Basis(Vector3.RIGHT,0.54) if not armed else Basis.IDENTITY
	var orientation:Basis=lift*reference.transposed()
	var anchor:Vector3=Vector3(0.0,-0.32,-0.17)*scale_factor
	if not armed:anchor=Vector3(0.0,-0.27,-0.19)*scale_factor
	return Transform3D(orientation,anchor-orientation*middle)

func motion(angles:Vector2,dt:float,speed:float,armed:bool,scale_factor:float)->Transform3D:
	if not initialized:
		last_angles=angles;initialized=true
	var step:Vector2=Vector2(wrapf(angles.x-last_angles.x,-PI,PI),angles.y-last_angles.y)
	last_angles=angles
	if dt<=0.0:
		sway=Vector2.ZERO;stride=0.0
		return Transform3D.IDENTITY
	var frame_dt:float=minf(dt,0.05)
	var response:float=1.0-exp(-frame_dt*16.0)
	var target:Vector2=Vector2(-step.x,step.y)*(0.28/maxf(frame_dt,0.001))
	target=target.limit_length(0.065 if armed else 0.10)
	sway=sway.lerp(target,response)
	var moving:float=clampf(speed/4.0,0.0,1.0)
	stride=fposmod(stride+frame_dt*(4.0+speed*1.5),TAU)
	var bob:Vector3=Vector3(sin(stride)*0.009,cos(stride*2.0)*0.007,0.0)*moving
	var offset:Vector3=(Vector3(sway.x*0.16,sway.y*0.13,0.0)+bob)*scale_factor
	return Transform3D(Basis.from_euler(Vector3(sway.y,sway.x,-sway.x*0.25)),offset)
