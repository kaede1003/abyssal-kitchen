extends Control
## All workbench actions are committed to Game before the view is rebuilt.
signal closed
const Instruments=preload("res://game/ui/instruments.gd")
const UI = preload("res://game/ui/ui.gd")
const C = preload("res://game/core/catalog.gd")
const Cast = preload("res://game/art/cast.gd")
const Vista = preload("res://game/art/vista.gd")
const Cave = preload("res://game/world/caverns.gd")
const NAV := ["人物装备","餐厅设施","仓库补给","维修船坞","航行日志"]

var frame: Panel
var page := 0
var pick := ["rope","hangar","cap","","quest"]
var confirm: Control
var log_page := 0
var achievements_page := 0

class Model extends Control:
	var model: String
	var clock := 0.0
	func _process(dt: float) -> void:
		if Game.settings.motion:
			clock += dt
			queue_redraw()
	func _draw() -> void:
		if model=="gear":
			var hand: String = Game.s.weapon
			Cast.chef(self,Vector2(88,137),clock,1,"idle",hand,5)
		elif model=="lander":
			draw_set_transform(Vector2(208,174),0,Vector2(1.29,1.29))
			Vista.lander(self,Vector2(0,0),clock,1,Game.s.shop.hangar,Game.s.shop.stove,1.0,0.0,false,Game.s.biome,3+Game.s.shop.seats)
			draw_set_transform(Vector2.ZERO)

func _ready() -> void:
	UI.swatch(self,UI.RECT,Color("050d1eb8"))

func handle_back() -> bool:
	if is_instance_valid(confirm):
		confirm.queue_free()
		confirm = null
		return true
	return false

func key_pressed(code: Key) -> void:
	if is_instance_valid(confirm):
		return
	if code>=KEY_1 and code<=KEY_5:
		select(code-KEY_1)
	elif code==KEY_LEFT or code==KEY_RIGHT:
		select(posmod(page+(1 if code==KEY_RIGHT else -1),5))
	elif code==KEY_TAB:
		closed.emit()
	elif code==KEY_Q and page==0:
		_swap()
	elif code==KEY_UP or code==KEY_DOWN:
		var group: Dictionary = [C.GEAR,C.SHOP,C.ITEMS,{},{}][page]
		if not group.is_empty():
			var index := group.keys().find(pick[page])
			_pick(group.keys()[posmod(index+(1 if code==KEY_DOWN else -1), group.size())])

func select(index: int, section: String="") -> void:
	page = index
	if not section.is_empty() and section!="market":
		pick[page] = section
	if page==4:
		Game.s.new_quest = false
	_refresh()
	if section=="market":
		_supplies()

func _close() -> void:
	closed.emit()

func _refresh() -> void:
	if is_instance_valid(frame):
		remove_child(frame)
		frame.queue_free()
	frame=UI.panel(self,Rect2(100,50,1240,710),Color("171d2bff"),Color.TRANSPARENT,0)
	frame.draw.connect(_frame_art.bind(frame))
	for i in NAV.size():
		var b:=UI.button(frame,NAV[i],Rect2(30+165*i,27,157,55),select.bind(i),"bare",24)
		b.add_theme_font_override("font",Instruments.TYPE)
		b.add_theme_color_override("font_color",UI.GOLD if i==page else UI.DIM)
		UI.tip(b,"%s    %d" % [NAV[i],i+1])
		if page==i:
			UI.swatch(b,Rect2(31,51,95,4),UI.AMBER)
			UI.swatch(b,Rect2(67,55,24,4),Color("c97142"))
	UI.icon(frame,"coin",Vector2(940,53),3)
	Instruments.label(frame,str(Game.s.credits),Rect2(975,20,146,63),24,UI.AMBER)
	Instruments.key(frame,"close",Rect2(1145,20,62,63),_close,"返回    Esc")
	match page:
		0,1: _upgrades()
		2: _warehouse()
		3: _dock()
		4: _journal()

