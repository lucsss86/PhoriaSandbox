extends RefCounted
## Separate Player Sandbox controller. All dynamic ragdoll reactions remain in Delirium.
var studio
const Fighters=preload("res://scripts/team_fighters.gd")
const FloatingWeapon=preload("res://scripts/floating_weapon.gd")
const Locomotion=preload("res://scripts/homer_locomotion.gd")
const PlayerTools=preload("res://scripts/player_physics_tools.gd")
var player_tools
const HomerBrain=preload("res://scripts/homer_brain.gd")
var brain
const WeaponFX=preload("res://scripts/sandbox_weapon_fx.gd")
var weapon_fx
var hero := -1
var roles: Dictionary = {}
var brains: Dictionary = {}
var pending: Dictionary = {}
var hero_melee:Dictionary={}
var hero_combo:=0
var hero_queued:=false
var selected_prop: RigidBody3D
var selected_body := -1
var selected_part:int=-1
var part_pins:Dictionary={}
var pin_rotations:Dictionary={}
var freeze_flash_shader:Shader
var physics_distance := 3.0
var ai_enabled := true
var sprint := false
var equipped := "Physgun"
var fighter_loadout:="Fighter"
var fighter_attack_count:=0
var owned_guns:Dictionary={}
var player_ammo:Dictionary={}
var reload_state:Dictionary={}
var ammo_owner:int=-1
func _capacity(index:int)->int:
	var name:String=str(studio.runtime.weapon_name(index)).to_lower() if index>=0 else "pistol"
	if name.contains("deagle"):return 9
	if name.contains("shotgun") or name.contains("baretta"):return 8
	if name.contains("sniper") or name.contains("m40"):return 5
	if name.contains("mp5") or name.contains("uzi") or name.contains("smg") or name.contains("rifle") or name.contains("ak47") or name.contains("m4"):return 30
	return 17
func ammo(index:int)->Dictionary:
	if not player_ammo.has(index):player_ammo[index]={"mag":_capacity(index),"reserve":_capacity(index)*4,"capacity":_capacity(index)}
	return player_ammo[index]
func ammo_label()->String:
	if studio.weapon_idx<0:return ""
	var a:Dictionary=ammo(studio.weapon_idx)
	return "RELOADING" if not reload_state.is_empty() else "%d / %d"%[a.mag,a.reserve]
func consume_round(index:int)->bool:
	if equipped!="Gun" or not reload_state.is_empty():return false
	var a:Dictionary=ammo(index)
	if int(a.mag)<=0:reload_weapon();return false
	a.mag=int(a.mag)-1
	return true
func reload_phase()->float:
	return clampf(float(reload_state.get("age",0.0))/maxf(0.01,float(reload_state.get("duration",1.0))),0.0,1.0)
func _tick_reload(dt:float)->void:
	if hero!=ammo_owner:
		ammo_owner=hero;player_ammo.clear();reload_state.clear()
	if reload_state.is_empty():return
	if not _alive(hero) or equipped!="Gun" or studio.weapon_idx!=int(reload_state.index) or studio.recovery.shot_locked(hero) or studio.runtime.is_severed(hero,20):reload_state.clear();return
	reload_state.age=float(reload_state.age)+dt
	if float(reload_state.age)>=float(reload_state.duration):
		var a:Dictionary=ammo(int(reload_state.index));var amount:int=mini(int(a.capacity)-int(a.mag),int(a.reserve));a.mag=int(a.mag)+amount;a.reserve=int(a.reserve)-amount;reload_state.clear()
		studio._set_status("Reloaded: "+ammo_label())
func firearm_owned(index:int)->void:
	if index>=0:owned_guns[index]=true
func melee_move(role:String,index:int)->String:
	var combos:Dictionary={"Knife":["thrust","thrust","reverse slash"],"Axe":["overhead","low slash","reverse slash"],"Katana":["slash","reverse slash","thrust"],"Bat":["slash","reverse slash","overhead"],"Berserk":["overhead","low slash","reverse slash"],"Lancer":["thrust","thrust","spear sweep"]}
	var moves:Array=combos.get(role,["slash","reverse slash","thrust","low slash"])
	return moves[posmod(index,moves.size())]
var role_weapon: Dictionary = {}
var last_attack: Dictionary = {}
var rng := RandomNumberGenerator.new()
var combat_data: Dictionary = {}
var ai_clock := 0.0
var sense_positions:Dictionary={}
var sense_velocities:Dictionary={}
func sense_velocity(id:int)->Vector3:
	if not sense_velocities.has(id):sense_velocities[id]=studio.runtime.velocity(id)
	return sense_velocities[id]
func sense_center(id:int)->Vector3:
	if not sense_positions.has(id):sense_positions[id]=studio.runtime.center(id)
	return sense_positions[id]
var simulation_time := 0.0
var held_fire_at:float=0.0
var grab_overlay
var hold_rotate := false
var undo_stack: Array = []
func _init(host)->void:
	studio=host
	brain=HomerBrain.new(host,self);weapon_fx=WeaponFX.new(host)
	player_tools=PlayerTools.new(host,self)
	rng.seed=48161
	var data=JSON.parse_string(FileAccess.get_file_as_string("res://assets/gtaiv/sandbox/profiles.json"))
	if data is Dictionary:combat_data=data
	grab_overlay=preload("res://scripts/grab_indicator.gd").new()
	studio.render_image.add_child(grab_overlay)
	grab_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
func spawn(role:String,at:Vector3=Vector3.INF,body:String="Average",team:int=0,custom:PackedFloat32Array=PackedFloat32Array())->int:
	var smart:bool=role.begins_with("Smart ")
	if smart:role=role.trim_prefix("Smart ")
	var quiet_variant:bool=smart and role=="Stealth Criminal"
	if quiet_variant:role="Criminal"
	if role in ["Hero","Controlled Homer"] and (studio.agents.has(hero) or studio.taxi_drive):return -1
	var before: Array=studio.agents.keys()
	studio._spawn_homer(at,role,body,team,custom)
	var id:int=studio.selected
	if before.has(id) or not studio.agents.has(id):return -1
	roles[id]=role
	studio.agents[id]["role"]=role
	studio.agents[id]["health"]=200.0
	studio.recovery.profiles[id]=role.to_lower() if role!="Homer" else "normal"
	var position:Vector3=studio.runtime.center(id)
	brains[id]={"state":"Idle","goal":position,"timer":rng.randf_range(0.1,1.5),"target":-1,"move":Vector2.ZERO,"heading":0.0,"alert":0.0,"last_seen":position,"home":position}
	brain.register(id)
	if smart or role in ["Criminal","Terrorist","Bomber"]:brain.living.register(id,role)
	if quiet_variant:
		brain.living.profiles[id]["quiet_variant"]=true
		brain.living.profiles[id].aggression=maxf(.72,float(brain.living.profiles[id].aggression))
		studio.agents[id]["smart_role"]="Stealth Criminal"
	role_weapon[id]=_find_weapon("pistol") if role in ["Sheriff","Criminal","Bomber"] else _npc_weapon(role) if role in ["Cop","Bandit","SWAT","Terrorist"] else -1
	if role in ["Cop","Bandit","Sheriff","SWAT","Criminal","Terrorist","Bomber"]:_role_hat(id,"Cop" if role=="SWAT" else role)
	if Fighters.PROFILES.has(role):Fighters.decorate(studio,id,role)
	if role in ["Hero","Controlled Homer"]:
		hero=id
		if studio.catalog!=null:studio.agents[id].team=studio.catalog.player_team
	else:undo_stack.append(["homer",id])
	if brain.physical(id) and role!="Controlled Homer":
		var tag:=Label3D.new();tag.font_size=30;tag.pixel_size=0.0025;tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED;tag.no_depth_test=false
		studio.agents[id]["root"].add_child(tag);studio.agents[id]["brain_label"]=tag
	studio._apply_body_palette(id)
	studio._set_status(role+" spawned")
	return id
