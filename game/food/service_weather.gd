extends RefCounted
## The hangar is a preview, never a source of authority. Freeze the actual
## local forecast in each dinner ledger, including any first-order effects.
enum { CLEAR, SAND, RAIN, ICE, TIDE, THUNDER, FOG, HEAT }
const EMERGENCY_GUESTS:=3
const LIMITED := [
	"", "炉灶用时 +20%", "每 3 秒入座 1 位",
	"外接舱结冰停运", "仅开 2 席", "首单预热 +2 秒",
	"仅开 1 席", "耐心 −2 秒"
]

static func restricted(state: Dictionary) -> int:
	if state.get("protected_sky",true):return CLEAR
	return int(state.get("climate",CLEAR))

static func caption(climate: int, protected: bool, continental:=true) -> String:
	if not continental and (climate==CLEAR or (protected and climate==ICE)):return "正常营业"
	if climate==CLEAR:return "招牌主菜小费 +2"
	if not protected:
		return "%s（限 %d 名本地客）"%[LIMITED[climate],EMERGENCY_GUESTS]
	if climate==ICE:return "灯菇汤小费 +3"
	return ["","滤砂正常","排水正常","","全席开放",
		"供电正常","全席开放","控温正常"][climate]

static func prepare(state: Dictionary, d: Dictionary, locals:Array) -> void:
	if d.has("weather"):return
	var storm:=restricted(state)
	d.weather=storm
	if d.get("report",{}).get("served",0)>0:
		d.warmed=true
		d.weather_tip=true
	# An old save may be in the middle of an active dinner. Preserve paid
	# meals, reservations and passengers already aboard. Only future arrivals
	# change. A pending passenger must not keep the shuttle waiting forever.
	if storm==CLEAR or d.stage=="report":return
	var waiting:=0
	var travellers: Array=preload("res://game/food/shuttle.gd").TRAVELLERS
	for i in range(d.index,d.queue.size()):
		if d.queue[i].kind in travellers:
			d.queue[i].kind=locals[i%locals.size()]
			waiting+=1
	if d.stage=="prep":
		d.queue.resize(mini(EMERGENCY_GUESTS,d.queue.size()))
		d.report.total=d.queue.size()
		d.erase("shuttle")
	elif waiting and d.has("shuttle"):
		var dock:Dictionary=d.shuttle
		dock.total=maxi(dock.aboard,dock.total-waiting)
		if dock.total==dock.aboard and dock.phase=="docked":
			dock.phase="away"

static func open_places(d:Dictionary)->int:
	match d.weather:
		TIDE:return mini(2,d.slots.size())
		FOG:return 1
	return d.slots.size()

static func cook_time(d:Dictionary,seconds:float)->float:
	if d.weather==SAND:return seconds*1.20
	if d.weather==THUNDER and not d.get("warmed",false):
		d.warmed=true
		return seconds+2.0
	return seconds

static func tip(state:Dictionary, d:Dictionary, dish:String)->int:
	if not state.world.has("continent") or d.weather!=CLEAR or d.get("weather_tip",false):return 0
	var climate:=int(state.get("climate",0))
	var extra:=0
	if climate==CLEAR and dish==d.special and dish!="bread":extra=2
	if climate==ICE and dish=="soup":extra=3
	if extra>0:d.weather_tip=true
	return extra
