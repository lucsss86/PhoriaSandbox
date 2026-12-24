extends RefCounted
## Port of Playroom face_view/face in main.rs; uses the No-Game body's own local head axes.
var mesh_ball: SphereMesh
var mesh_bar: BoxMesh
var white: StandardMaterial3D
var black: StandardMaterial3D
var eyes := true
var brows := true
func _init()->void:
	mesh_ball=SphereMesh.new();mesh_ball.radius=1;mesh_ball.height=2;mesh_ball.radial_segments=12;mesh_ball.rings=6
	mesh_bar=BoxMesh.new();mesh_bar.size=Vector3.ONE
	white=StandardMaterial3D.new();white.albedo_color=Color.WHITE;white.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	black=StandardMaterial3D.new();black.albedo_color=Color(0.05,0.05,0.07);black.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
func create(root:Node3D)->Array[MeshInstance3D]:
	var out:Array[MeshInstance3D]=[]
	for i in range(8):
		var m:=MeshInstance3D.new()
		m.mesh=mesh_ball if i<4 else mesh_bar
		# Rust face() returns highlights first, dark eyes second, brows last.
		m.material_override=white if i<2 else black
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m);out.append(m)
	return out
func update(nodes:Array,head:Transform3D,rest:Dictionary,r:float,v:Vector3,dead:bool,t:float,pain:float,hit:Vector3,has_hit:bool,mood:float=0.0,emotion:Vector4=Vector4.ZERO)->void:
	if nodes.size()!=8:return
	var a:Array=rest["frame"]["rot"]
	var cap0:=Quaternion(float(a[0]),float(a[1]),float(a[2]),float(a[3])).normalized()
	var axis:=Vector3.UP if (cap0*Vector3.UP).z>=0.0 else Vector3.DOWN
	# Side::new: Z cross (right thigh - left thigh), which faces -Y for the No-Game rig.
	var ahead:=cap0.inverse()*Vector3(0,-1,0)
	ahead=(ahead-axis*ahead.dot(axis)).normalized()
	var fwd:=head.basis*ahead
	var up:=head.basis*axis
	var left:=up.cross(fwd).normalized()
	var centre:=head.origin
	var speed:=v.length()
	var fear:float=maxf(clampf((speed-1.0)/2.0+maxf(-v.y-0.5,0.0)*0.6,0.0,1.0),clampf(emotion.x,0.0,1.0))
	var anger:float=clampf(emotion.y,0.0,1.0)
	var sadness:float=clampf(emotion.z,0.0,1.0)
	var joy:float=clampf(emotion.w,0.0,1.0)
	var dazed:float=1.0 if centre.y<0.5 and speed<0.3 else 0.0
	var worry:float=maxf(mood,clampf((speed-0.3)/0.7,0.0,1.0)*(1.0-fear))
	# Asynchronous soft blinks and small stress-dependent saccades.
	var period:float=lerpf(4.6,2.8,maxf(fear,pain))
	var blink_phase:float=fposmod(t+0.33*sin(t*0.37),period)
	var blink:float=smoothstep(0.0,0.065,blink_phase)*(1.0-smoothstep(0.065,0.17,blink_phase))
	var opening:float=clampf((1.0+fear*0.40)*(1.0-0.62*pain-0.25*sadness-0.18*anger-0.24*dazed-0.17*joy)*(1.0-0.95*blink),0.055,1.40)
	if dead:opening=0.055
	var look:Vector3=fwd
	if has_hit and (hit-centre).length_squared()>0.001:look=(hit-centre).normalized()
	elif speed>1.5:look=v/speed
	var gaze:Vector3=(look-fwd*look.dot(fwd)).limit_length(1.0)*0.15
	gaze+=left*sin(t*5.2)*0.009*(1.0+fear)+up*(sin(t*3.4)*0.006-sadness*0.065)
	for i in range(8):
		var side:float=1.0 if i%2==0 else -1.0
		var normal:Vector3=(fwd+up*0.10+left*side*0.30+gaze).normalized()
		var el:Vector3=up.cross(normal).normalized()
		var base:=Basis(el,normal.cross(el),normal)
		var eye:Vector3=centre+normal*r
		var w:float=0.12*r*(1.0+0.12*fear)
		var asymmetry:float=0.12*pain*side*left.dot(look)+0.04*sin(t*2.7+side)
		var h:float=0.19*r*clampf(opening+asymmetry,0.055,1.4)
		var pos:Vector3=eye
		var scl:=Vector3(w,h,0.06*r)
		var show_part:bool=eyes
		if i<2:
			pos=eye+normal*0.05*r+normal.cross(el)*h*0.40-el*w*0.35
			scl=Vector3.ONE*0.035*r
			show_part=eyes and not dead and opening>0.42
		elif i>=4:
			# Two segments per eyebrow: inner lift for distress, inner lower for anger,
			# outer lift for surprise, asymmetric squint for pain.
			var outer:bool=i>=6
			var tilt:float=0.42*anger-0.45*sadness-0.22*fear+0.23*pain
			if outer:tilt=tilt*0.55+0.23*joy-0.22*fear
			var raised:float=0.42+0.11*fear+0.045*worry-0.05*anger-0.035*pain
			if not outer:raised+=0.09*sadness-0.06*anger
			else:raised+=0.025*joy
			var brow_normal:Vector3=(fwd+up*raised+left*side*(0.40 if outer else 0.24)).normalized()
			var across:Vector3=up.cross(brow_normal).normalized()
			base=Basis(Quaternion(brow_normal,-side*tilt))*Basis(across,brow_normal.cross(across),brow_normal)
			pos=centre+brow_normal*r
			scl=Vector3(0.13*r,0.035*r*(1.0+0.24*anger),0.032*r)
			show_part=eyes and brows and not dead
		nodes[i].visible=show_part
		nodes[i].transform=Transform3D(base.scaled_local(scl),pos)
