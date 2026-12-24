extends RefCounted
var active:Array[Dictionary]=[]
func emit(host,at:Vector3,radius:float,power:float)->void:
	if active.size()>=6:
		active[0].root.queue_free();active.pop_front()
	var root:=Node3D.new();host.add_child(root);root.global_position=at
	var ring:=MeshInstance3D.new();var torus:=TorusMesh.new();torus.inner_radius=.91;torus.outer_radius=1.0;ring.mesh=torus;root.add_child(ring)
	var flash:=MeshInstance3D.new();var sphere:=SphereMesh.new();sphere.radius=.5;sphere.height=1.0;flash.mesh=sphere;root.add_child(flash)
	for node in [ring,flash]:
		var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.albedo_color=Color(1,.65,.24,.8);node.material_override=mat;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sparks:=CPUParticles3D.new();sparks.amount=24;sparks.lifetime=.7;sparks.one_shot=true;sparks.explosiveness=1.0;sparks.direction=Vector3.UP;sparks.spread=180.0;sparks.initial_velocity_min=radius*2.0;sparks.initial_velocity_max=radius*4.0;sparks.gravity=Vector3.DOWN*9.8;sparks.scale_amount_min=.4;sparks.scale_amount_max=1.0;sparks.mesh=SphereMesh.new();sparks.mesh.radius=.035;sparks.mesh.height=.07;sparks.color=Color(1,.55,.12);root.add_child(sparks);sparks.emitting=true
	var smoke:=CPUParticles3D.new();smoke.amount=16;smoke.lifetime=1.8;smoke.one_shot=true;smoke.explosiveness=.9;smoke.spread=80.0;smoke.initial_velocity_min=radius*.3;smoke.initial_velocity_max=radius*.8;smoke.gravity=Vector3.UP*.8;smoke.scale_amount_min=.5;smoke.scale_amount_max=1.8;var sm:=QuadMesh.new();sm.size=Vector2(.85,.85);smoke.mesh=sm;var mat:=StandardMaterial3D.new();mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.albedo_color=Color(.24,.22,.20,.65);mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;mat.albedo_texture=_smoke_texture();smoke.material_override=mat;root.add_child(smoke);smoke.emitting=true
	active.append({"root":root,"ring":ring,"flash":flash,"age":0.0,"radius":radius,"power":power})
func tick(dt:float)->void:
	for i in range(active.size()-1,-1,-1):
		var e:Dictionary=active[i];e.age+=dt
		if not is_instance_valid(e.root) or e.age>2.0:
			if is_instance_valid(e.root):e.root.queue_free()
			active.remove_at(i);continue
		var t:float=clampf(e.age/.38,0,1);e.ring.scale=Vector3.ONE*maxf(.03,e.radius*t);e.ring.material_override.albedo_color.a=(1-t)*.65
		e.flash.scale=Vector3.ONE*maxf(.01,e.radius*.65*(1.0-clampf(e.age/.18,0,1)));e.flash.material_override.albedo_color.a=maxf(0.0,1.0-e.age/.18)

func _smoke_texture()->ImageTexture:
	var img:=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var d:float=Vector2(x-31.5,y-31.5).length()/31.5
			img.set_pixel(x,y,Color(1,1,1,pow(maxf(0.0,1.0-d),1.6)))
	return ImageTexture.create_from_image(img)