func _frame_art(canvas:Panel) -> void:
	var rect:=Rect2(Vector2.ZERO,canvas.size)
	Instruments.badge(canvas,rect.grow(11),Color("090f20"),15)
	Instruments.badge(canvas,rect.grow(7),Color("5b5e60"),12)
	Instruments.badge(canvas,rect.grow(4),Color("34384a"),12)
	Instruments.badge(canvas,rect,Color("181e2b"),11)
	canvas.draw_rect(Rect2(18,96,1204,3),Color("424557"))
	canvas.draw_rect(Rect2(18,99,1204,3),Color("0e1421"))
	if page in [0,1]:
		canvas.draw_rect(Rect2(448,124,2,541),Color("485368"))
	for x in [14,1218]:
		for y in [12,689]:
			canvas.draw_rect(Rect2(x-2,y-2,12,12),Color("0a1120"))
			canvas.draw_rect(Rect2(x,y,8,8),Color("7d7e87"))
			canvas.draw_rect(Rect2(x,y+3,8,2),Color("1e2330"))
	for i in [0,1]:
		var x:=155 if i==0 else 949
		for k in range(8):
			canvas.draw_rect(Rect2(x+k*17,690,11,4),Color("39394a"))

func _pick(id: String) -> void:
	pick[page]=id
	_refresh()

func _submit(ok: bool) -> void:
	if not ok:
		Game.notice("材料不足或已达上限")
		Sound.fx("deny")
	_refresh()

func _item_button(parent: Control, id: String, rect: Rect2) -> Button:
	var active: bool = pick[page]==id
	var b := UI.button(parent,"",rect,_pick.bind(id),"selected" if active else "quiet")
	if page!=2:
		b.add_theme_stylebox_override("normal",UI.box(Color("493731") if active else Color.TRANSPARENT,Color.TRANSPARENT,6,0))
		b.add_theme_stylebox_override("hover",UI.box(Color("37445a"),Color.TRANSPARENT,6,0))
		UI.swatch(b,Rect2(14,rect.size.y+3,375,1),Color("384055"))
		if active:
			UI.icon(b,"arrow",Vector2(10,rect.size.y*.5),1.65)
	b.name="Entry_"+id
	return b

