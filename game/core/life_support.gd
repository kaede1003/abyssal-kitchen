extends RefCounted
## Permanent blueprints and a single auxiliary socket. Unlocks come from
## different activities, never from the encounter this gear prepares for.
const NAMES:=["回热涡轮","星酵餐盒","猎潮甲"]
const ICONS:=["chip","feast","carapace"]
const PATHS:=[
	[["event/tune","event/fossil"],["event/forge","event/lens"]],
	[["dish/shell","dish/smoke"],["dish/prism","dish/ember"]],
	[["hunt/ram","elite/26"],["hunt/moth","elite/92"]]]
const LEADS:=[
	["23 米听潮古钟 或 36 米琥珀鱼龙","68 米熔心铸印 或 118 米星镜残片"],
	["送出 48 米月港釜饭 或 72 米琥珀熏串","送出 100 米折光蟹排 或 115 米火种宴"],
	["36 米裂角牦王 或 26 米镜钳岩蟹","106 米双秒蝶后 或 92 米焚脉傀儡"]]
const BILLS:=[
	[{"credits":120,"ore":3,"crystal":2},{"credits":385,"chip":2,"relic":1}],
	[{"credits":95,"yeast":1,"meat":2},{"credits":275,"yeast":2,"spice":3}],
	[{"credits":130,"stone":5,"ore":2},{"credits":360,"chip":2,"crystal":3}]]


static func rank(s:Dictionary,i:int)->int:
	return s.get("support",{}).get(str(i),0)


static func slot(s:Dictionary)->int:
	return s.get("support",{}).get("slot",-1)


static func need(s:Dictionary,i:int)->String:
	var lv:=rank(s,i)
	if lv>=2:return ""
	for id:String in PATHS[i][lv]:
		if s.get("discoveries",{}).has(id):return ""
	var scale := 5 if s.get("world",{}).has("continent") else 1
	if i == 0:
		return ("%d 米听潮古钟 或 %d 米琥珀鱼龙" % [23 * scale, 36 * scale]) if lv == 0 else ("%d 米熔心铸印 或 %d 米星镜残片" % [68 * scale, 118 * scale])
	if i == 1:
		return ("送出 %d 米月港釜饭 或 %d 米琥珀熏串" % [48 * scale, 72 * scale]) if lv == 0 else ("送出 %d 米折光蟹排 或 %d 米火种宴" % [100 * scale, 115 * scale])
	return ("%d 米裂角牦王 或 %d 米镜钳岩蟹" % [36 * scale, 26 * scale]) if lv == 0 else ("%d 米双秒蝶后 或 %d 米焚脉傀儡" % [106 * scale, 92 * scale])


static func cost(s:Dictionary,i:int)->Dictionary:
	var lv:=rank(s,i)
	return BILLS[i][lv].duplicate() if lv<2 else {}


static func describe(i:int,lv:int)->String:
	match i:
		0:return "命中蓄热，循环供氧并回收弹药。" if lv==1 else "蓄热加快，增补氧气与弹药。"
		1:return "危急时自动开餐，每潜可救急三次。" if lv==1 else "五份热餐，恢复更多耐久与氧气。"
	return "闪避蓄能，下次受击时缓冲伤害。" if lv==1 else "更快充能，吸收更多伤害并回充喷气。"


static func tip(i:int,lv:int)->String:
	return "古门守卫及负城巨螯战中生效。\n"+_effect(i,lv)


static func _effect(i:int,lv:int)->String:
	match i:
		0:return "累计命中 %.1f 秒，补氧 %d 秒，修复 %d 点。回收主副手实弹，仍需换弹。"%([3.,14,2] if lv==1 else [2.,16,4])
		1:return "耐久低于一半或氧气低于三成时，自动恢复 %d%% 耐久和 %d%% 氧气，间隔 18 秒。"%([35,40] if lv==1 else [50,60])
	return "每 %d 次有效换位抵挡一次普通受击的 %d%%，每次换位补氧 %d 秒。无法挡住地压或致命重锤。"%([4,45,7] if lv==1 else [3,65,11])


static func build(game,i:int)->bool:
	var s:Dictionary=game.s
	if s.phase!="base" or not s.world.get("journey",false) or i not in range(3):return false
	var lv:=rank(s,i)
	if lv>=2 or not need(s,i).is_empty() or not game.pay(cost(s,i)):return false
	var book:Dictionary=s.get_or_add("support",{})
	book[str(i)]=lv+1
	book.slot=i
	return game._done(NAMES[i]+("  ·  改装" if lv else "  ·  制成"),"upgrade")


static func equip(game,i:int)->bool:
	var s:Dictionary=game.s
	if s.phase!="base" or i not in [-1,0,1,2] or i==slot(s):return false
	if i!=-1 and rank(s,i)<1:return false
	s.get_or_add("support",{}).slot=i
	return game._done(NAMES[i]+"  ·  接通" if i!=-1 else "卸下战备","servo")


