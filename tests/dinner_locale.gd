extends Node
## Exercise assembled recipe cards, order tickets and receipt amounts.
## The test changes only the runtime language, never saved preferences.
const Dinner=preload("res://game/food/dinner.gd")
var errors:=0
var checks:=0

func check(ok:bool,tag:String)->void:
	checks+=1
	if not ok:
		errors+=1
		if errors<20:push_error(tag)

func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var old:=L10n.current
	Game.new_scenario("story",43)
	Game.s.phase="dinner"
	Game.s.dinner={}
	Game.s.stock={"meat":6,"cap":8,"spice":7,"eel":5,"pearls":2,"cinder":1}
	Game.s.shop.stove=2
	var d:=Dinner.new()
	add_child(d)
	d.set_process(false)
	d.set_physics_process(false)
	var samples:=["今晚入账","开张","只卖烤饼","满堂彩","特制 3 份","第 6 夜","月白蚌釜饭",
		"菜金 672    小费 81","餐厅口碑","流失 2 位","已结账","起飞","收摊",
		"03 桌   矿工阿砾\n点击接单   ·   3","第 7 客","焰心果盛宴","初露羹","接单","深井私房菜",
		"银鳗、灯菇、月白蚌各一份，一级炉灶。","常客簿","换招牌再加 16。","下次营业可留席"]
	samples.append_array(["选好招牌，敲铃开张","等客人入座，再接单","点餐单，或优先接急单","空格","送客",
		"客人离席后自动结账","收摊，迎接新的一天","接单后自动烹饪、上菜、收款。","接驳艇离港后自动结账。"])
	for i in Dinner.Shift.DISHES.size():
		samples.append(d._description(Dinner.Shift.DISHES[i],i))
	samples.append(d._brew_note())
	var han:=RegEx.create_from_string("[一-龥]")
	var money:=RegEx.create_from_string("[0-9]+")
	var save:=Game.s.duplicate(true)
	for code in L10n.CODES:
		L10n._activate(code)
		var prior:=errors
		for text in samples:
			var result:=L10n.t(text)
			check(not result.is_empty() and not result.contains("{"),code+" template "+result)
			if code=="zh_CN":check(result==text,"Stable source")
			elif code not in ["ja","zh_TW"]:check(not han.search(result),code+" untranslated "+result)
			for n in money.search_all(text):
				check(result.contains(n.get_string()),code+" value "+result)
		check(Game.s==save,"Simulation state changed")
		print("Dinner locale ",code," mismatches ",errors-prior)
	L10n._activate(old)
	d.free()
	await Sound.shutdown()
	print("DINNER LOCALE · ",checks," checks | ",errors," errors")
	get_tree().quit(int(errors>0))