func _upgrades() -> void:
	var equipment := page==0
	var group: Dictionary = C.GEAR if equipment else C.SHOP
	var lv: Dictionary = Game.s.gear if equipment else Game.s.shop
	var sy := 76 if equipment else 105
	var row_h := sy-8
	var i := 0
	for id in group:
		var b := _item_button(frame,id,Rect2(31,135+i*sy,404,row_h))
		UI.icon(b,id,Vector2(40,row_h*0.5),3)
		UI.label(b,Game.item_name(id),Rect2(78,0,188,row_h),22)
		var active: bool = id in ["blade","pulse"] and Game.s.weapon==id
		if active:
			UI.chip(b,Rect2(183,(row_h-30)/2,64,30),"主武",UI.MINT,16)
		var badge := "Lv. %d" % lv[id] if lv[id] else ("未雇佣" if id in ["cook","guard"] else "未安装")
		if id=="seats":
			badge="%d 席" % (3+lv.seats)
		elif id=="stove" and lv.stove==0:
			badge="基础"
		UI.label(b,badge,Rect2(260,0,116,row_h),19,UI.BLUE if lv[id] else UI.DIM,UI.RIGHT)
		if Game.has(Game.upgrade_cost(id)) and not Game.upgrade_cost(id).is_empty():
			UI.panel(b,Rect2(383,row_h/2-4,8,8),UI.MINT,UI.MINT,4)
		i+=1
	var info := UI.panel(frame,Rect2(459,152,748,509),Color.TRANSPARENT,Color.TRANSPARENT)
	var chosen: String=pick[page]
	var level: int=lv[chosen]
	var cost:=Game.upgrade_cost(chosen)
	var model := Model.new()
	if equipment:
		UI.panel(info,Rect2(30,27,191,164),Color("0e192c"),Color("344e6d"))
		model.model="gear"
		UI.place(info,model,Rect2(33,32,185,155))
		var spec := [["生命","hp",""],["氧气","oxygen"," 秒"],["绳长","rope"," 米"],["载重","weight"," kg"],["容积","volume"," 格"],["攻击",Game.s.weapon,""]]
		for j in 6:
			var x := 250+(j%3)*153
			var y := 20+(j/3)*84
			UI.label(info,spec[j][0],Rect2(x,y,154,40),17,UI.DIM)
			UI.label(info,str(int(Game.attr(spec[j][1])))+spec[j][2],Rect2(x,y+34,154,43),24,UI.SKY)
	else:
		model.model="lander"
		UI.place(info,model,Rect2(3,4,352,189))
		UI.label(info,"胡椒号  ·  第 %d 站" % Game.s.visited,Rect2(366,25,357,54),25)
		UI.label(info,"餐位  %d     机库  %d 级" % [3+lv.seats,lv.hangar],Rect2(367,85,345,35),19,UI.BLUE)
		UI.label(info,"厨师  %d 级     保安  %d 级" % [lv.cook,lv.guard],Rect2(367,126,348,35),19,UI.DIM)
	UI.swatch(info,Rect2(28,209,692,2),UI.BORDER)
	UI.icon(info,chosen,Vector2(54,252),3)
	Instruments.label(info,Game.item_name(chosen),Rect2(91,225,207,52),24)
	var now := _attribute_text(chosen,level)
	var after := _attribute_text(chosen,level+1) if not cost.is_empty() else ""
	UI.label(info,now+("   →   "+after if after else "   ·   满级"),Rect2(271,224,446,54),21,UI.MINT,UI.RIGHT)
	var desc: String = group[chosen][1] if equipment else group[chosen][1][mini(level,1)]
	UI.tip(UI.label(info,desc,Rect2(33,287,678,40),19,UI.SKY),"升级使用仓库库存")
	_costs(info,cost,352)
	var verb: String = "强化" if equipment else ("升级" if level>0 else ("雇佣" if chosen in ["guard","cook"] else "安装"))
	var can := Game.has(cost) and not cost.is_empty()
	if chosen=="stove": verb="升级"
	if chosen=="seats": verb="增设"
	var b := UI.button(info,verb if not cost.is_empty() else "已达满级",Rect2(408,417,307,61),_upgrade.bind(chosen),"primary",22)
	b.disabled=not can
	if equipment:
		UI.tip(UI.button(info,"切换武器",Rect2(32,417,263,61),_swap,"quiet",20),"切换主武器    Q")
	elif cost.is_empty():
		pass
	elif not can:
		UI.button(info,"去仓库",Rect2(32,417,190,61),select.bind(2),"quiet",20)

func _attribute_text(id: String, level: int) -> String:
	if id=="pack":
		return "%d kg / %d 格" % [C.ATTRS.weight[level-1],C.ATTRS.volume[level-1]]
	if id=="seats":
		return "%d 席" % (level+3)
	if id=="stove" and level==0: return "基础"
	if id in C.SHOP:
		if level==0: return "未雇佣" if id in ["guard","cook"] else "未安装"
		return "Lv. %d" % level
	var attr_id := "hp" if id=="armor" else id
	return str(C.ATTRS[attr_id][level-1])+{"rope":" 米","oxygen":" 秒","drill":" 倍","armor":" 生命","pulse":" 攻击","blade":" 攻击"}[id]

func _costs(parent: Node, cost: Dictionary, y: int) -> void:
	if cost.is_empty():
		return
	var x := 39
	for id in cost:
		var color := UI.RED if cost[id]>Game.count(id) else UI.MINT
		UI.icon(parent,id,Vector2(x+10,y+18),2.5)
		var amount := "%d / %d" % [Game.count(id),cost[id]]
		UI.label(parent,(Game.item_name(id)+"  "+amount) if id!="credits" else amount+"  星币",Rect2(x+35,y-1,194,40),18,color)
		x+=225

func _upgrade(id: String) -> void:
	_submit(Game.upgrade(id))

func _swap() -> void:
	Game.s.weapon = "blade" if Game.s.weapon=="pulse" else "pulse"
	Game.notice("已装备"+Game.item_name(Game.s.weapon))
	Game.save_game()
	_refresh()

