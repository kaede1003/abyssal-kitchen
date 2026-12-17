extends Control

const Instruments = preload("res://game/ui/instruments.gd")
const UI = preload("res://game/ui/ui.gd")
const Surface = preload("res://game/art/surface.gd")
const Workshop = preload("res://game/screen/workshop.gd")
const Cave = preload("res://game/world/caverns.gd")
const NAV := [["rope","装备"],["stove","餐厅"],["pack","仓库"],["repair","船坞"],["journal","日志"]]
var view: Node2D
var hud: Control
var overlay: Control
var modal_id := ""

func _ready() -> void:
	view = Surface.new()
	add_child(view)
	hud = UI.layer(self)
	rebuild()
	if not Game.s.debrief.is_empty():
		_debrief()

func rebuild() -> void:
	UI.clear(hud)
	var s:=Game.s
	var day:=UI.layer(hud,Rect2(27,17,379,84))
	UI.icon(day,"moon" if s.evening else "sun",Vector2(32,30),4.3)
	Instruments.label(day,"第 %d 天" % s.day,Rect2(76,0,272,55),36)
	Instruments.label(day,s.planet,Rect2(78,50,286,39),24,UI.SKY)
	UI.tip(day,"%s    ·    %s"%["故事" if s.mode=="story" else "无尽","黄昏" if s.evening else "白昼"])
	var resources:=UI.layer(hud,Rect2(757,17,560,61))
	for i in 3:
		var item:=UI.layer(resources,Rect2([0,176,311][i],0,[170,132,250][i],61))
		UI.icon(item,["coin","star","fuel"][i],Vector2(23,30),3)
		var txt:=str(s.credits) if i==0 else (str(s.rep) if i==1 else ("%d / 12"%s.fuel))
		Instruments.label(item,txt,Rect2(53,0,147,60),24,UI.GOLD if i==0 else UI.CREAM)
		UI.tip(item,["星币","口碑","星际燃料"][i])
	Instruments.key(hud,"book",Rect2(1264,16,61,61),_manual,"手册    F1")
	Instruments.key(hud,"pause",Rect2(1354,16,59,61),_pause,"暂停    Esc","", "plain",1.18)
	var goal:=_goal()
	var pin:=Instruments.key(hud,goal[0],Rect2(32,119,409,52),open_book.bind(4),goal[2],goal[1],"plain",.88)
	pin.accessibility_name=goal[1]
	if s.market:
		Instruments.key(hud,"fuel",Rect2(32,171,185,47),open_book.bind(2,"market"),"灰帽商人    ·    %d 格燃料" % s.market_left,"黑市","plain",.82)
	if not s.quest.is_empty() and Game.count(s.quest.item)>=s.quest.qty:
		Instruments.key(hud,"journal",Rect2(32,218 if s.market else 171,209,47),open_book.bind(4),Game.quest_text(),"交付委托","plain",.82)
	var names:=["主武器和装备    1","设施和雇员    2","库存与补给    3","维修与燃料    4","委托、情报与成就    5"]
	for i in 5:
		var x:=29+i*89
		var b:=Instruments.key(hud,NAV[i][0],Rect2(x,690,76,77),open_book.bind(i),names[i],"","tool")
		b.flag = (i==4 and s.new_quest) or (i==3 and Game.can_leave())
		Instruments.label(b,NAV[i][1],Rect2(-1,70,78,34),24,UI.CREAM,UI.CENTER,4)
	if not s.evening:
		var where:="原点" if s.site_x==0 else ("%s %d m" % ["西" if s.site_x<0 else "东",absi(s.site_x)])
		var name_label:=Instruments.label(hud,where,Rect2(649,632,142,54),24,UI.SKY,UI.CENTER,6)
		UI.tip(name_label,"移泊换井口    ·    不耗燃料")
		for dx in [-1,1]:
			var b:=Instruments.key(hud,"left" if dx<0 else "right",Rect2(602 if dx<0 else 784,631,55,56),_drive.bind(dx),"向西移泊    A" if dx<0 else "向东移泊    D","","plain",1.24)
			b.disabled=absi(s.site_x+dx*10)>20
		Instruments.key(hud,"dinner",Rect2(1005,706,152,66),_skip_prompt,"跳过白天    N","营业")
	Instruments.key(hud,"dinner" if s.evening else "drill",Rect2(1165,701,238,77),_primary,"准备晚餐    Enter" if s.evening else "进入矿井    Enter","营业" if s.evening else "下井","main",1.2)

func _goal() -> Array:
	var s := Game.s
	if Game.can_leave():
		return ["compass","可以启航了","前往船坞查看航线。启航后，下一站的店面要重新布置。"]
	if s.mode=="endless" and s.clues==0:
		return ["compass","第 %d 站  ·  巡回餐厅"%s.visited,"经营换星酵，在船坞制满 3 格燃料即可换星。也可留下挑战守卫。"]
	if s.evening and s.clues<2:
		return ["dinner","听听食客的故事","今晚让至少 3 位客人满意，打听古门的线索，还能收到星酵。"]
	if s.clues==0:
		return ["drill","第一顿晚餐","按住 S 下凿，采集灯菇和铜矿。R 返航。"]
	if s.clues==1:
		return ["signal","古门的传闻  ·  1 / 3","服务 3 人。机库需岩板 2、铜矿 2 和 75 星币。"]
	if s.clues==2 and s.shop.hangar==0:
		return ["hangar","把机库修起来","到「餐厅」装机库，星际客人才会来。缺少材料可在仓库补货。"]
	if s.clues==2:
		return ["signal","星际来客  ·  2 / 3","有机库了。今晚招待一位星际客人，并让至少 3 位食客满意。"]
	if not s.boss_dead:
		var gate := Cave.vault_column(s.seed_id)
		var where := "%s %d 米" % ["西" if gate<0 else "东",absi(gate)]
		if s.gear.rope<3:
			return ["rope","古门在地下 44 米","装备页把牵引绳升到 3 级，再移到原点以%s的井口下潜。" % where]
		return ["core","古门入口  ·  原点以"+where,"在地图标记处往下凿。守卫蓄力时，用脉冲枪击穿甲壳。"]
	if s.repaired<3:
		if Game.count("core")==0:
			return ["pack","找回地心焰","沿原路下井，按 M 查找遗失包。靠近物资后按 E 拾取。"]
		return ["repair","重燃引擎  ·  %d / 3" % s.repaired,"到船坞完成维修。缺少普通材料时，可前往仓库补货。"]
	return ["fuel","下一站的燃料","每服务 3 位客人能获得一份星酵。在船坞用它提炼 2 格燃料。"]

