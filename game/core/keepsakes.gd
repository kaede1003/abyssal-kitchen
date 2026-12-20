extends RefCounted
## Found once per chapter. A single socket keeps the effects mutually
## exclusive. A later planet can add the other keepsake inscription.
const NAMES:=["蜂巢挂袋","风箱喷嘴","月贝气腔","离子滤芯","铸钟弹簧","双月缓冲器","岔轨钻翼","昨日餐盒"]
const ICONS:=["pack","shuttle","pearls","mask","armor","gyro","drill","feast"]
const EFFECTS:=[
	["多带 3 格货物和 4 千克载重。","多带 5 格货物和 7 千克载重。"],
	["着地后喷气回充快 40%。","着地后喷气回充快 75%。"],
	["清水里呼吸耗氧降低 30%。","清水里呼吸耗氧降低 50%。"],
	["戴面具潜入毒液时，耗氧降低 25%。","戴面具潜入毒液时，耗氧降低 40%。"],
	["受到伤害时回充 0.35 秒喷气。","受到伤害时回充 0.6 秒喷气。"],
	["落地时消减 35% 坠落伤害。","落地时消减 60% 坠落伤害。"],
	["横向凿岩速度提高 25%。","横向凿岩速度提高 45%。"],
	["每潜首次用药或补氧时，同时修复 12 点耐久并补 20 秒氧气。","每潜首次用药或补氧时，同时修复 24 点耐久并补 40 秒氧气。"]]
const COSTS:=[
	{"credits":90,"stone":3,"ore":2},
	{"credits":175,"ore":4,"crystal":2},
	{"credits":310,"pearls":1,"chip":2},
	{"credits":425,"antitoxin":1,"ore":5},
	{"credits":595,"carapace":1,"crystal":3},
	{"credits":770,"relic":2,"chip":2},
	{"credits":890,"cinder":1,"chip":3},
	{"credits":1250,"yeast":4,"relic":3}]


static func learn(s:Dictionary,i:int,choice:int)->void:
	var record:Dictionary=s.get_or_add("souvenirs",{}).get_or_add("found",{})
	var key:=str(i)
	record[key]=int(record.get(key,0))|(1<<choice)


static func owned(s:Dictionary,i:int)->bool:
	return s.get("souvenirs",{}).get("found",{}).has(str(i))


static func tuned(s:Dictionary,i:int)->bool:
	return s.get("souvenirs",{}).get("tuned",{}).has(str(i))


static func slot(s:Dictionary)->int:
	return s.get("souvenirs",{}).get("slot",-1)


static func mount(game,i:int)->bool:
	var s:Dictionary=game.s
	if s.phase!="base" or not owned(s,i):return false
	s.souvenirs.slot=-1 if slot(s)==i else i
	return game._done(("已装配 " if slot(s)==i else "已卸下 ")+NAMES[i],"servo")


static func improve(game,i:int)->bool:
	var s:Dictionary=game.s
	if s.phase!="base" or not owned(s,i) or tuned(s,i) or not game.pay(COSTS[i]):return false
	s.souvenirs.get_or_add("tuned",{})[str(i)]=true
	game.log_line("航记改装 · "+NAMES[i])
	return game._done("改装完成 · "+NAMES[i],"upgrade")


static func value(s:Dictionary,key:String,base:float)->float:
	if slot(s)!=0:return base
	if key=="volume":return base+(5 if tuned(s,0) else 3)
	if key=="weight":return base+(7 if tuned(s,0) else 4)
	return base


static func valid(s:Dictionary)->bool:
	var book:Variant=s.get("souvenirs",{})
	if not book is Dictionary:return false
	var found:Variant=book.get("found",{})
	var mods:Variant=book.get("tuned",{})
	if not found is Dictionary or not mods is Dictionary:return false
	for key in found:
		if not key is String or key.length()!=1 or not key.is_valid_int() or int(key) not in range(8):return false
		if not found[key] is int or found[key] not in [1,2,3]:return false
	for key in mods:
		if not found.has(key) or not mods[key] is bool or not mods[key]:return false
	if not book.get("slot",-1) is int:return false
	var active:=slot(s)
	if active!=-1 and not owned(s,active):return false
	if s.dive.has("lunch_used") and (active!=7 or s.phase!="dive" or not s.dive.lunch_used is bool):return false
	return true