func _warehouse() -> void:
	Instruments.label(frame,"随船仓库",Rect2(45,126,360,62),24)
	var i := 0
	for id in C.ITEMS:
		var entry := _item_button(frame,id,Rect2(35+(i%4)*167,208+135*(i/4),155,123))
		UI.icon(entry,id,Vector2(47,45),4)
		UI.label(entry,str(Game.count(id)),Rect2(74,18,65,53),25,UI.CREAM if Game.count(id)>0 else UI.DIM,UI.RIGHT)
		UI.label(entry,Game.item_name(id),Rect2(10,71,135,42),21,UI.SKY,UI.CENTER)
		i+=1
	var card := UI.panel(frame,Rect2(722,140,482,451),UI.PANEL,UI.BORDER)
	var key: String = pick[page]
	var item: Array = C.ITEMS[key]
	UI.badge(card,Vector2(70,74),key,88,5)
	UI.label(card,"%s  ×%d" % [item[0],Game.count(key)],Rect2(137,30,300,52),28,UI.GOLD)
	UI.label(card,"单件  %s kg   /   %s 格" % [item[1], item[2]],Rect2(140,82,301,38),19,UI.DIM)
	UI.paragraph(card,item[5],Rect2(32,147,408,85),21,UI.SKY)
	UI.swatch(card,Rect2(29,254,418,2),UI.BORDER)
	if item[3]>0:
		var buy := UI.button(card,"买入 1 份     − %d 星币" % item[4],Rect2(32,282,417,60),_trade.bind(key,true),"primary")
		buy.disabled = Game.s.credits < item[4]
		var sell := UI.button(card,"卖出 1 份     + %d 星币" % item[3],Rect2(32,354,417,60),_trade.bind(key,false))
		sell.disabled = Game.count(key)<=0
	else:
		UI.button(card,"船坞",Rect2(32,307,417,61),select.bind(3),"mint")
	UI.label(frame,"补给   医疗包 ×%d     氧气罐 ×%d     爆破弹 ×%d" % [Game.s.consumables.med,Game.s.consumables.air,Game.s.consumables.bomb],Rect2(39,612,739,68),21,UI.SKY)
	UI.button(frame,"补给站  ·  黑市到港" if Game.s.market else "补给站",Rect2(819,612,386,64),_supplies,"mint")

func _trade(id: String, buy: bool) -> void:
	_submit(Game.trade(id,buy))

func _popup(rect: Rect2) -> Panel:
	confirm = UI.layer(self,UI.RECT,true)
	UI.swatch(confirm,UI.RECT,Color("040a17d8"))
	return UI.panel(confirm,rect,Color("121f34ff"),Color("546887"),10)

func _supplies() -> void:
	var p := _popup(Rect2(349,105,742,602))
	UI.label(p,"井下补给",Rect2(38,24,279,62),30)
	UI.icon(p,"coin",Vector2(473,54),3)
	UI.label(p,str(Game.s.credits),Rect2(502,24,109,62),22,UI.GOLD)
	UI.button(p,"返回",Rect2(602,28,106,49),handle_back,"quiet",19)
	for i in 3:
		var id: String = C.SUPPLIES.keys()[i]
		var data: Array = C.SUPPLIES[id]
		var y := 109+i*93
		UI.badge(p,Vector2(72,y+32),id,65,3)
		UI.label(p,"%s   %d / 9" % [data[0],Game.s.consumables[id]],Rect2(132,y-4,272,41),23)
		UI.tip(UI.label(p,data[2],Rect2(132,y+35,320,34),18,UI.DIM),"井下使用    %d" % (i+1))
		var b:=UI.button(p,"购买    %d 星币" % data[1],Rect2(477,y+2,225,61),_supply.bind(id),"primary")
		b.disabled=Game.s.credits<data[1] or Game.s.consumables[id]>=9
	UI.swatch(p,Rect2(38,394,665,2),UI.BORDER)
	UI.icon(p,"fuel",Vector2(68,461),4)
	UI.label(p,"黑市燃料",Rect2(131,419,290,46),23,UI.BLUE)
	UI.label(p,"还可购入 %d 格  /  油箱 %d 格" % [Game.s.market_left,Game.s.fuel] if Game.s.market else "等商人光顾后再来",Rect2(131,463,342,38),19,UI.DIM)
	var b := UI.button(p,"购入 1 格   45 星币",Rect2(477,431,225,61),_supply.bind("market"),"mint")
	b.disabled = not Game.s.market or Game.s.market_left<=0 or Game.s.fuel>=12 or Game.s.credits<45