func _hat_piece(parent:Node3D,mesh:Mesh,position:Vector3,color:Color)->void:
	var part:=MeshInstance3D.new();part.mesh=mesh
	var mat:=StandardMaterial3D.new();mat.albedo_color=color;part.material_override=mat
	parent.add_child(part);part.position=position
func _role_hat(id:int,role:String)->void:
	var actor:Dictionary=studio.agents[id];var head:MeshInstance3D=actor["nodes"][12]
	var rest:Dictionary=actor["rig"][12];var a:Array=rest["frame"]["rot"]
	var q:=Quaternion(float(a[0]),float(a[1]),float(a[2]),float(a[3])).normalized()
	var up:=Vector3.UP if (q*Vector3.UP).z>=0.0 else Vector3.DOWN
	var ahead:Vector3=q.inverse()*Vector3(0,-1,0);ahead=(ahead-up*ahead.dot(up)).normalized()
	if ahead.length_squared()<0.01:return
	var hat:=Node3D.new();hat.name="RoleHat";head.add_child(hat)
	hat.basis=Basis(ahead.cross(up).normalized(),up,-ahead)
	var r:float=float(rest["radius"]);var h:float=float(rest.get("half",0.0))
	hat.position=up*(h+r*0.66)
	var main:=CylinderMesh.new();main.top_radius=r*0.95;main.bottom_radius=r*1.05;main.height=r*0.62
	if role=="Sheriff":
		var brim:=CylinderMesh.new();brim.top_radius=r*1.85;brim.bottom_radius=r*1.85;brim.height=r*0.12
		_hat_piece(hat,brim,Vector3.ZERO,Color(0.34,0.20,0.11))
		main.top_radius=r*0.78;main.bottom_radius=r*1.02;main.height=r*1.1
		_hat_piece(hat,main,Vector3.UP*r*0.57,Color(0.42,0.26,0.14))
		var band:=CylinderMesh.new();band.top_radius=r*1.01;band.bottom_radius=r*1.04;band.height=r*0.17
		_hat_piece(hat,band,Vector3.UP*r*0.16,Color(0.14,0.09,0.05))
	elif role=="Cop":
		_hat_piece(hat,main,Vector3.UP*r*0.18,Color(0.08,0.15,0.30))
		var brim:=BoxMesh.new();brim.size=Vector3(r*1.65,r*0.14,r*0.92)
		_hat_piece(hat,brim,Vector3(0,-r*0.03,-r*0.88),Color(0.035,0.045,0.075))
		var badge:=SphereMesh.new();badge.radius=r*0.19;badge.height=r*0.38
		_hat_piece(hat,badge,Vector3(0,r*0.24,-r*0.94),Color(0.94,0.74,0.27))
	else:
		var dome:=SphereMesh.new();dome.radius=r*1.04;dome.height=r*1.55
		_hat_piece(hat,dome,Vector3.UP*r*0.25,Color(0.22,0.16,0.16))
		var cuff:=CylinderMesh.new();cuff.top_radius=r*1.08;cuff.bottom_radius=r*1.08;cuff.height=r*0.30
		_hat_piece(hat,cuff,Vector3.DOWN*r*0.04,Color(0.11,0.09,0.10))
	actor["role_hat"]=hat
var native_weapon_power:Dictionary={}
func weapon_power(weapon:int)->float:
	return float(_weapon_data(weapon).get("force",0.0))
func weapon_damage(weapon:int)->float:
	return float(_weapon_data(weapon).get("damage",0.0))
func _weapon_data(weapon:int)->Dictionary:
	if native_weapon_power.is_empty():
		var data:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/gtaiv/native_weapon_power.json"))
		if data is Dictionary:native_weapon_power=data
	if weapon<0 or weapon>=studio.runtime.weapon_count():return {}
	return native_weapon_power.get(str(studio.runtime.weapon_name(weapon)).to_lower().trim_prefix("weapon_"),{})
func weapon_interval(weapon:int)->float:
	return WeaponFX.cadence(str(studio.runtime.weapon_name(weapon))) if weapon>=0 and weapon<studio.runtime.weapon_count() else 0.28
func _npc_weapon(role:String)->int:
	var choices:Array=["pistol","pistol","deagle","mp5"] if role in ["Cop","Sheriff","SWAT"] else ["pistol","micro_uzi","shotgun","ak47"]
	var index:int=_find_weapon(str(choices[rng.randi_range(0,choices.size()-1)]))
	return index if index>=0 else _find_weapon("pistol")
func shot_feedback(id:int,origin:Vector3,dir:Vector3)->void:
	if not studio.agents.has(id):return
	var weapon:int=studio.weapon_idx if id==hero else int(role_weapon.get(id,-1))
	var name:String=str(studio.runtime.weapon_name(weapon)) if weapon>=0 and weapon<studio.runtime.weapon_count() else "pistol"
	weapon_fx.flash(id,origin,dir,name)
	play_gun_audio(origin,weapon,id)
func play_gun_audio(origin:Vector3,weapon:int,source:int=-1)->void:
	MusicManager.combat_event()
	var name:String=str(studio.runtime.weapon_name(weapon)) if weapon>=0 and weapon<studio.runtime.weapon_count() else "pistol"
	var family:String=WeaponFX.family(name)
	brain.living.hear(origin,source)
	brain.threats.sound(origin,source,float({"pistol":22.0,"smg":25.0,"shotgun":31.0,"rifle":34.0,"heavy":42.0}.get(family,22.0)))
	weapon_fx.audio(origin,family,studio.gun_audio_db)
func _find_weapon(name:String)->int:
	for i in range(studio.runtime.weapon_count()):
		if str(studio.runtime.weapon_name(i)).to_lower()==name or str(studio.runtime.weapon_name(i)).to_lower()=="weapon_"+name:return i
	return -1
func remove(id:int)->void:
	if studio.mechanisms!=null and studio.mechanisms.chips.has(id):studio.mechanisms.remove(int(studio.mechanisms.chips[id]))
	brain.remove(id);weapon_fx.forget(id)
	sense_positions.erase(id);sense_velocities.erase(id);roles.erase(id);brains.erase(id);pending.erase(id);last_attack.erase(id);role_weapon.erase(id)
	if id==hero:
		if studio.player_motion!=null:studio.player_motion.leave()
		player_tools.reset();hero=-1;hero_melee.clear();hero_queued=false;fighter_loadout="Fighter"
	part_pins.erase(id)
	if id==selected_body:selected_body=-1;selected_part=-1
