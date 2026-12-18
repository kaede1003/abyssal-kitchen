extends RefCounted
## One inventory per chassis. Chamber, reserve and recovery stay together
## across swaps, saves and flights. No elapsed time passes while paused.
const ORDERS := ["scatter", "lance"]
const FEEDS := {
	"scatter":{"name":"霰弹", "size":6, "delay":1.32, "limit":48, "crate":12, "price":18},
	"lance":{"name":"穿甲钉", "size":3, "delay":1.88, "limit":24, "crate":6, "price":21},
	"arc":{"name":"电容", "size":4, "delay":1.60, "limit":0}
}

static func fresh() -> Dictionary:
	var result:={}
	for id in FEEDS:
		var spec:Dictionary=FEEDS[id]
		result[id]={"loaded":spec.size, "reserve":spec.get("crate",0), "wait":0}
	return result


static func valid(data:Variant)->bool:
	if not data is Dictionary or data.size()!=FEEDS.size():return false
	for id in FEEDS:
		var slot:Variant=data.get(id)
		if not slot is Dictionary:return false
		var spec:Dictionary=FEEDS[id]
		if not slot.get("loaded") is int or slot.loaded<0 or slot.loaded>spec.size:return false
		if not slot.get("reserve") is int or slot.reserve<0 or slot.reserve>spec.limit:return false
		if not (slot.get("wait") is int or slot.get("wait") is float):return false
		if not is_finite(slot.wait) or slot.wait<0 or slot.wait>spec.delay:return false
		if slot.wait>0 and (slot.loaded==spec.size or (id in ORDERS and slot.reserve==0)):return false
	return true


static func quote(state:Dictionary,id:String)->Dictionary:
	if not id in ORDERS:return {}
	var spec:Dictionary=FEEDS[id]
	var space:int=spec.limit-state.magazines[id].reserve
	var qty:=mini(spec.crate,space)
	if qty<=0:return {}
	return {"qty":qty,"price":ceili(float(qty)*spec.price/spec.crate)}


static func reload_gun(state:Dictionary,id:String)->bool:
	if not FEEDS.has(id):return false
	var spec:Dictionary=FEEDS[id]
	var slot:Dictionary=state.magazines[id]
	if slot.wait>0 or slot.loaded>=spec.size:return false
	if id in ORDERS and slot.reserve==0:return false
	slot.wait=spec.delay
	return true


static func grant(state:Dictionary,id:String,qty:int)->int:
	if not id in ORDERS or qty<=0:return 0
	var slot:Dictionary=state.magazines[id]
	var taken:=mini(qty,FEEDS[id].limit-slot.reserve)
	slot.reserve+=taken
	if slot.loaded==0:reload_gun(state,id)
	return taken


static func discharge(state:Dictionary,id:String)->bool:
	if not FEEDS.has(id):return true
	var slot:Dictionary=state.magazines[id]
	if slot.wait>0:return false
	if slot.loaded<=0:
		reload_gun(state,id)
		return false
	slot.loaded-=1
	if slot.loaded==0:reload_gun(state,id)
	return true


static func tick(state:Dictionary,dt:float)->bool:
	var ready:=false
	for id in FEEDS:
		var slot:Dictionary=state.magazines[id]
		if slot.wait<=0:continue
		slot.wait-=dt
		if slot.wait>.00001:continue
		slot.wait=0
		var qty:int=FEEDS[id].size-slot.loaded
		if id in ORDERS:
			qty=mini(slot.reserve,qty)
			slot.reserve-=qty
		slot.loaded+=qty
		ready=ready or id==state.weapon
	return ready


## Reward ordering never consumes the RNG used by map generation or combat.
## Prefer what the pilot has brought. No ammunition replaces a normal drop.
static func salvage(state:Dictionary,source:String)->Dictionary:
	var count:int=state.stats.get("kills",0)
	if source=="kill" and count%3!=0:return {}
	var award:={}
	var order:=[state.weapon,state.sidearm]
	if count%2:order.append_array(["lance","scatter"])
	else:order.append_array(ORDERS)
	for id in order:
		if id not in ORDERS or award.has(id):continue
		var qty:int=FEEDS[id].size
		if source=="kill":qty=ceili(qty*.5)
		var n:=grant(state,id,qty)
		if n<=0:continue
		award[id]=n
		if source=="kill":break
	return award


static func counter(state:Dictionary,id:String)->String:
	if not FEEDS.has(id):return ""
	var slot:Dictionary=state.magazines[id]
	if slot.wait>0:
		return ("回充 " if id=="arc" else "装填 ")+"%.1f s"%maxf(.1,slot.wait)
	if id=="arc":return "电容 %d / 4"%slot.loaded
	if not slot.loaded and not slot.reserve:return "无弹药"
	return "%d  /  %d"%[slot.loaded,slot.reserve]


static func tip(state:Dictionary,id:String)->String:
	if id=="pulse":return "无限供能"
	if not FEEDS.has(id):return ""
	var spec:Dictionary=FEEDS[id]
	if id=="arc":return "放电 %d 次后自动回充 %.2f 秒   ·   T 提前回充"%[spec.size,spec.delay]
	var slot:Dictionary=state.magazines[id]
	return "%s   %d / %d    备弹 %d\nT 装填 %.2f 秒   ·   补给站、宝箱与狩猎"%[spec.name,slot.loaded,spec.size,slot.reserve,spec.delay]