func _supply(id: String) -> void:
	handle_back()
	_submit(Game.make_fuel("market") if id=="market" else Game.buy_supply(id))
	_supplies()

func _dock() -> void:
	var s:=Game.s
	Instruments.label(frame,"修复胡椒号" if s.mode=="story" else "胡椒号  ·  适航",Rect2(38,127,485,55),24)
	UI.label(frame,"%d / 3" % s.repaired,Rect2(488,127,150,55),27,UI.MINT,UI.RIGHT)
	for i in range(C.REPAIRS.size()):
		var job: Array = C.REPAIRS[i]
		var done: bool = i<s.repaired
		var active: bool = i==s.repaired
		var card:=UI.panel(frame,Rect2(33,200+i*129,610,119),Color("372e2c") if active else Color.TRANSPARENT,Color.TRANSPARENT)
		UI.swatch(card,Rect2(12,121,588,1),UI.BORDER)
		UI.icon(card,["armor","relic","core"][i],Vector2(48,61),4)
		UI.label(card,job[0],Rect2(90,12,316,44),23,UI.CREAM if active else UI.DIM)
		if done:
			UI.label(card,"已修复",Rect2(439,26,145,61),21,UI.MINT,UI.RIGHT)
			UI.label(card,job[1],Rect2(91,56,388,43),18,UI.DIM)
		else:
			var missing := Game.cost_text(job[2],true)
			UI.label(card,("还缺  "+missing) if active and missing else Game.cost_text(job[2]),Rect2(91,57,480,42),18,UI.RED if active and missing else UI.DIM)
			if active:
				var btn:=UI.button(card,"维修",Rect2(457,10,125,49),_fix,"primary",20)
				btn.disabled=not missing.is_empty()
			else:
				UI.label(card,"待修复",Rect2(420,7,160,49),19,UI.DIM,UI.RIGHT)
	var tank := UI.panel(frame,Rect2(668,141,538,436),Color("101623"),Color("303848"))
	UI.icon(tank,"fuel",Vector2(49,53),3.5)
	UI.label(tank,"星际燃料",Rect2(86,22,286,60),26)
	UI.label(tank,"%d / 12" % s.fuel,Rect2(322,22,181,60),25,UI.AMBER,UI.RIGHT)
	for i in range(12):
		UI.panel(tank,Rect2(35+39*i,98,33,34),UI.MINT if i<s.fuel else Color("304458"),Color.TRANSPARENT,3)
	for i in range(2):
		var y:=173+i*93
		var id: String = ["yeast","core"][i]
		UI.icon(tank,id,Vector2(52,y+26),3.5)
		UI.label(tank,"%s ×%d" % [Game.item_name(id),Game.count(id)],Rect2(90,y,199,51),22)
		var can_use: bool = id=="yeast" or s.repaired>=3
		var gain:=mini([2,6][i],12-s.fuel)
		var label := ("提炼  +%d 格" % gain if gain>0 else "油箱已满") if can_use else "留作维修"
		var btn:=UI.button(tank,label,Rect2(293,y-4,210,59),_refine.bind(id),"mint",20)
		btn.disabled = not can_use or Game.count(id)<1 or s.fuel>=12
	UI.label(tank,"最低航耗   3 格",Rect2(34,356,475,52),18,UI.DIM)
	var tip := "修好全部系统，获得至少 3 格燃料就能离港。"
	if Game.can_leave():
		tip="飞船准备就绪。可在启航前查看转让与航行费用。"
	elif s.repaired==3:
		tip="每 3 位满意食客可产出 1 份星酵。也能在黑市买到少量燃料。"

	var leave := UI.button(frame,"收舱启航" if s.mode=="story" else "打开星图",Rect2(873,601,331,68),_leave,"primary",23)
	leave.disabled = not Game.can_leave()
	UI.tip(leave,tip)

