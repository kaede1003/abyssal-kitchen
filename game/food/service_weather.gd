extends RefCounted
## The hangar is a preview, never a source of authority. Freeze the actual
## local forecast in each dinner ledger, including any first-order effects.
enum { CLEAR, SAND, RAIN, ICE, TIDE, THUNDER, FOG, HEAT }
const EMERGENCY_GUESTS:=3
const LIMITED := [
	"", "积砂 · 炉灶用时增加 20%", "收梯避雨 · 每 3 秒进一位",
	"外接舱结冰 · 禁止对接", "巨潮 · 只开两席", "停电 · 首单预热 2 秒",
	"气闸轮换 · 只开一席", "高温 · 等餐耐心减少 2 秒"
]

static func restricted(state: Dictionary) -> int:
	if state.get("protected_sky",true):return CLEAR
	return int(state.get("climate",CLEAR))

static func caption(climate: int, protected: bool, continental:=true) -> String:
	if not continental and (climate==CLEAR or (protected and climate==ICE)):return "舷梯畅通 · 正常营业"
	if climate==CLEAR:return "首份招牌主菜 · 小费 +2"
	if not protected:
		return "限 %d 名本地客  ·  "%EMERGENCY_GUESTS+LIMITED[climate]
	if climate==ICE:return "机库解冻 · 首份灯菇汤小费 +3"
	return ["","滤砂通风 · 炉灶恢复","温室排水 · 舷梯恢复","","浮台升起 · 全席开放",
		"导雷接地 · 免额外预热","空气净化 · 全席开放","隔热降温 · 耐心恢复"][climate]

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
