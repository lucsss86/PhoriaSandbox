extends RefCounted
## Server-owned room state. Pose reports originate in independent native clients;
## contacts are server adjudicated, not a replacement for the native solver.
const MAX_SPEED:=45.0
const MAX_AGE_MS:=450
const CONTACT_RADIUS:=0.62
const CONTACT_SPEED:=2.8
const COOLDOWN_MS:=1800
var players:Dictionary={}
var cooldowns:Dictionary={}
var event_serial:=0
func add(id:int)->void:
	players[id]={"at":-1,"position":Vector3.ZERO,"previous":Vector3.ZERO,"velocity":Vector3.ZERO,"motion":false,"bail":false,"bails":0,"total":0,"best":0,"hom":0,"injury":PackedInt32Array(),"credit":12000.0}
func remove(id:int)->void:
	players.erase(id)
	for key in cooldowns.keys():
		var pair:Vector2i=key
		if pair.x==id or pair.y==id:cooldowns.erase(key)
func reset()->void:
	players.clear();cooldowns.clear();event_serial=0
func submit(id:int,frame:Dictionary,now:int)->bool:
	if not players.has(id):return false
	var row:Dictionary=players[id]
	var f:PackedFloat32Array=frame["body"]
	var p:=Vector3(f[0],f[2],-f[1])
	var age:int=now-int(row["at"])
	var previous:Vector3=row["position"]
	var elapsed:float=maxf(0.001,float(age)*0.001)
	var moving:bool=int(row["at"])>=0 and age>0 and age<=MAX_AGE_MS
	# Remount/respawn or a long outage resets the swept segment. Never treat a
	# teleport as a high-speed collision. Rate/sequence checks are in LanServer.
	var velocity:Vector3=(p-previous)/elapsed if moving else Vector3.ZERO
	if velocity.length()>MAX_SPEED or p.distance_to(previous)>6.0:moving=false;velocity=Vector3.ZERO
	row["previous"]=previous if moving else p;row["position"]=p;row["velocity"]=velocity;row["motion"]=moving;row["at"]=now
	var bail:bool=frame["bail"]
	if bail and not bool(row["bail"]):row["bails"]=int(row["bails"])+1
	row["bail"]=bail
	var report:Dictionary=frame.get("report",{})
	if not report.is_empty():
		# Scores and injuries are bounded client-native observations, not a proof
		# of competitive fairness. The server owns the published aggregate.
		var credit:float=minf(12000.0,float(row["credit"])+minf(elapsed,2.0)*2500.0)
		var increment:int=int(report["total"])-int(row["total"])
		if increment>=0 and increment<=int(credit):
			row["total"]=int(report["total"]);row["best"]=maxi(int(row["best"]),mini(int(report["best"]),int(row["total"])));credit-=float(increment)
		row["credit"]=credit
		if bail:
			row["hom"]=maxi(int(row["hom"]),int(report["hom"]));row["injury"]=report["injury"].duplicate()
		else:row["injury"]=PackedInt32Array()
	return true
func contacts(now:int)->Array[Dictionary]:
	var events:Array[Dictionary]=[]
	var ids:Array=players.keys();ids.sort()
	for i in range(ids.size()):
		var a:int=ids[i];var x:Dictionary=players[a]
		if int(x["at"])<0 or now-int(x["at"])>MAX_AGE_MS or bool(x["bail"]) or not bool(x["motion"]):continue
		for j in range(i+1,ids.size()):
			var b:int=ids[j];var y:Dictionary=players[b]
			if int(y["at"])<0 or now-int(y["at"])>MAX_AGE_MS or bool(y["bail"]) or not bool(y["motion"]):continue
			if absi(int(x["at"])-int(y["at"]))>150:continue
			var key:=Vector2i(a,b)
			# Vector2i avoids untrusted string keys and gives one cooldown per pair.
			if now-int(cooldowns.get(key,-COOLDOWN_MS))<COOLDOWN_MS:continue
			var end:Vector3=x["position"]-y["position"]
			var start:Vector3=x["previous"]-y["previous"]
			var delta:Vector3=end-start
			var closest:Vector3=start+delta*clampf(-start.dot(delta)/maxf(delta.length_squared(),0.000001),0.0,1.0)
			var relative:Vector3=x["velocity"]-y["velocity"]
			if absf(closest.y)>0.85 or Vector2(closest.x,closest.z).length()>CONTACT_RADIUS:continue
			if relative.length()<CONTACT_SPEED or start.dot(delta)>=0.0:continue
			cooldowns[key]=now;event_serial+=1
			events.append({"id":event_serial,"a":a,"b":b,"speed":minf(relative.length(),MAX_SPEED)})
	return events
func snapshot(now:int)->Dictionary:
	var out:Dictionary={}
	for id in players:
		var p:Dictionary=players[id]
		out[id]={"total":p["total"],"best":p["best"],"bails":p["bails"],"hom":p["hom"],"injury":p["injury"],"live":int(p["at"])>=0 and now-int(p["at"])<=MAX_AGE_MS}
	return out