func _refine(id: String) -> void:
	_submit(Game.make_fuel(id))

func _fix() -> void:
	_submit(Game.repair())

func _leave() -> void:
	var p := _popup(Rect2(345,175,750,455))
	UI.label(p,"准备好离开%s了吗？"%Game.s.planet,Rect2(40,31,673,53),28)
	UI.paragraph(p,"预付 3 格燃料。故事结束，进入无尽航行。" if Game.s.mode=="story" else "升空不耗油。前往另一颗行星时结算航费。",Rect2(43,97,657,74),21,UI.SKY)
	UI.paragraph(p,"旧店转让   +%d 星币\n随船保留   装备、库存、星币" % Game.sale_value(),Rect2(43,176,657,112),21,UI.DIM)
	var lost: Array=Game.s.world.get("lost",[])
	UI.label(p,"还有 %d 个遗失包没有取回。" % lost.size() if not lost.is_empty() else "未完成的本地委托会取消。",Rect2(43,288,661,40),19,UI.RED if not lost.is_empty() else UI.AMBER)
	UI.button(p,"取消",Rect2(44,353,314,61),handle_back)
	UI.button(p,"收舱启航",Rect2(385,353,318,61),Game.launch,"primary")

func _journal() -> void:
	var active: String = pick[4]
	var keys := ["quest","log","trophies"]
	for i in 3:
		var b := UI.button(frame,["委托与情报","航行记录","成就  %d / %d" % [Game.s.achievements.size(),C.REWARDS.size()]][i],Rect2(32+i*264,128,248,51),_pick.bind(keys[i]),"selected" if keys[i]==active else "quiet",20)
		UI.icon(b,["signal","journal","achievement"][i],Vector2(29,25),2)
	UI.label(frame,"星球种子  %08d" % Game.s.seed_id,Rect2(858,123,342,59),18,UI.DIM,UI.RIGHT)
	match active:
		"quest": _quest()
		"log": _logs()
		"trophies": _trophies()

func _quest() -> void:
	var s:=Game.s
	var p:=UI.panel(frame,Rect2(33,204,691,469),Color.TRANSPARENT,Color.TRANSPARENT)
	UI.swatch(p,Rect2(697,29,2,410),UI.BORDER)
	UI.label(p,"古门情报    %d / 3" % s.clues,Rect2(34,21,473,54),26)
	var gate:=Cave.vault_column(s.seed_id)
	if s.clues>=1:
		UI.label(p,"横坐标  %+d" % gate,Rect2(444,20,213,55),20,UI.MINT,UI.RIGHT)
	for i in 3:
		var y:=98+103*i
		UI.chip(p,Rect2(34,y+16,53,45),"%02d" % (i+1),UI.AMBER if s.clues>i else UI.DIM,19)
		var hint:=Game.clue_text(i+1)
		if i>=s.clues:
			hint=["今晚服务 3 位食客。","再开一晚店，打听守卫的弱点。","安装机库后，服务至少 3 位食客，其中要有星际客人。"][i]
		UI.paragraph(p,hint,Rect2(119,y,544,83),21,UI.CREAM if i<s.clues else UI.DIM)
		if i<2:
			UI.swatch(p,Rect2(35,y+94,615,2),UI.BORDER)
	UI.label(p,"古门守卫已击败" if s.boss_dead else "古门深度    44 m" if s.clues>0 else "当地食客也许知道飞船需要什么。",Rect2(36,401,629,45),18,UI.BLUE)
	var q:=UI.panel(frame,Rect2(744,204,463,469),Color.TRANSPARENT,Color.TRANSPARENT)
	UI.label(q,"食客委托",Rect2(34,21,367,54),26)
	if s.quest.is_empty():
		UI.icon(q,"journal",Vector2(231,180),7)
		UI.paragraph(q,"暂无委托",Rect2(33,251,399,107),21,UI.DIM,UI.CENTER)
		return
	var key:String=s.quest.item
	UI.label(q,"委托人    "+s.quest.client,Rect2(35,92,399,49),21,UI.BLUE)
	UI.badge(q,Vector2(78,201),key,87,5)
	UI.label(q,"交付  %d 份%s" % [s.quest.qty,Game.item_name(key)],Rect2(140,153,301,44),23)
	UI.label(q,"已有 %d 份" % Game.count(key),Rect2(140,200,293,43),19,UI.DIM)
	UI.label(q,"赏金 %d 星币   /   口碑 +3" % s.quest.reward,Rect2(35,283,410,45),21,UI.GOLD)
	var btn:=UI.button(q,"交付物资",Rect2(35,364,394,65),_deliver,"primary",22)
	btn.disabled=Game.count(key)<s.quest.qty

