extends RefCounted
## One additional preparation of an existing dish per new endless biome.
## A local sample can be used raw tonight or kept for its regular recipe.
const SPECIALS := [
	{"dish":"grill","item":"D021","name":"砂枣炙蟹","extra":25},
	{"dish":"soup","item":"D038","name":"蕨芯菌汤","extra":31},
	{"dish":"soup","item":"D079","name":"霜乳灯菇汤","extra":42}
]
const PICKER := 8
const CASE := 32

static func native(state:Dictionary)->Dictionary:
	var layout:Dictionary=state.get("world",{}).get("continent",{})
	if layout.get("routes",0)!=2 or layout.get("story",false) or state.get("mode","")!="endless":
		return {}
	var zone:=int(state.get("biome",-1))
	return SPECIALS[zone] if zone>=0 and zone<SPECIALS.size() else {}

static func choice(state:Dictionary,dish:String)->Dictionary:
	var regional:=native(state)
	return regional if regional.get("dish","")==dish else {}


static func record(state:Dictionary,landing:Dictionary,bag:Dictionary)->void:
	landing.kit=state.get("kit","standard")
	landing.treasure=bag.get("relic",0)>0 or bag.get("chip",0)>0


static func offer(landing:Dictionary)->String:
	match landing.get("kit","standard"):
		"light":return "轻装速采 · 前三单当日鲜味各加 %d 星币。"%PICKER
		"heavy":
			return "重装寻宝 · 满三位食客，展柜获赏 %d 星币。"%CASE if landing.get("treasure",false) else "重装寻宝 · 带回遗物或模组可获展柜赏金。"
	return ""


static func settle(landing:Dictionary,report:Dictionary,fresh:bool)->int:
	# Count only delivered orders. The report is the saveable source of
	# truth, so loading during service cannot award the showcase twice.
	var bonus:=0
	match landing.get("kit","standard"):
		"light":
			if fresh and report.get("local_meals",0)<3:bonus=PICKER
		"heavy":
			if landing.get("treasure",false) and report.served==2:bonus=CASE
	if bonus>0:
		report.kit_name="采鲜小费" if landing.kit=="light" else "展柜赏金"
		report.kit_bonus=int(report.get("kit_bonus",0))+bonus
	return bonus