func clear()->void:
	if studio.player_motion!=null:studio.player_motion.leave()
	player_tools.reset()
	brain.clear();weapon_fx.clear();part_pins.clear();pin_rotations.clear();selected_part=-1
	hero_melee.clear();hero_queued=false;hero_combo=0
	sense_positions.clear();sense_velocities.clear();roles.clear();brains.clear();pending.clear();last_attack.clear();role_weapon.clear();undo_stack.clear();hero=-1;selected_body=-1;selected_prop=null
	simulation_time=0.0;ai_clock=0.0;held_fire_at=0.0
	grab_overlay.hide()
func _hostile(a:int,b:int)->bool:
	if a==b:return false
	var x:String=roles.get(a,"Homer")
	var y:String=roles.get(b,"Homer")
	if x=="Cop":return y=="Bandit" or (y=="Hero" and float(brains[a].get("wanted_until",0.0))>simulation_time)
	if x=="Bandit":return y in ["Hero","Cop"]
	return false
func player_special(kind:String)->void:
	if not _alive(hero):return
	if kind=="Box guard" and fighter_attack(true):return
	var target:int=-1;var best:float=1.8
	for id in roles:
		if id==hero or not _alive(id):continue
		var d:float=studio.runtime.center(id).distance_to(studio.runtime.center(hero))
		if d<best:best=d;target=id
	brain.gesture(hero,kind,target,true)
func _alive(id:int)->bool:
	return studio.agents.has(id) and float(studio.agents[id]["health"])>0.0 and not studio.runtime.is_dead(id)
func _visible(a:Vector3,b:Vector3)->bool:
	if a.distance_squared_to(b)<0.000001:return true
	var q:=PhysicsRayQueryParameters3D.create(a,b,1)
	return studio.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _target(id:int)->int:
	var p:Vector3=studio.runtime.center(id)
	var best:float=15.0
	var found:=-1
	for other in roles:
		if not _alive(other) or not _hostile(id,other):continue
		var at:Vector3=studio.runtime.center(other)
		var d:=p.distance_to(at)
		if d<best and _visible(p+Vector3.UP*0.4,at+Vector3.UP*0.4):best=d;found=other
	return found
func _direction(id:int,goal:Vector3)->Vector3:
	return brain.exploration.direction(id,sense_center(id),goal)
func _local_direction(id:int,goal:Vector3)->Vector3:
	var p:Vector3=sense_center(id)
	var d:=goal-p;d.y=0.0
	if d.length()<0.15:return Vector3.ZERO
	d=d.normalized()
	var origin:=Vector3(p.x,p.y-0.25,p.z)
	var b:Dictionary=brains.get(id,{})
	var side:float=float(b.get("avoid_side",1.0 if id%2==0 else -1.0))
	var distance:float=Vector2(goal.x-p.x,goal.z-p.z).length()
	var lookahead:float=minf(distance,1.40 if bool(b.get("run",false)) else 0.95)
	var neighbors:Array[Vector3]=[]
	for other in roles:
		if other==id or not studio.agents.has(other):continue
		var q:Vector3=sense_center(other)
		if q.distance_squared_to(p)>6.25 or absf(q.y-p.y)>0.9:continue
		var v:Vector3=sense_velocity(other)
		q+=Vector3(v.x,0,v.z).limit_length(4.0)*0.18
		q.y=origin.y;neighbors.append(q)
	# Favor the previously successful side to avoid left/right oscillation in crowds.
	for angle in [0.0,side*0.55,-side*0.55,side*1.15,-side*1.15,side*1.57,-side*1.57]:
		var v:=d.rotated(Vector3.UP,angle)
		if not _visible(origin,origin+v*(lookahead+0.25)):continue
		var end:=origin+v*lookahead
		if studio.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(end+Vector3.UP*0.6,end-Vector3.UP*1.4)).is_empty():continue
		var crowded:=false
		for q in neighbors:
			if q.distance_squared_to(end)<0.20 and q.distance_squared_to(origin)>0.16:crowded=true;break
		if not crowded:
			if absf(angle)>0.1:b["avoid_side"]=signf(angle)
			return v
	return Vector3.ZERO
func _brain(id:int)->void:
	var b:Dictionary=brains[id]
	var p:Vector3=studio.runtime.center(id)
	var role:String=roles[id]
	var target_id:=_target(id)
	if target_id>=0:
		b["target"]=target_id;b["last_seen"]=studio.runtime.center(target_id);b["alert"]=simulation_time+4.0
	elif int(b["target"])>=0 and (not _alive(int(b["target"])) or float(b["alert"])<simulation_time):b["target"]=-1
	var enemy:int=b["target"]
	var goal:Vector3=b["goal"]
	var move_speed:=1.0
	if role=="Civilian":
		var threat:=-1
		for other in roles:
			if roles[other]=="Bandit" and _alive(other) and p.distance_to(studio.runtime.center(other))<3.2:threat=other;break
		if threat>=0 or float(b.get("alert",0.0))>simulation_time:
			var from:Vector3=studio.runtime.center(threat) if threat>=0 else b["last_seen"]
			goal=p+(p-from).normalized()*5.0;b["state"]="Flee";move_speed=1.0
		elif simulation_time>=float(b["timer"]) or p.distance_to(goal)<0.5:
			b["timer"]=simulation_time+rng.randf_range(2.0,5.0);goal=b["home"]+Vector3(rng.randf_range(-4,4),0,rng.randf_range(-4,4));b["state"]="Wander"
	elif enemy>=0 and _alive(enemy):
		goal=studio.runtime.center(enemy) if target_id>=0 else b["last_seen"]
		var d:float=p.distance_to(goal)
		var personality:Array=combat_data.get(role,[])
		var armed:bool=id!=hero and int(role_weapon.get(id,-1))>=0 and role in ["Cop","Bandit","Sheriff","SWAT","Criminal","Terrorist","Bomber"]
		if target_id>=0 and d<(8.0 if armed else 1.45):
			b["state"]="Attack";b["move"]=Vector2.ZERO
			var aim:=goal-p;b["heading"]=atan2(-aim.x,-aim.z)
			_attack(id,enemy,armed)
			return
		b["state"]="Pursue" if target_id>=0 else "Investigate";move_speed=1.0
	elif simulation_time>=float(b["timer"]) or p.distance_to(goal)<0.5:
		b["timer"]=simulation_time+rng.randf_range(3,6);goal=b["home"]+Vector3(rng.randf_range(-4,4),0,rng.randf_range(-4,4));b["state"]="Patrol"
	b["goal"]=goal
	var direction:=_direction(id,goal)
	if p.distance_to(goal)<0.45:direction=Vector3.ZERO
	b["move"]=Vector2(0,move_speed) if direction.length_squared()>0.1 else Vector2.ZERO
	if direction.length_squared()>0.1:b["heading"]=atan2(-direction.x,-direction.z)
