extends Control

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const Demo = preload("res://game/core/demo.gd")
var page := ""
var previous := ""
var help_index := 0
var owner_game: Control
var languages:Control

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	owner_game = get_parent()

func draw_page(id: String) -> void:
	if page!=id:
		previous = page
		page = id
	UI.clear(self)
	UI.swatch(self,UI.RECT,Color("160e07be"))
	match page:
		"pause":
			_pause()
		"settings":
			_options()
		"help":
			_guide()
		"quit","failed":
			_exit_dialog()

func back() -> void:
	Sound.fx("back")
	if is_instance_valid(languages) and languages.is_inside_tree():
		languages.get_parent().remove_child(languages)
		languages.queue_free()
		languages=null
		return
	if page in ["help","settings","quit"] and previous=="pause":
		draw_page("pause")
	else:
		owner_game.close_menu()

func _pause() -> void:
	var demo := Demo.is_demo()
	var ph := 526.0 if demo else 454.0
	var py := (810.0 - ph) * 0.5
	var p := Ink.backplate(self, Rect2(490, py, 460, ph), 0.98)
	UI.label(p, "旅程暂停", Rect2(40, 26, 380, 56), 34, Ink.Gold, UI.CENTER)
	UI.swatch(p, Rect2(56, 90, 348, 2), Color("7d583066"))
	var y := 114.0
	UI.button(p, "继续游戏", Rect2(64, y, 332, 64), back, "primary", 24)
	y += 84.0
	if demo:
		var wb := UI.button(p, "试玩版说明 / 愿望单", Rect2(64, y, 332, 58), owner_game.show_menu.bind("demo_finale"), "mint", 21)
		wb.name = "PauseDemoWishlistBtn"
		y += 74.0
	UI.button(p, "游戏设置", Rect2(64, y, 332, 58), draw_page.bind("settings"), "default", 22)
	y += 76.0
	UI.button(p, "保存并返回标题", Rect2(64, y, 332, 58), owner_game.return_title, "default", 22)
	y += 76.0
	if not OS.has_feature("web"):
		UI.button(p, "退出游戏", Rect2(64, y, 332, 58), draw_page.bind("quit"), "danger", 22)

func _exit_dialog() -> void:
	var p := Ink.backplate(self,Rect2(410,249,620,312),.98)
	var fail := page=="failed"
	UI.label(p,"无法保存" if fail else "退出游戏？",Rect2(41,30,518,57),32)
	var detail := "将保存当前进度。" if Game.playing else "下次见，船长。"
	UI.paragraph(p,"存档写入失败。现在退出可能会丢失本次进度。" if fail else detail,Rect2(41,92,535,82),21)
	UI.button(p,"取消",Rect2(41,211,251,56),back)
	UI.button(p,"仍然退出" if fail else "确认退出",Rect2(321,211,257,56),owner_game.quit_game.bind(fail),"danger")

func _options() -> void:
	var p := Ink.backplate(self,Rect2(320,56,800,696),.98)
	UI.label(p,"游戏设置",Rect2(49,27,242,55),32,Ink.Gold)
	var large:bool=Game.settings.get("large_text",false)
	var reading:=UI.button(p,"字号：大字" if large else "字号：标准",Rect2(337,30,266,48),_toggle.bind("large_text"),"selected" if large else "quiet",20)
	reading.name="ReadingSize"
	UI.tip(reading,"调整井下耐久、氧气、深度、危险提醒和悬停提示的字号。")
	UI.button(p,"返回",Rect2(637,30,116,48),back,"quiet")
	UI.label(p,"语言",Rect2(55,90,319,55),22)
	var idx:=maxi(0,L10n.CODES.find(L10n.current))
	var language:=UI.button(p,L10n.NAMES[idx],Rect2(407,93,343,48),_languages,"quiet",21)
	language.name="Language"
	language.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	UI.tip(language,"Language")
	for i in 3:
		var id: String = ["master","music","fx"][i]
		var y := 168+i*72
		UI.label(p,["主音量","音乐","音效"][i],Rect2(55,y,158,50),22)
		var num := UI.label(p,"%d%%" % roundi(Game.settings[id]*100),Rect2(644,y,93,50),20,UI.AMBER,UI.RIGHT)
		var slider := HSlider.new()
		slider.step = 0.01
		slider.max_value = 1.0
		slider.value = Game.settings[id]
		slider.add_theme_stylebox_override("slider",UI.box(Color("d3be96"),Color("7d583088"),5,1))
		slider.get_theme_stylebox("slider").content_margin_top = 5
		slider.get_theme_stylebox("slider").content_margin_bottom = 5
		for key in ["grabber_area","grabber_area_highlight"]:
			slider.add_theme_stylebox_override(key,UI.box(Color("d68c28"),Color("9a520d"),4,0))
		UI.place(p,slider,Rect2(213,y+2,405,47),Control.MOUSE_FILTER_STOP)
		slider.value_changed.connect(_volume.bind(id,num))
		slider.drag_ended.connect(_store_levels)
	UI.swatch(p,Rect2(47,394,706,2),Color("7d583066"))
	var row_y := 406
	if not OS.has_feature("web"):
		var fs_lbl := UI.label(p,"全屏显示",Rect2(55,row_y,523,52),21)
		fs_lbl.name = "Opt_fullscreen"
		var fs_switch := UI.button(p,"开启" if Game.settings["fullscreen"] else "已关闭",Rect2(600,row_y+4,145,44),_toggle.bind("fullscreen"),"selected" if Game.settings["fullscreen"] else "quiet",19)
		fs_switch.name = "Switch_fullscreen"
		UI.tip(fs_switch,"切换全屏    F11")
		row_y += 55
		_window_size(p, row_y)
		row_y += 55
	var tail_ids := ["motion","hints","autopause"]
	var tail_labels := ["环境动态与转场","新手引导提示","失焦暂停"]
	for i in range(tail_ids.size()):
		var id: String = tail_ids[i]
		var lbl := UI.label(p,tail_labels[i],Rect2(55,row_y,523,52),21)
		lbl.name = "Opt_" + id
		var switch := UI.button(p,"开启" if Game.settings[id] else "已关闭",Rect2(600,row_y+4,145,44),_toggle.bind(id),"selected" if Game.settings[id] else "quiet",19)
		switch.name = "Switch_" + id
		row_y += 55

