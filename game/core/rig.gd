extends RefCounted
## Permanent expedition gear and a single, explicitly purchased,
## one-dive charge. The three passive upgrades never spend inventory.
const NAMES:=["侧切钻冠","复绕绞盘","均压气阀"]
const ICONS:=["drill","rope","oxygen"]
const LIMIT:=[100,140]
const BILLS:=[
	[{"chip":4,"relic":2,"credits":310},{"chip":7,"relic":3,"credits":670}],
	[{"chip":3,"relic":2,"credits":280},{"chip":6,"relic":3,"credits":610}],
	[{"chip":4,"relic":2,"credits":300},{"chip":6,"relic":3,"credits":650}]]
const BOOST:={"chip":2,"relic":1,"crystal":3}
const KEY:="deep_rig"
const CUT:=[0,27,50,85]
const LENGTH:=[0,12,24,42]
const SAVING:=[0,15,27,42]
const Assay=preload("res://game/world/assay.gd")
const CORE_DEPTH:=40
const FLANK:=6
# Percentages in slot order. The tool and its fitting add together.
# An overcharge replaces only the fitting share for the next dive.
const TOOL_BONUS:=[[0,8,14,20],[0,5,9,12],[0,4,8,12]]
const FIT_BONUS:=[[0,12,20,32],[0,6,10,15],[0,8,12,20]]


static func enabled(s:Dictionary)->bool:
	return s.get("world",{}).get("atlas",{}).get("crosscut",false)


static func gulf(s:Dictionary)->bool:
	return enabled(s) and s.world.atlas.get("gulf",false)


static func rank(s:Dictionary,i:int)->int:
	if i<0 or i>=NAMES.size() or not enabled(s):return 0
	return int(s.get(KEY,{}).get(str(i),0))


static func power(s:Dictionary)->int:
	if not enabled(s):return -1
	return int(s.get(KEY,{}).get("charge",-1))


static func ready(s:Dictionary,i:int)->bool:
	if not enabled(s) or i<0 or i>=NAMES.size():return false
	var lv:=rank(s,i)
	if lv>=LIMIT.size():return false
	if s.get("stats",{}).get("deepest",0)>=LIMIT[lv]:return true
	# A core is proof of a successful side trip, never an extra payment.
	# Pending samples and samples from another planet do not qualify.
	return lv==0 and gulf(s) and s.world.atlas.get("cores",{}).values().any(func(y):return y>=CORE_DEPTH)


static func cost(s:Dictionary,i:int)->Dictionary:
	if not enabled(s) or i<0 or i>=NAMES.size():return {}
	var lv:=rank(s,i)
	return BILLS[i][lv].duplicate() if lv<LIMIT.size() else {}


static func build(game,i:int)->bool:
	var s:Dictionary=game.s
	if s.phase!="base" or not ready(s,i) or not game.pay(cost(s,i)):return false
	var level:=rank(s,i)+1
	s.get_or_add(KEY,{})[str(i)]=level
	game.inc("upgrades")
	return game._done(NAMES[i]+"  "+("Ⅱ" if level==2 else "Ⅰ"),"upgrade")


static func boost(game,i:int)->bool:
	var s:Dictionary=game.s
	if s.phase!="base" or rank(s,i)<=0 or power(s)!=-1 or not game.pay(BOOST):return false
	s[KEY].charge=i
	return game._done(NAMES[i]+"  ·  已过载","servo")


static func depart(s:Dictionary)->void:
	if power(s)>=0:s[KEY].active=true


static func land(s:Dictionary)->void:
	if not s.get(KEY,{}).get("active",false):return
	s[KEY].erase("active")
	s[KEY].erase("charge")


static func effective(s:Dictionary,i:int)->int:
	var lv:=rank(s,i)
	if lv>0 and power(s)==i:return 3
	return lv


const LATERAL_DRILL := [0, 20, 38, 55, 70]
const FLANK_DRILL := [0, 10, 18, 28, 38]
const OXYGEN_RELIEF := [0, 18, 34, 50, 62]
const WIND_GLIDE := [0, 10, 18, 27, 36]
const WIND_AIR_SAVE := [0, 10, 20, 30, 38]


static func extra_rope(_s:Dictionary)->int:
	return 0


static func cutter(s:Dictionary,aim:Vector2)->float:
	if absf(aim.x)<=absf(aim.y):return 1.
	var lv := clampi(int(s.get("gear",{}).get("drill",1))-1,0,4)
	return 1.+.01*float(LATERAL_DRILL[lv])


static func regulator(_s:Dictionary,_depth:int)->float:
	return 1.


static func route_bonus(s:Dictionary,i:int,preview:=-1)->int:
	if not gulf(s):return 0
	var gear:=clampi(int(s.gear.get(ICONS[i],1)),1,4)
	var part:=effective(s,i) if preview<0 else preview
	return TOOL_BONUS[i][gear-1]+FIT_BONUS[i][part]


static func flank_cutter(s:Dictionary,aim:Vector2,kind:String,offset:int)->float:
	if not gulf(s) or absi(offset)<FLANK or absf(aim.x)<=absf(aim.y) or kind not in Assay.ROCK:return 1.
	var lv := clampi(int(s.get("gear",{}).get("drill",1))-1,0,4)
	return 1.+.01*float(FLANK_DRILL[lv])


static func wind_speed(s:Dictionary)->float:
	if not gulf(s):return 1.
	var lv := clampi(int(s.get("gear",{}).get("rope",1))-1,0,4)
	return 1.+.01*float(WIND_GLIDE[lv])


static func wind_air(s:Dictionary)->float:
	if not gulf(s):return 1.
	var lv := clampi(int(s.get("gear",{}).get("oxygen",1))-1,0,4)
	return 1.-.01*float(WIND_AIR_SAVE[lv])


static func valid(s:Dictionary)->bool:
	var atlas:Variant=s.get("world",{}).get("atlas",{})
	if not atlas is Dictionary or not atlas.get("crosscut",false) is bool:return false
	if not s.has(KEY):return true
	var rig:Variant=s[KEY]
	if not rig is Dictionary:return false
	for key in rig:
		if key in ["0","1","2"]:
			if not rig[key] is int or rig[key] not in [1,2]:return false
		elif key=="charge":
			if not rig[key] is int or rig[key] not in range(3) or not rig.has(str(rig[key])):return false
		elif key=="active":
			if not rig[key] is bool or not rig[key] or s.get("phase")!="dive" or not rig.has("charge"):return false
		else:return false
	return s.get("phase")!="dive" or not rig.has("charge") or rig.has("active")