func _attack(id:int,enemy:int,armed:bool)->void:
	if studio.fighting_disabled:return
	if not armed:brain.attack(id,enemy);return
	if brain.physical(id):
		if armed:
			if id==hero:role_weapon[id]=studio.weapon_idx
			if simulation_time>=float(last_attack.get(id,0.0)):
				brain._gun(id,enemy);last_attack[id]=simulation_time+0.45
		else:brain.attack(id,enemy)
		return
	if studio.recovery.shot_locked(id) or pending.has(id) or studio.recovery.action_states.has(id) or studio.recovery.rising(id) or studio.runtime.is_fallen(id) or simulation_time<float(last_attack.get(id,0.0)):return
	var role:String=roles.get(id,"Hero")
	var clip: String="pistol_fire" if armed else ("hero_melee_hook_r" if role=="Hero" else ("civilian_melee_jab" if role=="Civilian" else role.to_lower()+"_melee_jab"))
	if id==hero and armed:
		var name: String=str(studio.runtime.weapon_name(studio.weapon_idx)).to_lower() if studio.weapon_idx>=0 else "pistol"
		if name.contains("ak") or name.contains("rifle"):clip="rifle_fire"
		elif name.contains("smg"):clip="smg_fire"
		elif name.contains("shotgun"):clip="shotgun_fire"
	if not armed:
		var choices:Array=[]
		for name in studio.recovery.clips:
			if str(name).begins_with(role.to_lower()+"_melee_"):choices.append(name)
		if not choices.is_empty():clip=choices[rng.randi_range(0,choices.size()-1)]
	studio._release_native_authority(id)
	var target_dir:Vector3=studio.runtime.center(enemy)-studio.runtime.center(id)
	if not studio.recovery.action(id,clip,atan2(-target_dir.x,-target_dir.z)):return
	var duration:float=studio.recovery.clips[clip]["duration"]
	var hit_time:float=minf(duration*(0.32 if armed else 0.47),0.65)
	var stats:Dictionary=combat_data.get("melee",{})
	pending[id]={"target":enemy,"at":simulation_time+hit_time,"armed":armed,"damage":float(stats.get("damage",6.0)),"range":float(stats.get("range",1.6))}
	last_attack[id]=simulation_time+duration+0.1
func _hit(id:int,attack:Dictionary)->void:
	var other:int=attack["target"]
	if not _alive(id) or not _alive(other) or not studio.recovery.action_states.has(id):return
	var p:Vector3=studio.runtime.center(id);var q:Vector3=studio.runtime.center(other)
	var d:=q-p;var armed:bool=attack["armed"]
	if d.length()>(12.0 if armed else float(attack["range"])+0.15):return
	var frames:PackedFloat32Array=studio.runtime.part_frames(id)
	var target_frames:PackedFloat32Array=studio.runtime.part_frames(other)
	if frames.size()!=147 or target_frames.size()!=147:return
	var hand:int=16 if str(studio.recovery.action_states[id]["clip"]).ends_with("_l") else 20
	var origin:=Vector3(frames[hand*7],frames[hand*7+2],-frames[hand*7+1])
	var chest:=Vector3(target_frames[70],target_frames[72],-target_frames[71])
	var ray:Vector3=(chest-origin).normalized()
	if armed:shot_feedback(id,origin,ray)
	var pick:PackedFloat32Array=studio._actor_ray_pick(other,origin,chest+ray*0.5)
	if pick.size()!=4:return
	q=Vector3(pick[1],pick[2],pick[3]);var part:int=int(pick[0])
	if not armed and origin.distance_to(q)>0.85:return
	if not _visible(origin,q):return
	d=q-origin
	if not armed:
		var motion:PackedFloat32Array=studio.runtime.part_motion(id)
		var velocity:Vector3=Vector3(motion[hand*6],motion[hand*6+2],-motion[hand*6+1]) if motion.size()==126 else Vector3.ZERO
		if velocity.length()<0.40:return
		var impulse:Vector3=velocity.normalized()*clampf(velocity.length()*6.0,3.0,62.0)
		brain._melee_contact(other,part,q,impulse,velocity.length(),float(attack["damage"]),id)
		return
	studio._release_taxi_hold(other)
	studio._release_native_authority(other)
	if armed:
		pending.erase(other)
		if studio.awareness_controller!=null and not studio.recovery.shot_locked(other):studio.awareness_controller.interrupt(other)
		if studio.injuries!=null:studio.injuries.before_hit(other)
		studio.recovery.shot_interrupt(other)
	if studio.recovery.frozen.has(other):studio.recovery.freeze(other,false)
	var hp:float=studio.agents[other]["health"]
	var attacker:=PackedFloat32Array()
	for bone in [0,8,10,12]:attacker.append_array(frames.slice(bone*7,bone*7+3))
	studio.runtime.set_attacker(other,attacker,0)
	if armed:
		var weapon:int=studio.weapon_idx if id==hero else int(role_weapon.get(id,-1))
		if weapon<0:weapon=_find_weapon("pistol")
		if weapon>=0:
			var result:float=-1.0
			if part==12:
				result=brain.weapon_reaction(other,weapon,part,q,d.normalized(),hp,studio.shot_force if studio.reduced_shot_force else 0.0,true)
			else:result=studio.runtime.reaction_shot(other,weapon,part,q,d.normalized(),hp,studio.shot_force) if studio.reduced_shot_force else studio.runtime.weapon_shot(other,weapon,part,q,d.normalized(),hp)
			if result>=0:
				if studio.injuries!=null:studio.injuries.firearm_hit(other,part,q,weapon_damage(weapon),weapon_power(weapon),weapon)
				hp=result
				if part==12:brain.fatal_hit(other,q,false,part,d.normalized())
			if studio.impact_fx!=null:studio.impact_fx.emit(q,-d.normalized(),14)
			studio._voxel_hit(other,part,q,d.normalized())
	studio.agents[other]["health"]=hp
	studio.hit_marks[other]={"point":q,"time":studio.face_clock}
	if brains.has(other):brains[other]["alert"]=simulation_time+7.0;brains[other]["last_seen"]=p;brains[other]["last_attacker"]=id
	if id==hero:
		for cop in roles:
			if roles[cop]=="Cop" and studio.runtime.center(cop).distance_to(p)<12:brains[cop]["wanted_until"]=simulation_time+12.0
func _hero_strike_start()->void:
	if not _alive(hero) or studio.recovery.shot_locked(hero) or studio.recovery.rising(hero) or studio.runtime.is_fallen(hero):return
	if studio.recovery.action_states.has(hero):hero_queued=true;return
	var target:int=brain._player_target()
	var heading:float=studio.yaw
	if target>=0:
		var d:Vector3=studio.runtime.center(target)-studio.runtime.center(hero)
		heading=atan2(-d.x,-d.z)
	var moves:Array[String]=["hero_melee_hook_l","hero_melee_hook_r","hero_melee_uppercut_r","hero_melee_knee"]
	var clip:String=moves[hero_combo%moves.size()]
	studio._release_native_authority(hero)
	if not studio.recovery.action(hero,clip,heading):return
	var st:Dictionary=studio.recovery.action_states[hero]
	st["hero_combat"]=true;st["hero_heading"]=heading;st["playback"]=1.20
	var part:int=16 if clip.ends_with("_l") else (5 if clip.ends_with("_knee") else 20)
	var f:PackedFloat32Array=studio.runtime.part_frames(hero)
	if f.size()!=147:studio.recovery.interrupt_action(hero);return
	hero_melee={"part":part,"prev":brain._p(f,part),"hit":false,"clip":clip,"target":target}
	hero_combo+=1;hero_queued=false
	brain.voice.speak(hero,"effort",1)