func _pause() -> void:
	Game.menu_requested.emit("pause")

func _manual() -> void:
	Game.menu_requested.emit("help")

func _drive(dx: int) -> void:
	if not Game.s.evening and absi(Game.s.site_x+10*dx)<=20:
		view.move_to(Game.s.site_x+10*dx)
		rebuild()

func open_book(index: int, section: String="") -> void:
	if is_instance_valid(overlay):
		return
	overlay = Workshop.new()
	modal_id = "workshop"
	UI.place(self,overlay,UI.RECT,Control.MOUSE_FILTER_STOP)
	overlay.closed.connect(close_modal)
	overlay.select(index,section)
	Sound.fx("open")

func close_modal() -> void:
	if is_instance_valid(overlay):
		remove_child(overlay)
		overlay.queue_free()
		overlay=null
	if modal_id=="haul":
		Game.s.debrief = {}
		Game.save_game()
	modal_id = ""
	rebuild()

func _primary() -> void:
	if Game.s.evening:
		Game.start_dinner()
	else:
		Game.start_dive()

func _skip_prompt() -> void:
	if Game.s.evening or is_instance_valid(overlay):
		return
	overlay=UI.layer(self,UI.RECT,true)
	modal_id="skip"
	UI.swatch(overlay,UI.RECT,Color("090d1bb8"))
	var p := UI.panel(overlay,Rect2(391,250,658,310))
	UI.label(p,"今天直接开店？",Rect2(40,30,580,60),33)
	UI.paragraph(p,"将跳过今天的探索。",Rect2(40,97,578,86),21,UI.SKY)
	UI.button(p,"继续整备",Rect2(40,208,271,61),close_modal)
	UI.button(p,"提前营业",Rect2(337,208,278,61),Game.start_dinner,"primary")

func _debrief() -> void:
	overlay = UI.layer(self,UI.RECT,true)
	modal_id = "haul"
	var data: Dictionary = Game.s.debrief
	UI.swatch(overlay,UI.RECT,Color("070c18b8"))
	var p := UI.panel(overlay,Rect2(286,164,868,482))
	UI.icon(p,"heart" if data.dead else "pack",Vector2(67,61),4)
	UI.label(p,"克隆舱已激活" if data.dead else "返航清单",Rect2(110,27,500,63),31,UI.RED if data.dead else UI.MINT)
	UI.label(p,"本次最深   %d 米" % data.depth,Rect2(572,42,251,42),21,UI.DIM,UI.RIGHT)
	UI.swatch(p,Rect2(40,112,788,2),UI.BORDER)
	if data.dead:
		var lost: Array = Game.s.world.get("lost",[])
		var note := "背包留在了井下。"
		if not lost.is_empty():
			var pt: Dictionary = lost.back()
			note = "遗失包    ·    横坐标 %d    /    地下 %d 米" % [pt.x,pt.y]
		UI.paragraph(p,note,Rect2(53,154,750,168),24,UI.CREAM)
	elif data.haul.is_empty():
		UI.paragraph(p,"空手返航。井道已记录。",Rect2(50,158,760,157),24,UI.CREAM)
	else:
		var i := 0
		for id in data.haul:
			var x := 44+198*(i%4)
			var y := 139+63*(i/4)
			UI.icon(p,id,Vector2(x+22,y+24),3)
			UI.label(p,"%s ×%d" % [Game.item_name(id),data.haul[id]],Rect2(x+52,y,145,48),21)
			i+=1
		UI.label(p,"已入仓",Rect2(43,327,779,40),19,UI.DIM)
	UI.button(p,"地表整备",Rect2(43,387,372,60),close_modal)
	UI.button(p,"备菜营业",Rect2(448,387,377,60),Game.start_dinner,"primary")

func handle_back() -> bool:
	if not is_instance_valid(overlay):
		return false
	if overlay.has_method("handle_back") and overlay.handle_back():
		return true
	close_modal()
	return true

func _unhandled_input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	if is_instance_valid(overlay):
		if modal_id in ["haul","skip"] and e.keycode==KEY_ENTER:
			Game.start_dinner()
		elif modal_id=="workshop":
			overlay.key_pressed(e.keycode)
	elif e.keycode>=KEY_1 and e.keycode<=KEY_5:
		open_book(e.keycode-KEY_1)
	else:
		match e.keycode:
			KEY_ENTER, KEY_SPACE:
				_primary()
			KEY_LEFT, KEY_A:
				_drive(-1)
			KEY_RIGHT, KEY_D:
				_drive(1)
			KEY_N:
				if Game.s.evening:
					_primary()
				else:
					_skip_prompt()
			KEY_I:
				open_book(2)
			KEY_TAB:
				open_book(0)
			_:
				return
	get_viewport().set_input_as_handled()
