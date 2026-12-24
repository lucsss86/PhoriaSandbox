extends RefCounted
## Godot scoring reconstruction driven ONLY by returned native Skate frames.
## ABI 1 has no retail point table, clean-landing grade, or trick-event counter.
const LINE_WINDOW:=3.0
const RESULT_TIME:=3.0
var entries:Array[Dictionary]=[]
var base_points:int=0
var total:int=0
var best:int=0
var last_result:int=0
var result_time:float=0.0
var lost:bool=false
var remaining:float=LINE_WINDOW
var repeats:Dictionary={}
var previous_label:String=""
var hold_kind:String=""
var hold_index:int=-1
var hold_fraction:float=0.0
var airborne:bool=false
var pending_landing:bool=false
var grounded_time:float=0.0
var count:int=0

func reset_session()->void:
	_clear_line();total=0;best=0;last_result=0;result_time=0.0;lost=false;previous_label=""
func _clear_line()->void:
	entries.clear();base_points=0;count=0;remaining=LINE_WINDOW;repeats.clear();hold_kind="";hold_index=-1;hold_fraction=0.0;airborne=false;pending_landing=false;grounded_time=0.0
func seed(state:String,trick:String)->void:
	previous_label=trick.strip_edges();airborne=_is_air(state.to_lower());hold_kind="";hold_index=-1;hold_fraction=0.0;grounded_time=0.0
func multiplier()->float:
	return 3.0 if count>=4 else (2.0 if count>=2 else 1.0)
func line_fraction()->float:
	return clampf(remaining/LINE_WINDOW,0.0,1.0)
func value()->int:
	return roundi(float(base_points)*multiplier())
func bank()->void:
	if base_points<=0:return
	last_result=value();total+=last_result;best=maxi(best,last_result);lost=false;result_time=RESULT_TIME;_clear_line()
func fail()->void:
	if base_points>0:
		last_result=value();lost=true;result_time=RESULT_TIME
	_clear_line()
func age_result(dt:float)->void:
	result_time=maxf(0.0,result_time-dt)
func _is_air(s:String)->bool:
	return ("air" in s or "jump" in s or "takeoff" in s) and not ("ground" in s or "landing" in s or "landed" in s or "prepare" in s)
func _hold(s:String)->String:
	if "manual" in s and not ("antic" in s or "exit" in s or "out" in s):return "Manual"
	if "grind" in s and not ("antic" in s or "exit" in s or "out" in s or "landing" in s):return "Grind"
	return ""
func _points(label:String)->int:
	var s:String=label.to_lower()
	# Named trick families only: never give points for state/placeholder strings.
	if "360" in s or "laser" in s or "hardflip" in s or "impossible" in s or "inward" in s:return 200
	if "double" in s or "treflip" in s or "tre flip" in s or "varial" in s or "underflip" in s:return 150
	if "flip" in s or "shove" in s or "shuv" in s or "shov" in s:return 100
	if "grab" in s or "method" in s or "indy" in s or "melon" in s or "stalefish" in s or "japan" in s or "airwalk" in s or "cannonball" in s or "christ air" in s:return 100
	if "ollie" in s or "nollie" in s or "hippy" in s:return 50
	if "revert" in s or "powerslide" in s:return 40
	if "handplant" in s or "footplant" in s:return 120
	return 0
func _add(label:String,points:int)->int:
	var key:String=label.to_lower()
	var times:int=int(repeats.get(key,0));repeats[key]=times+1
	var credited:int=maxi(1,roundi(float(points)*maxf(0.25,pow(0.65,float(times)))))
	entries.append({"name":label,"points":credited});base_points+=credited;count+=1;remaining=LINE_WINDOW
	if entries.size()>24:
		entries.pop_front()
		if hold_index>=0:hold_index-=1
	return entries.size()-1
func sample(state:String,trick:String,offboard:bool,wipeout:bool,dt:float,planar_speed:float)->void:
	var elapsed:float=clampf(dt,0.0,0.15);age_result(elapsed)
	var s:String=state.to_lower();var label:String=trick.strip_edges()
	var fresh:bool=not label.is_empty() and label!=previous_label
	previous_label=label
	if wipeout:
		fail();return
	if offboard:
		if pending_landing or airborne:fail()
		else:bank()
		return
	var in_air:bool=_is_air(s)
	var new_hold:String=_hold(s) if not in_air else ""
	if in_air:
		pending_landing=pending_landing or base_points>0;grounded_time=0.0
	elif not new_hold.is_empty():
		# A successful transition into a grind/manual counts as a link.
		if new_hold!=hold_kind or (hold_index<0 and planar_speed>0.25):
			var display:String=label if fresh and ("manual" in label.to_lower() or "grind" in label.to_lower() or "slide" in label.to_lower()) else new_hold
			if planar_speed>0.25:
				hold_index=_add(display,40 if new_hold=="Manual" else 80)
			else:hold_index=-1
			hold_fraction=0.0
		if hold_index>=0 and planar_speed>0.25:
			hold_fraction+=elapsed*(45.0 if new_hold=="Manual" else 80.0)
			var extra:int=floori(hold_fraction);hold_fraction-=float(extra)
			base_points+=extra;entries[hold_index]["points"]=int(entries[hold_index]["points"])+extra;remaining=LINE_WINDOW
		pending_landing=false;grounded_time=0.0
	else:
		hold_index=-1;hold_fraction=0.0;grounded_time+=elapsed
		if grounded_time>=0.12:pending_landing=false
	# Name edges only; a persistent last-trick label must not score each frame.
	if fresh:
		var points:int=_points(label)
		if points>0 and (in_air or airborne or grounded_time<0.20 or "revert" in label.to_lower() or "slide" in label.to_lower()):
			_add(label,points);pending_landing=pending_landing or in_air
	if base_points>0 and not in_air and new_hold.is_empty() and not pending_landing:
		remaining=maxf(0.0,remaining-elapsed)
		if remaining<=0.0:bank()
	hold_kind=new_hold;airborne=in_air