func _languages()->void:
	languages=UI.layer(self,UI.RECT,true)
	languages.name="Languages"
	UI.swatch(languages,UI.RECT,Color("160e07c0"))
	var card:=Ink.backplate(languages,Rect2(300,146,840,518),.98)
	UI.label(card,"语言",Rect2(52,30,499,61),34,Ink.Gold)
	UI.button(card,"返回",Rect2(641,34,143,51),back,"quiet",20)
	for i in L10n.CODES.size():
		var box:=Rect2(48+(i%2)*383,112+76*(i/2),362,60)
		var code:String=L10n.CODES[i]
		var option:=UI.button(card,L10n.NAMES[i],box,_language.bind(code),"mint" if code==L10n.current else "quiet",23)
		option.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
		option.name=code


func _language(code:String)->void:
	if L10n.choose(code):
		languages=null
		draw_page("settings")


func _window_size(p: Control, y: int = 461) -> void:
	var area := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var options := Game.window_choices()
	var idx := -1
	var saved_w := int(Game.settings.get("window_width", 0))
	var saved_h := int(Game.settings.get("window_height", 0))
	for i in range(options.size()):
		if saved_w == options[i].x and (saved_h <= 0 or saved_h == options[i].y):
			idx = i
			break
	if idx == -1 and saved_w > 0:
		for i in range(options.size()):
			if saved_w == options[i].x:
				idx = i
				break
	var text := "自动适配"
	if Game.settings.fullscreen:
		text = "原生   %d × %d" % [area.x, area.y]
	elif idx != -1:
		text = "%d × %d" % [options[idx].x, options[idx].y]
	elif saved_w > 0:
		var shown_h := saved_h if saved_h > 0 else roundi(float(saved_w) * 9.0 / 16.0)
		if saved_h <= 0:
			for res in Game.RESOLUTIONS:
				if res.x == saved_w:
					shown_h = res.y
					break
		text = "%d × %d" % [saved_w, shown_h]
	var res_lbl := UI.label(p,"输出分辨率" if Game.settings.fullscreen else "窗口分辨率",Rect2(55,y,260,52),21)
	res_lbl.name = "Opt_resolution"
	var left := UI.button(p,"〈",Rect2(375,y+4,58,44),_cycle_size.bind(idx,-1),"quiet",20)
	left.name = "ResPrev"
	var right := UI.button(p,"〉",Rect2(689,y+4,58,44),_cycle_size.bind(idx,1),"quiet",20)
	right.name = "ResNext"
	left.disabled = Game.settings.fullscreen or options.is_empty()
	right.disabled = left.disabled
	var val_lbl := UI.label(p,text,Rect2(433,y,256,52),20,UI.BLUE,UI.CENTER)
	val_lbl.name = "ResValue"

func _cycle_size(idx: int, dx: int) -> void:
	var choices := Game.window_choices()
	if choices.is_empty():
		return
	idx = posmod(idx+1+dx,choices.size()+1)-1
	if idx >= 0:
		Game.settings.window_width = choices[idx].x
		Game.settings.window_height = choices[idx].y
	else:
		Game.settings.window_width = 0
		Game.settings.window_height = 0
	Game.apply_display()
	Game.save_settings()
	draw_page("settings")

func _volume(val: float, id: String, num: Label) -> void:
	Game.settings[id] = val
	num.text = "%d%%" % roundi(val*100)
	Game.apply_levels()
	Game.save_settings()

func _store_levels(_changed: bool) -> void:
	Game.apply_levels()
	Game.save_settings()
	Sound.fx("select")

func _toggle(id: String) -> void:
	if id=="fullscreen":
		Game.set_fullscreen(not Game.settings.fullscreen)
	else:
		Game.settings[id] = not Game.settings[id]
		if id=="large_text":
			owner_game.theme=UI.make_theme()
			if is_instance_valid(owner_game.screen):
				owner_game.screen.queue_redraw()
		if id=="hints":
			UI.refresh_hints(owner_game.screen)
		Game.save_settings()
	draw_page("settings")

func _guide() -> void:
	if not has_meta("manual_opened"):
		match Game.s.phase:
			"dinner": help_index = 1
			"space","landing","ending": help_index = 2
		set_meta("manual_opened",true)
	var manual := preload("res://game/ui/manual.gd").new()
	manual.name = "Manual"
	manual.chapter = help_index
	manual.gamepad = "pad" in owner_game and owner_game.pad.active
	manual.resume_pause = previous=="pause"
	manual.closed.connect(back)
	manual.turned.connect(func(index: int): help_index = index)
	UI.place(self,manual,UI.RECT,Control.MOUSE_FILTER_STOP)

func _show_help(which: int) -> void:
	help_index = which
	draw_page("help")