func _hero_strike_contact(dt:float)->void:
	if hero_melee.is_empty():return
	if not _alive(hero) or studio.recovery.shot_locked(hero):hero_melee.clear();hero_queued=false;return
	var f:PackedFloat32Array=studio.runtime.part_frames(hero)
	if f.size()!=147:hero_melee.clear();return
	var part:int=hero_melee["part"];var previous:Vector3=hero_melee["prev"];var now:Vector3=brain._p(f,part)
	hero_melee["prev"]=now
	var st:Dictionary=studio.recovery.action_states.get(hero,{})
	if st.is_empty():hero_melee.clear();return
	var phase:float=float(st["t"])/float(studio.recovery.clips[st["clip"]]["duration"])
	var movement:Vector3=now-previous
	if bool(hero_melee["hit"]) or phase<0.16 or phase>0.88 or movement.length()<0.005:return
	# Hero reports a Swing only on swept contact; the shared physical contact
	# policy decides whether an exceptional native reaction is warranted.
	var v:Vector3=movement/maxf(dt,0.001)
	var victim:int=-1;var best:float=INF;var hit:=Vector3.ZERO;var hit_part:int=-1
	for other in roles:
		if other==hero or not _alive(other):continue
		var pick:PackedFloat32Array=studio._actor_ray_pick(other,previous,now+movement.normalized()*0.065)
		if pick.size()!=4:continue
		var point:=Vector3(pick[1],pick[2],pick[3]);var distance:float=point.distance_to(previous)
		if distance<best and _visible(previous,point):victim=other;best=distance;hit=point;hit_part=int(pick[0])
	if victim<0:return
	hero_melee["hit"]=true
	var impulse:Vector3=v.normalized()*clampf(v.length()*6.5,5.0,62.0)
	brain._melee_contact(victim,hit_part,hit,impulse,v.length(),float(combat_data.get("melee",{}).get("damage",6.0)),hero,0.65)

func equip_fighter(_role:String)->void:
	if not _alive(hero):return
	holster_player_weapons();fighter_loadout="Fighter";studio._sandbox_tool("Hero melee")
func pickup_fighter_weapon()->void:
	studio._set_status("Player weapons are disabled")
func fighter_attack(guard:bool=false)->bool:
	if not _alive(hero) or studio.session_mode!=2 or equipped!="Fists" or fighter_loadout in ["Fighter","Sheriff"]:return false
	var role:String=fighter_loadout
	var range_limit:float=float(Fighters.PROFILES[role].reach)+0.2
	var target:int=-1;var p:Vector3=studio.runtime.center(hero);var forward:=Vector3(-sin(studio.yaw),0,-cos(studio.yaw))
	for other in roles:
		if not _alive(other) or not Fighters.enemies(studio,hero,other):continue
		var at:Vector3=studio.runtime.center(other);var gap:Vector3=at-p
		if gap.length()<range_limit and forward.dot(gap.normalized())>0.15 and _visible(p,at):target=other;range_limit=gap.length()
	var hand:int=16 if role=="Ninja" and fighter_attack_count%2==1 else 20
	if not is_instance_valid(Fighters.weapon_body(studio,hero,hand)):hand=20 if is_instance_valid(Fighters.weapon_body(studio,hero,20)) else 16
	if not is_instance_valid(Fighters.weapon_body(studio,hero,hand)):return false
	var move:String="guard" if guard else melee_move(role,fighter_attack_count)
	if Fighters.start_attack(brain,hero,target,role,hand,move):fighter_attack_count+=1
	return true

func player_attack(armed:bool,screen:Vector2=Vector2.INF)->void:
	if studio.taxi_drive or studio.taxi_holds.has(hero):return
	if not armed and studio.session_mode==2:
		if fighter_attack():return
		if _alive(hero):brain.attack(hero,brain._player_target(),"Punch","Right",0.70)
		return
	if armed:
		if _alive(hero):
			equipped="Gun";brain.request_player_fire(screen)
		return
	if studio.session_mode==5:
		if fighter_loadout not in ["Fighter","Sheriff"]:studio.player_motion.request_melee()
		else:studio.player_motion.request_strike()
		return
	if studio.session_mode==1:
		_hero_strike_start();return
	if not _alive(hero) or studio.recovery.shot_locked(hero) or studio.recovery.action_states.has(hero) or studio.recovery.rising(hero):return
	var p:Vector3=studio.runtime.center(hero);var best:float=12.0 if armed else 1.75;var hit:=-1
	var view_direction:=Vector3(-sin(studio.yaw),0,-cos(studio.yaw))
	if screen.is_finite():
		var vp:Vector2=studio._view_point(screen)
		var origin:Vector3=studio.cam.project_ray_origin(vp)
		var ray:Vector3=studio.cam.project_ray_normal(vp)
		var distance_limit:=100.0
		for id in roles:
			if id==hero or not _alive(id):continue
			var picked:PackedFloat32Array=studio._actor_ray_pick(id,origin,origin+ray*40.0)
			if picked.size()!=4:continue
			var point:=Vector3(picked[1],picked[2],picked[3])
			if origin.distance_to(point)<distance_limit and p.distance_to(point)<best and _visible(p,point):
				hit=id;distance_limit=origin.distance_to(point)
		if hit>=0:_attack(hero,hit,armed);return
	for id in roles:
		if id==hero or not _alive(id):continue
		var at:Vector3=studio.runtime.center(id);var d:float=p.distance_to(at)
		var front:=view_direction
		if d<best and front.dot((at-p).normalized())>0.15 and _visible(p,at):best=d;hit=id
	if hit>=0:_attack(hero,hit,armed)
	else:
		if not armed:brain.attack(hero,-1);return
		if brain.physical(hero):return
		var name:=_gun_clip("fire") if armed else "hero_melee_hook_r"
		studio._release_native_authority(hero)
		studio.recovery.action(hero,name,studio.yaw)