func _deliver() -> void:
	_submit(Game.deliver())

func _logs() -> void:
	var entries: Array = Game.s.log
	if entries.is_empty():
		UI.icon(frame,"journal",Vector2(620,383),7)
		Instruments.label(frame,"暂无航行记录",Rect2(385,451,470,50),24,UI.DIM,UI.CENTER)
		return
	log_page = clampi(log_page,0,maxi(0,(entries.size()-1)/6))
	for i in range(6):
		var idx := 6*log_page+i
		if idx>=entries.size(): break
		var event: Dictionary = entries[idx]
		var y:=209+64*i
		UI.label(frame,event.planet+"  /  第 %d 天" % event.day,Rect2(46,y,324,49),19,UI.BLUE)
		UI.label(frame,event.text,Rect2(368,y,827,49),20,UI.CREAM)
		UI.swatch(frame,Rect2(40,y+57,1152,1),UI.BORDER)
	_pager(log_page,maxi(1,ceili(entries.size()/6.0)))
	UI.label(frame,"停靠 %d 站    ·    最深 %d 米    ·    招待 %d 位食客" % [Game.s.visited,Game.s.stats.get("deepest",0),Game.s.stats.get("served",0)],Rect2(40,606,764,63),19,UI.DIM)

func _trophies() -> void:
	var keys := C.REWARDS.keys()
	for i in 8:
		var idx := achievements_page*8+i
		if idx>=keys.size(): break
		var id: String=keys[idx]
		var item: Array=C.REWARDS[id]
		var unlocked: bool=id in Game.s.achievements
		var p:=UI.panel(frame,Rect2(34+594*(i%2),205+(i/2)*97,577,87),Color.TRANSPARENT,Color.TRANSPARENT)
		UI.swatch(p,Rect2(6,89,561,1),UI.BORDER)
		var icon := UI.icon(p,item[2],Vector2(43,43),4)
		if not unlocked: icon.modulate=Color("647489")
		UI.label(p,item[0],Rect2(92,6,305,38),21,UI.GOLD if unlocked else UI.DIM)
		UI.label(p,item[1],Rect2(92,43,459,34),17,UI.DIM)
		if unlocked:
			UI.label(p,"第 %d 天" % Game.s.achievements[id],Rect2(359,8,186,37),17,UI.MINT,UI.RIGHT)
	_pager(achievements_page,ceili(keys.size()/8.0))

func _pager(n: int, total: int) -> void:
	if total<=1: return
	var prev:=UI.button(frame,"上一页",Rect2(842,616,114,46),_page.bind(-1),"quiet",18)
	var next:=UI.button(frame,"下一页",Rect2(1083,616,114,46),_page.bind(1),"quiet",18)
	UI.label(frame,"%d / %d" % [n+1,total],Rect2(962,616,114,46),19,UI.DIM,UI.CENTER)
	prev.disabled=n==0
	next.disabled=n+1>=total

func _page(delta: int) -> void:
	if pick[4]=="log": log_page+=delta
	else: achievements_page+=delta
	_refresh()