static func valid(s:Dictionary)->bool:
	if not s.has("support"):return not s.dive.has("support")
	var book:Variant=s.support
	if not book is Dictionary or not book.get("slot") is int or book.slot not in [-1,0,1,2]:return false
	for id in book:
		if id=="slot":continue
		if id not in ["0","1","2"] or not book[id] is int or book[id] not in [1,2]:return false
	if book.slot>=0 and not book.has(str(book.slot)):return false
	return valid_run(s)

const Feed=preload("res://game/world/magazines.gd")
const DEFAULT:={"heat":0.,"charges":0,"count":0,"shield":false,"cool":0.}
var state:Dictionary=DEFAULT.duplicate()
var kit:=-1
var level:=0
var flash:=0.
var charge_lock:=0.
var grade:=1.


func setup(s:Dictionary,saved:Dictionary)->void:
	kit=slot(s)
	level=rank(s,kit) if kit>=0 else 0
	grade=[.58,.72,.90,1.][clampi(int(s.gear.get("oxygen",1))-1,0,3)]
	state=DEFAULT.duplicate()
	if kit==1:state.charges=3 if level==1 else 5
	if not saved.is_empty():state.merge(saved,true)
	charge_lock=0.
	flash=0.


static func valid_run(s:Dictionary)->bool:
	if not s.dive.has("support"):return true
	var r:Variant=s.dive.support
	var id:=slot(s)
	if s.phase!="dive" or id<0 or not r is Dictionary or r.size()!=DEFAULT.size():return false
	if not r.get("shield") is bool or not r.get("charges") is int or not r.get("count") is int:return false
	for key in ["heat","cool"]:
		if not (r.get(key) is float or r.get(key) is int) or not is_finite(r[key]) or r[key]<0:return false
	var lv:=rank(s,id)
	if r.charges<0 or r.charges>(3 if lv==1 else 5) or r.cool>18.:return false
	if id!=1 and (r.charges or r.cool>0.):return false
	if r.heat>=(3. if lv==1 else 2.) or (id!=0 and r.heat>0.):return false
	if r.count<0 or r.count>=(4 if lv==1 else 3):return false
	if r.shield and r.count>0:return false
	return id==2 or (r.count==0 and not r.shield)


func _recover(d,air:float,repair:float)->float:
	if d.hp<=0.:return 0.
	var intake:=clampf(air,0.,maxf(0.,d.air_max-d.oxygen))
	d.oxygen+=intake
	d.hp=minf(d.hp_max,d.hp+repair)
	return intake


# The reef and the gate already have different pressure-release mechanisms.
# Only the former uses the tidal gas emitted directly by a wounded socket.
func hit(d,interval:float,tidal:=true)->float:
	if d.hp<=0 or interval<=0.:return 0.
	var amount:=_recover(d,interval*4.*grade,0.) if tidal else 0.
	if kit!=0 or charge_lock>0.:return amount
	# A spread or chain is still one shot. Count its nominal cycle once.
	charge_lock=minf(.08,interval*.5)
	state.heat+=minf(interval,1.)
	var threshold:=3. if level==1 else 2.
	if state.heat+.000001<threshold:return amount
	state.heat=maxf(0.,state.heat-threshold)
	amount+=_recover(d,14. if level==1 else 16.,2. if level==1 else 4.)
	var hands:=[Game.s.weapon,Game.s.get("sidearm","")]
	for id in Feed.ORDERS:
		if id in hands and Game.s.get("magazines",{}).has(id):
			Feed.grant(Game.s,id,(3 if id=="scatter" else 2)*level)
	flash=.35
	return amount


func dodge(d,tidal:=true,repair:=3.)->float:
	if d.hp<=0:return 0.
	var amount:=_recover(d,10.*grade,repair) if tidal else 0.
	if kit!=2:return amount
	amount+=_recover(d,7. if level==1 else 11.,0.)
	if level==2 and "jet_fuel" in d:d.jet_fuel=minf(d.JET_CAPACITY,d.jet_fuel+.18)
	if state.shield:return amount
	state.count+=1
	if state.count>=(4 if level==1 else 3):
		state.count=0
		state.shield=true
		flash=.4
	return amount


func reduce(amount:float)->float:
	if kit!=2 or not state.shield or amount>=300. or amount<=0.:return amount
	state.shield=false
	flash=.46
	return amount*(.55 if level==1 else .35)


func tick(d,dt:float,engaged:bool)->void:
	charge_lock=maxf(0.,charge_lock-dt)
	flash=maxf(0.,flash-dt)
	if kit!=1:return
	state.cool=maxf(0.,state.cool-dt)
	if not engaged or d.hp<=0. or state.charges<=0 or state.cool>0.:return
	if d.hp>=d.hp_max*.50 and d.oxygen>=d.air_max*.30:return
	state.cool=18.
	state.charges-=1
	_recover(d,d.air_max*(.40 if level==1 else .60),d.hp_max*(.35 if level==1 else .5))
	flash=.75


func summary()->String:
	if kit==0:return "蓄热 %.1f 秒"%state.heat
	if kit==1:return "热餐 %d 份"%state.charges
	if kit==2:return "缓冲就绪" if state.shield else "潮印 %d"%state.count
	return ""