func tick(dt:float,move:Vector2)->void:
	_tick_pin_rotation(dt)
	simulation_time+=dt;ai_clock+=dt
	_tick_reload(dt)
	player_tools.limit_camera_input()
	if studio.session_mode==5 and equipped=="Gun" and _alive(hero) and not studio.free_move and not studio.taxi_drive and studio.weapon_idx>=0 and (not brain.blocked(hero) or studio.recovery.shot_locked(hero)):
		var held:bool=studio.mouse_down or "Attack" in studio.control_touches.values()
		if held and simulation_time>=held_fire_at and not brain.player_fire_pending and FloatingWeapon.resolve_model(str(studio.runtime.weapon_name(studio.weapon_idx))) in ["smg","ak47"]:
			held_fire_at=simulation_time+weapon_interval(studio.weapon_idx);brain.request_player_fire(Vector2.INF)
	brain.tick(dt,move)
	if studio.session_mode!=5:
		brain.player_aim_tick(dt,move)
		player_tools.tick(dt,move)
	else:
		var f:PackedFloat32Array=studio.runtime.part_frames(hero) if studio.agents.has(hero) else PackedFloat32Array()
		if f.size()==147:player_tools.update_head_tracking(hero,f,dt)
	player_tools.rotate_tick(dt)
	var reevaluate:=ai_clock>=0.16
	if reevaluate:ai_clock=0.0
	for id in studio.agents:
		if not roles.has(id) or studio.agents[id].has("lan_guest"):continue
		if studio.click_walk_id==id and id!=hero:continue
		if studio._skate_owns(id) or brain.custom_rise.has(id):continue
		if studio.session_mode==5 and id==hero:
			if brain.restrained.has(id):
				studio.runtime.walk(id,0.0,0.0,studio.yaw);continue
			if studio.recovery.action_states.has(id):
				studio.recovery.action_tick(id,dt);_hero_strike_contact(dt)
			else:
				hero_queued=false
				studio.player_motion.tick(move,dt)
			continue
		if studio.fire_system!=null and studio.fire_system.active(id):continue
		if brain.physical(id) or brain.actions.has(id) or brain.restrained.has(id) or brain.player_aiming.has(id):continue
		if studio.taxi_holds.has(id):
			studio.runtime.walk(id,0.0,0.0,studio.yaw);pending.erase(id);continue
		if not studio.native_walk_enabled:studio.runtime.walk(id,0.0,0.0,studio.yaw)
		if not _alive(id) or studio.recovery.frozen.has(id) or studio.recovery.shot_locked(id) or studio.freefall_actors.has(id):
			studio.runtime.walk(id,0.0,0.0,studio.yaw);continue
		if studio.drag_id==id:studio.runtime.walk(id,0.0,0.0,studio.yaw);studio.recovery.interrupt_action(id);studio.recovery.cancel(id);pending.erase(id);continue
		if pending.has(id) and simulation_time>=float(pending[id]["at"]):
			var a:Dictionary=pending[id];pending.erase(id);_hit(id,a)
		studio.recovery.action_tick(id,dt)
		if id==hero and studio.session_mode==1:
			_hero_strike_contact(dt)
			if hero_queued and not studio.recovery.action_states.has(id):_hero_strike_start()
		if (studio.recovery.action_states.has(id) and not studio.recovery.action_states[id].get("upper",false)) or studio.recovery.rising(id):
			studio.runtime.walk(id,0.0,0.0,studio.yaw);continue
		if studio.runtime.task_running(id) and not (studio.native_walk_enabled and studio.runtime.is_balancing(id)) and not studio.recovery.active(id) and not studio.recovery.action_states.has(id) and not studio._native_owns(id):
			studio.runtime.walk(id,0.0,0.0,studio.yaw);continue
		if id==hero:
			studio.recovery.aim_states.erase(id)
			studio.recovery.gait="walk" if player_tools.crouched else ("sprint" if sprint else ("run" if PCBindings.down("sprint") else "walk"))
			studio.runtime.walk(id,0.0,0.0,studio.yaw)
			# Hero is explicitly original animation locomotion, independent of native walk toggle.
			if studio.agents[id].get("native_fitted",false):studio._walk_actor(id,move*(0.45 if player_tools.crouched else 1.0),studio.yaw,dt,false,sprint)
			elif not studio._awareness_busy(id):studio.recovery.locomotion(id,move*(0.45 if player_tools.crouched else 1.0),studio.yaw,dt,false,studio.get_world_3d())
		elif roles[id]!="Homer" and ai_enabled:
			if reevaluate:_brain(id)
			var b:Dictionary=brains[id]
			studio.recovery.gait="run" if b["state"] in ["Flee","Pursue"] else "walk"
			studio._set_native_move(id,b["move"],float(b["heading"]),Locomotion.target_speed(studio.recovery.gait=="run"))
			if not studio._native_wants_control(id):studio._walk_actor(id,b["move"],float(b["heading"]),dt,false,studio.recovery.gait=="run")
		else:
			studio.runtime.walk(id,0.0,0.0,studio.yaw)
			if studio.recovery.active(id):studio.recovery.cancel(id)
func _gun_clip(suffix:String)->String:
	var name:String=str(studio.runtime.weapon_name(studio.weapon_idx)).to_lower() if studio.weapon_idx>=0 else "pistol"
	var family:String="pistol"
	if name.contains("ak") or name.contains("rifle") or name.contains("m4") or name.contains("m40") or name.contains("sniper"):family="rifle"
	elif name.contains("smg") or name.contains("mp5") or name.contains("uzi"):family="smg"
	elif name.contains("shotgun") or name.contains("baretta"):family="shotgun"
	return family+"_"+suffix

func tackle_target()->void:
	if not _alive(hero) or studio.recovery.shot_locked(hero):return
	var at:Vector3=studio.runtime.center(hero)
	var best:float=2.0;var target:int=-1
	for id in roles:
		if id==hero or not _alive(id):continue
		var d:float=at.distance_to(studio.runtime.center(id))
		if d<best and _visible(at,studio.runtime.center(id)):best=d;target=id
	if target<0:return
	for id in [hero,target]:
		studio._release_native_authority(id)
		studio.recovery.interrupt_action(id);studio.recovery.cancel(id)
		studio._clear_native_follow(id)
		pending.erase(id)
	var code:int=studio.runtime.tackle(hero,target,0)
	studio._set_status("Native Delirium tackle" if code>=0 else "Tackle rejected: "+str(studio.runtime.last_error()))

func beam_tick()->void:
	player_tools.visual_tick()
	if player_tools.equipped() or studio.frontend_active or not studio._holding():
		grab_overlay.hide();return
	var end:Vector3=Vector3.INF
	if studio.drag_id>=0 and studio.agents.has(studio.drag_id):
		var f:PackedFloat32Array=studio.runtime.part_frames(studio.drag_id)
		var j:int=studio.drag_part*7
		if j>=0 and j+6<f.size():
			var q:Quaternion=studio.ZUP*Quaternion(f[j+3],f[j+4],f[j+5],f[j+6])
			end=Vector3(f[j],f[j+2],-f[j+1])+q*studio.grab_anchor_local
	elif studio.animal_drag_id>=0 and studio.sdk_animals.has(studio.animal_drag_id):
		end=studio._sdk_animal_anchor()
	elif is_instance_valid(studio.drag_prop):
		end=studio.drag_prop.to_global(studio.grab_prop_local)
	if not end.is_finite() or studio.cam.is_position_behind(end):
		grab_overlay.hide();return
	var sz:Vector2=studio.render_image.size
	var pixel:Vector2=studio.cam.unproject_position(end)*sz/Vector2(studio.render_view.size).max(Vector2.ONE)
	var finger:Vector2=studio.render_image.get_global_transform().affine_inverse()*studio.pointer
	grab_overlay.update_grab(pixel,finger,clampf(sz.y/720.0,0.65,1.5))
func release_part_pin(id:int,part:int)->void:
	if not part_pins.has(id) or not part_pins[id].has(part):return
	if studio.agents.has(id):studio.runtime.release(id,part)
	pin_rotations.erase(Vector2i(id,part))
	part_pins[id].erase(part)
	if part_pins[id].is_empty():part_pins.erase(id)
