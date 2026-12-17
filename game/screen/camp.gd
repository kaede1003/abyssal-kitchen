extends Control

const Instruments = preload("res://game/ui/instruments.gd")
const UI = preload("res://game/ui/ui.gd")
const Surface = preload("res://game/art/surface.gd")
const Workshop = preload("res://game/screen/workshop.gd")
const Cave = preload("res://game/world/caverns.gd")
const Ground=preload("res://game/screen/ground_hud.gd")
const Device=preload("res://game/field/overlay.gd")
const Ink=preload("res://game/ui/breeze.gd")
const Art=preload("res://game/field/artwork.gd")
var view: Node2D
var hud: Control
var overlay: Control
var modal_id := ""
var haul_page:=0

func _ready() -> void:
	view = Surface.new()
	add_child(view)
	hud = UI.layer(self)
	rebuild()
	if not Game.s.debrief.is_empty():
		_debrief()

func rebuild()->void:
	UI.clear(hud)
	hud.visible=true
	Ground.render(self)
	preload("res://game/screen/outfit_shop.gd").entry(self)

func open_device(which:String)->void:
	if is_instance_valid(overlay):close_modal()
	if which=="gear":
		open_book(0)
		return
	if which=="protection":
		if not Game.s.world.has("continent"):return
		overlay=preload("res://game/screen/outfit_shop.gd").new()
		overlay.closed.connect(close_modal)
	elif which=="outfit":
		overlay=preload("res://game/screen/outfit.gd").new()
		overlay.setup(Game.s.look)
		overlay.accepted.connect(_change_style)
		overlay.cancelled.connect(close_modal)
	else:
		overlay=Device.new()
		overlay.setup(null,which)
		overlay.closed.connect(close_modal)
		overlay.navigate.connect(open_device)
	modal_id=which
	hud.visible=false
	UI.place(self,overlay,UI.RECT,Control.MOUSE_FILTER_STOP)
	Sound.fx("open")

func _change_style(value:int)->void:
	Game.s.look=value
	Game.save_game()
	open_device("chef")

func _goal() -> Array:
	var s := Game.s
	if Game.can_leave():
		return ["compass","可以启航了","前往船坞查看航线。启航后，下一站的店面要重新布置。"]
	if s.mode=="endless" and s.clues==0:
		return ["compass","第 %d 站  ·  巡回餐厅"%s.visited,"经营换星酵，在船坞提炼燃料后换星。也可留下挑战守卫。"]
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
		if s.world.has("continent"):
			for depth in Game.PARTS:
				if not s.world.get("elites",{}).has(str(depth)):
					return ["repair",Game.item_name(Game.PARTS[depth]),Game.BOUNTIES[depth]]
		var gate := Cave.vault_column(s.seed_id,s.world.has("continent"))
		var where := "%s %d 米" % ["西" if gate<0 else "东",absi(gate)]
		if Game.attr("rope")<Game.gate_depth()+12:
			return ["rope","古门在地下 %d 米"%Game.gate_depth(),"延长牵引绳，再移到原点以%s的井口下潜。" % where]
		return ["core","古门入口  ·  原点以"+where,Game.Records.row(s.warden).counter]
	if s.repaired<3:
		if Game.count("core")==0:
			return ["pack","找回地心焰","沿原路下井，按 M 查找遗失包。靠近物资后按 E 拾取。"]
		return ["repair","重燃引擎  ·  %d / 3" % s.repaired,"到船坞完成维修。缺少普通材料时，可前往仓库补货。"]
	return ["fuel","下一站的燃料","每服务 3 位客人能获得一份星酵。在船坞用它提炼 2 格燃料。"]

func _pause() -> void:
	Game.menu_requested.emit("pause")

func _manual() -> void:
	Game.menu_requested.emit("help")

func stops()->Array[int]:
	var s:=Game.s
	var radius:=Cave.dimensions(s.seed_id,s.world.continent.story).x/2 if s.world.has("continent") else 48
	return Cave.docks(radius)

func _drive(dx: int) -> void:
	var sites:=stops()
	var i:=sites.find(Game.s.site_x)+dx
	if not Game.s.evening and i>=0 and i<sites.size():
		view.move_to(sites[i])
		rebuild()

func open_book(index: int, section: String="") -> void:
	if is_instance_valid(overlay):
		return
	overlay = Workshop.new()
	modal_id = "workshop"
	UI.place(self,overlay,UI.RECT,Control.MOUSE_FILTER_STOP)
	overlay.closed.connect(close_modal)
	overlay.navigate.connect(open_device)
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
	if is_instance_valid(overlay):
		remove_child(overlay)
		overlay.queue_free()
	hud.visible=false
	overlay = UI.layer(self,UI.RECT,true)
	modal_id = "haul"
	var data: Dictionary = Game.s.debrief
	UI.swatch(overlay,UI.RECT,Color("070c18b8"))
	var p := UI.layer(overlay,Rect2(267,143,906,517))
	Ink.backplate(p,Rect2(Vector2.ZERO,p.size),.90)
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
		var pages:=ceili(float(data.haul.size())/9)
		haul_page=clampi(haul_page,0,pages-1)
		for id in data.haul.keys().slice(haul_page*9,haul_page*9+9):
			var x := 43+274*(i%3)
			var y := 137+64*(i/3)
			var tex:=Art.texture(id)
			if tex:
				var face:=TextureRect.new()
				face.texture=tex
				face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
				UI.place(p,face,Rect2(x,y+1,47,47))
			else:
				UI.icon(p,id,Vector2(x+22,y+24),3)
			UI.label(p,"%s ×%d" % [Game.item_name(id),data.haul[id]],Rect2(x+52,y,205,48),20)
			i+=1
		if pages>1:
			var prev:=Instruments.key(p,"left",Rect2(635,321,55,52),_flip.bind(-1),"上一页")
			var nxt:=Instruments.key(p,"right",Rect2(786,321,55,52),_flip.bind(1),"下一页")
			prev.disabled=haul_page==0
			nxt.disabled=haul_page==pages-1
			Ink.label(p,"%d / %d"%[haul_page+1,pages],Rect2(689,322,98,52),22,Ink.White,UI.CENTER)
		UI.label(p,"已入仓  ·  %d 种"%data.haul.size(),Rect2(43,327,779,40),19,UI.DIM)
	Ink.link(p,Rect2(70,398,273,76),"repair","地表整备",close_modal,"返回地表    Esc",Ink.White,24)
	Ink.main(p,Rect2(559,401,280,71),"dinner","备菜营业",Game.start_dinner,"进入晚市    Enter")

func _flip(dir:int)->void:
	haul_page+=dir
	_debrief()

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
		elif modal_id in ["workshop","protection"]:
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
			KEY_U: open_device("protection")
			KEY_C: open_device("chef")
			KEY_B: open_device("pack")
			KEY_H: open_device("medals")
			KEY_G: open_device("book")
			KEY_V: open_device("hangar")
			KEY_I:
				open_book(2)
			KEY_TAB:
				open_book(0)
			_:
				return
	get_viewport().set_input_as_handled()