func freeze_target(on:bool)->void:
	if on:player_tools.fire_held=false
	if is_instance_valid(studio.drag_prop):selected_prop=studio.drag_prop
	var anchor:=Vector3.INF
	if studio.drag_id>=0:
		selected_body=studio.drag_id;selected_part=studio.drag_part;selected_prop=null
		var f:PackedFloat32Array=studio.runtime.part_frames(selected_body);var j:int=selected_part*7
		if j>=0 and f.size()>=j+7:
			var q:Quaternion=studio.ZUP*Quaternion(f[j+3],f[j+4],f[j+5],f[j+6])
			anchor=Vector3(f[j],f[j+2],-f[j+1])+q*studio.grab_anchor_local
	studio._end_pointer()
	if is_instance_valid(selected_prop):
		if bool(selected_prop.get_meta("map_geometry",false)):studio._set_status("Map geometry stays anchored");return
		selected_prop.freeze=on
		if on:
			selected_prop.linear_velocity=Vector3.ZERO
			selected_prop.angular_velocity=Vector3.ZERO
			for child in selected_prop.get_children():
				if child is MeshInstance3D:_freeze_flash(child)
		if not on:selected_prop.sleeping=false
	elif studio.agents.has(selected_body) and selected_part>=0:
		if not on:
			release_part_pin(selected_body,selected_part)
		else:
			if not anchor.is_finite():studio._set_status("Grab the part you want to pin first");return
			studio._release_native_authority(selected_body)
			release_part_pin(selected_body,selected_part)
			if studio.runtime.grab(selected_body,selected_part,anchor,anchor)<0:
				studio._set_status("Native part pin failed");return
			if not part_pins.has(selected_body):part_pins[selected_body]={}
			part_pins[selected_body][selected_part]=anchor
			var frames:PackedFloat32Array=studio.runtime.part_frames(selected_body)
			var k:int=selected_part*7
			if frames.size()>=k+7:
				pin_rotations[Vector2i(selected_body,selected_part)]=studio.ZUP*Quaternion(frames[k+3],frames[k+4],frames[k+5],frames[k+6]).normalized()
			_freeze_flash(studio.agents[selected_body].nodes[selected_part])
		studio._set_status("Part anchored; other joints remain physical" if on else "Part anchor released");return
	studio._set_status("Physgun: frozen" if on else "Physgun: released freeze")
func rotate_target(axis:Vector3,angle:float)->void:
	if studio.tool=="Move" and studio._holding():
		var turn:=Basis(axis.normalized(),angle)
		studio.revamp_move_basis=turn*studio.revamp_move_basis
		studio.revamp_move_offset=turn*studio.revamp_move_offset
		return
	if player_tools.equipped():
		player_tools.rotate(axis,angle);return
	if is_instance_valid(studio.drag_prop):selected_prop=studio.drag_prop
	if studio.drag_id>=0:selected_body=studio.drag_id;selected_prop=null
	if is_instance_valid(selected_prop):
		studio._end_pointer()
		if bool(selected_prop.get_meta("map_geometry",false)):studio._set_status("Use Map Maker to rotate geometry");return
		selected_prop.freeze=true
		selected_prop.rotate(axis,angle)
	elif studio.agents.has(selected_body):
		studio._end_pointer();studio._release_native_authority(selected_body);studio.recovery.freeze(selected_body,true)
		studio.recovery.rotate_frozen(selected_body,Vector3(axis.x,-axis.z,axis.y),angle)
func undo()->void:
	while not undo_stack.is_empty():
		var item:Array=undo_stack.pop_back()
		if item[0]=="homer" and studio.agents.has(item[1]):
			studio.selected=item[1];studio._remove_homer();return
		if item[0]=="spider" and studio.monsters.spiders.has(item[1]):
			studio.monsters.remove(item[1]);return
		if item[0]=="prop" and is_instance_valid(item[1]):
			studio._end_pointer();studio.props.erase(item[1]);item[1].queue_free();return

func reload_weapon()->void:
	if equipped!="Gun" or not _alive(hero) or studio.weapon_idx<0 or not reload_state.is_empty() or studio.recovery.shot_locked(hero):return
	var a:Dictionary=ammo(studio.weapon_idx)
	if int(a.mag)>=int(a.capacity) or int(a.reserve)<=0:return
	var clip:String=_gun_clip("reload")
	var duration:float=1.65 if clip=="pistol_reload" else 2.35 if clip=="shotgun_reload" else 2.1
	reload_state={"index":studio.weapon_idx,"age":0.0,"duration":duration,"clip":clip}
	brain.player_fire_pending=false;brain.player_fire_at=Vector3.INF
	studio._set_status("Reloading")

func throw_held()->void:
	var direction:Vector3=-studio.cam.global_basis.z
	if is_instance_valid(studio.drag_prop):
		var prop:RigidBody3D=studio.drag_prop
		brain.cortex.perception.mark(prop,hero,"throw");studio._end_pointer();prop.apply_central_impulse(direction*prop.mass*5.0)
	elif studio.drag_id>=0:
		var id:int=studio.drag_id;var part:int=studio.drag_part;var pos:Vector3=studio.drag_goal
		studio._end_pointer();studio.runtime.impulse(id,part,pos,direction*studio.strength*1.5)
func unfreeze_all()->void:
	studio._end_pointer()
	for id in part_pins.keys():
		for part in part_pins[id].keys():release_part_pin(id,part)
	part_pins.clear()
	for p in studio.props:
		if is_instance_valid(p) and not bool(p.get_meta("map_geometry",false)):p.freeze=false;p.sleeping=false
	for id in studio.recovery.frozen.keys():studio.recovery.freeze(id,false)

func weapon_muzzle_distance(weapon:int)->float:
	return FloatingWeapon.model_muzzle_distance(str(studio.runtime.weapon_name(weapon)))
func create_held_body(parent:Node3D,visual:Node3D,half:Vector3,mass:float)->RigidBody3D:
	var body:=RigidBody3D.new()
	body.mass=mass;body.freeze=true;body.freeze_mode=RigidBody3D.FREEZE_MODE_KINEMATIC
	body.collision_layer=0;body.collision_mask=0
	body.set_meta("half",half);body.set_meta("kind","Weapon")
	parent.add_child(body)
	var shape:=BoxShape3D.new();shape.size=half*2.0
	var collider:=CollisionShape3D.new();collider.shape=shape;body.add_child(collider)
	body.add_child(visual)
	return body
func release_weapon(id:int,body:RigidBody3D,hand:int)->void:
	if not is_instance_valid(body) or (not body.freeze and not body.has_meta("held_grip")):return
	var was_held:bool=body.has_meta("held_grip")
	Fighters.clear_attachment(body)
	body.remove_meta("held_grip");body.remove_meta("grip_owner")
	if was_held:
		body.set_meta("native_drop_grace",Engine.get_physics_frames()+90);body.set_meta("native_drop_owner",id)
	var f:PackedFloat32Array=studio.runtime.part_motion(id)
	var velocity:Vector3=Vector3.ZERO;var spin:Vector3=Vector3.ZERO
	if f.size()==126:
		velocity=Vector3(f[hand*6],f[hand*6+2],-f[hand*6+1]);spin=Vector3(f[hand*6+3],f[hand*6+5],-f[hand*6+4])
	body.reparent(studio,true);body.top_level=false;body.collision_layer=1;body.collision_mask=1
	body.freeze=false;body.sleeping=false;body.can_sleep=true
	body.linear_velocity=velocity;body.angular_velocity=spin
	if not studio.props.has(body):studio.props.append(body)
func equip_pickup(id:int,body:RigidBody3D)->void:
	if id==hero:return
	if not studio.agents.has(id) or not is_instance_valid(body):return
	var a:Dictionary=studio.agents[id]
	var incoming:int=int(body.get_meta("weapon_index",-1))
	drop_held_weapons(id)
	if body.has_meta("fighter_role"):
		studio.props.erase(body);body.reparent(a.root,true);a["team_weapon"]=body
		roles[id]=str(body.get_meta("fighter_role"))
		var f:PackedFloat32Array=studio.runtime.part_frames(id)
		if f.size()==147:Fighters.activate_grip(studio,id,body,20,f)
		return
	role_weapon[id]=incoming
	if a.get("revamp_dummy",false):roles[id]="Fighter"
	studio.props.erase(body)
	body.freeze=true;body.freeze_mode=RigidBody3D.FREEZE_MODE_KINEMATIC
	body.collision_layer=0;body.collision_mask=0
	body.reparent(a["root"],true)
	a["held_weapon_visual"]=body;a["held_weapon_index"]=int(body.get_meta("weapon_index"))
	if id==hero:firearm_owned(int(body.get_meta("weapon_index")))
func holster_player_weapons()->void:
	reload_state.clear()
	if not studio.agents.has(hero):return
	var a:Dictionary=studio.agents[hero]
	for key in ["held_weapon_visual","team_weapon","team_weapon_left"]:
		var body:Variant=a.get(key)
		if is_instance_valid(body):body.queue_free()
		a.erase(key)
	a["held_weapon_index"]=-1;role_weapon.erase(hero)
func pickup_player_gun()->int:
	return -1
func drop_held_weapons(id:int)->void:
	if not studio.agents.has(id):return
	var a:Dictionary=studio.agents[id]
	for key in ["held_weapon_visual","team_weapon","team_weapon_left"]:
		var body:Variant=a.get(key)
		if is_instance_valid(body) and body is RigidBody3D:release_weapon(id,body,16 if key=="team_weapon_left" else 20)
		a.erase(key)
	a["held_weapon_index"]=-1;role_weapon.erase(id)
func update_held_weapon(id:int)->void:
	if not studio.agents.has(id) or not roles.has(id):return
	if not _alive(id):drop_held_weapons(id);return
	var weapon:int=role_weapon.get(id,-1)
	if id==hero:weapon=studio.weapon_idx if equipped=="Gun" else -1
	var a:Dictionary=studio.agents[id]
	if studio.runtime.is_severed(id,20):
		var dropped:Variant=a.get("held_weapon_visual")
		if is_instance_valid(dropped) and dropped is RigidBody3D:release_weapon(id,dropped,20)
		a.erase("held_weapon_visual");role_weapon.erase(id);weapon=-1
	if int(a.get("held_weapon_index",-1))!=weapon:
		if is_instance_valid(a.get("held_weapon_visual")):a["held_weapon_visual"].queue_free()
		a.erase("held_weapon_visual");a["held_weapon_index"]=weapon
		if weapon>=0:
			var name:String=str(studio.runtime.weapon_name(weapon))
			var gun=FloatingWeapon.new();gun.set_model("revolver" if str(roles.get(id,""))=="Sheriff" else name)
			var half:=Vector3(0.06,0.075,maxf(0.15,FloatingWeapon.model_muzzle_distance(name)*0.62))
			var body:=create_held_body(a["root"],gun,half,0.8 if half.z<0.25 else 3.0)
			body.set_meta("kind","Gun");body.set_meta("weapon_index",weapon);a["held_weapon_visual"]=body
	if is_instance_valid(a.get("held_weapon_visual")) and not a.held_weapon_visual.has_meta("held_grip"):
		var f:PackedFloat32Array=studio.runtime.part_frames(id)
		if f.size()==147:Fighters.activate_grip(studio,id,a.held_weapon_visual,20,f)
	Fighters.visual(studio,id)


func spawn_melee_pickup(role:String,at:Vector3)->void:
	if not Fighters.PROFILES.has(role) or not studio._can_add_prop(1):return
	var root:Node3D=Fighters.pickup_model(role)
	var body:=RigidBody3D.new();body.mass=1.2;studio.add_child(body);body.global_position=at+Vector3.UP*.25
	body.set_meta("fighter_role",role);body.set_meta("fighter_slot","team_weapon");body.set_meta("kind","Melee weapon");body.set_meta("half",Vector3(.15,.15,.65));body.add_child(root)
	for spec in root.get_meta("weapon_shapes",[]):
		var shape:=BoxShape3D.new();shape.size=spec[0]
		var col:=CollisionShape3D.new();col.shape=shape;body.add_child(col);col.position=spec[1]
	studio.props.append(body);undo_stack.append(["prop",body])
	for id in roles:
		if _alive(id) and id!=hero and int(studio.agents[id].get("team",0))>0 and studio.runtime.center(id).distance_to(at)<1.1:
			equip_pickup(id,body);break

func _tick_pin_rotation(dt:float)->void:
	for key in pin_rotations.keys():
		if not studio.agents.has(key.x) or not part_pins.has(key.x) or not part_pins[key.x].has(key.y):
			pin_rotations.erase(key)
			continue
		var f:PackedFloat32Array=studio.runtime.part_frames(key.x)
		var j:int=key.y*7
		if f.size()<j+7:continue
		var q:Quaternion=studio.ZUP*Quaternion(f[j+3],f[j+4],f[j+5],f[j+6]).normalized()
		var error:Quaternion=(pin_rotations[key]*q.inverse()).normalized()
		if error.w<0.0:error=-error
		var angle:float=error.get_angle()
		if angle<0.002:continue
		var axis:Vector3=error.get_axis()
		var p:=Vector3(f[j],f[j+2],-f[j+1])
		var d:Dictionary=studio.agents[key.x].rig[key.y]
		var arm:Vector3=axis.cross(Vector3.UP if absf(axis.y)<0.9 else Vector3.RIGHT).normalized()*maxf(0.05,float(d.radius))
		var impulse:Vector3=axis.cross(arm).normalized()*clampf(angle*float(d.mass)*dt*35.0,0.0,3.0)
		studio.runtime.impulse(key.x,key.y,p+arm,impulse)
		studio.runtime.impulse(key.x,key.y,p-arm,-impulse)
func _freeze_flash(node:MeshInstance3D)->void:
	if node.mesh==null:return
	if freeze_flash_shader==null:
		freeze_flash_shader=Shader.new()
		freeze_flash_shader.code="shader_type spatial; render_mode unshaded,cull_front,blend_mix,depth_draw_never; uniform float opacity=1.0; void vertex(){VERTEX+=NORMAL*0.006;} void fragment(){ALBEDO=vec3(0.72,0.91,1.0);ALPHA=opacity;}"
	var shell:=MeshInstance3D.new()
	shell.mesh=node.mesh
	shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=freeze_flash_shader
	shell.material_override=mat
	node.add_child(shell)
	var tween:=shell.create_tween()
	tween.tween_method(func(v:float):mat.set_shader_parameter("opacity",v),1.0,0.0,0.65)
	tween.tween_callback(shell.queue_free)
