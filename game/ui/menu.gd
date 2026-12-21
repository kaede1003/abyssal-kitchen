extends Control

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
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
	UI.swatch(self,UI.RECT,Color("060b18c5"))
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
	var p := Ink.backplate(self,Rect2(466,84,508,642),.92)
	UI.label(p,"旅程暂停",Rect2(50,24,408,64),36,UI.CREAM,UI.CENTER)
	UI.label(p,"%s    第 %d 天    %s" % [Game.s.planet,Game.s.day,Game.PHASE_NAMES[Game.s.phase]],Rect2(29,87,450,38),19,UI.DIM,UI.CENTER)
	Ink.main(p,Rect2(103,136,302,69),"ship","继续游戏",back,"返回    Esc")
	var row_y := 211
	Ink.link(p,Rect2(138,row_y,298,57),"journal","操作手册",draw_page.bind("help"),"打开手册    F1")
	row_y += 57
	# DEV_REPLAY_BEGIN
	Ink.link(p,Rect2(138,row_y,298,57),"compass","录像舱",Game.menu_requested.emit.bind("replays"),"录制与回放    F8",Ink.Aqua)
	row_y += 57
	# DEV_REPLAY_END
	Ink.link(p,Rect2(138,row_y,298,57),"options","游戏设置",draw_page.bind("settings"),"声音、画面与辅助")
	row_y += 57
	Ink.link(p,Rect2(138,row_y,298,57),"journal","制作名单",Game.menu_requested.emit.bind("credits"),"查看制作团队与开源致谢",Ink.Aqua)
	row_y += 57
	Ink.link(p,Rect2(138,row_y,298,57),"ship","保存并返回标题",owner_game.return_title,"保存当前航行")
	row_y += 57
	if not OS.has_feature("web"):
		Ink.link(p,Rect2(138,row_y,298,57),"moon","退出游戏",draw_page.bind("quit"),"保存并退出",Ink.Fog)
	UI.label(p,"存档 %02d    已自动保存" % Game.slot if Game.last_save_ok else "未能保存，请检查磁盘空间",Rect2(20,568,468,40),18,UI.MINT if Game.last_save_ok else UI.RED,UI.CENTER)

func _exit_dialog() -> void:
	var p := Ink.backplate(self,Rect2(410,249,620,312),.94)
	var fail := page=="failed"
	UI.label(p,"无法保存" if fail else "退出游戏？",Rect2(41,30,518,57),32)
	var detail := "将保存当前进度。" if Game.playing else "下次见，船长。"
	UI.paragraph(p,"存档写入失败。现在退出可能会丢失本次进度。" if fail else detail,Rect2(41,92,535,82),21)
	UI.button(p,"取消",Rect2(41,211,251,56),back)
	UI.button(p,"仍然退出" if fail else "确认退出",Rect2(321,211,257,56),owner_game.quit_game.bind(fail),"danger")

func _options() -> void:
	var p := Ink.backplate(self,Rect2(320,35,800,740),.93)
	UI.label(p,"游戏设置",Rect2(49,27,242,55),32)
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
		slider.add_theme_stylebox_override("slider",UI.box(Color("344760"),Color("344760"),5,0))
		slider.get_theme_stylebox("slider").content_margin_top = 5
		slider.get_theme_stylebox("slider").content_margin_bottom = 5
		for key in ["grabber_area","grabber_area_highlight"]:
			slider.add_theme_stylebox_override(key,UI.box(UI.AMBER,UI.AMBER,4,0))
		UI.place(p,slider,Rect2(213,y+2,405,47),Control.MOUSE_FILTER_STOP)
		slider.value_changed.connect(_volume.bind(id,num))
		slider.drag_ended.connect(_store_levels)
	UI.swatch(p,Rect2(47,394,706,2),UI.BORDER)
	for i in range(4):
		var id: String = ["fullscreen","motion","hints","autopause"][i]
		if id=="fullscreen" and OS.has_feature("web"):
			continue
		var y := 404+i*55
		UI.label(p,["全屏显示","环境动态与转场","新手引导与悬停提示","失焦暂停"][i],Rect2(55,y,523,52),21)
		var switch:=UI.button(p,"开启" if Game.settings[id] else "已关闭",Rect2(600,y+4,145,44),_toggle.bind(id),"selected" if Game.settings[id] else "quiet",19)
		if id=="fullscreen": UI.tip(switch,"切换全屏    F11")
	if not OS.has_feature("web"):
		_window_size(p)
	var steam_note := ("  ·  " + Steam.status_label()) if Steam else ""
	var ver_text := "v%s%s" % [ProjectSettings.get_setting("application/config/version"), steam_note]
	var ver_lbl := UI.label(p, ver_text, Rect2(52,684,388,33), 16, UI.DIM)
	ver_lbl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if Steam and Steam.initialized:
		var ach_btn := UI.button(p, "Steam 成就", Rect2(446,678,144,42), Steam.open_achievements_overlay, "quiet", 18)
		UI.tip(ach_btn, "打开 Steam 成就界面")
	var credits_btn:=UI.button(p,"制作名单",Rect2(598,678,150,42),Game.menu_requested.emit.bind("credits"),"quiet",19)
	credits_btn.name="Credits"
	UI.tip(credits_btn,"查看制作团队与开源致谢")

func _languages()->void:
	languages=UI.layer(self,UI.RECT,true)
	languages.name="Languages"
	UI.swatch(languages,UI.RECT,Color("060b18c5"))
	var card:=Ink.backplate(languages,Rect2(300,146,840,518),.98)
	UI.label(card,"语言",Rect2(52,30,499,61),34)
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


func _window_size(p: Control) -> void:
	var area := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var options := Game.window_choices()
	var idx := -1
	for i in range(options.size()):
		if Game.settings.window_width==options[i].x:
			idx=i
	var text := "自动适配"
	if Game.settings.fullscreen:
		text="原生   %d × %d" % [area.x,area.y]
	elif idx!=-1:
		text="%d × %d" % [options[idx].x,options[idx].y]
	UI.label(p,"输出分辨率" if Game.settings.fullscreen else "窗口分辨率",Rect2(55,621,260,58),21)
	var left := UI.button(p,"〈",Rect2(375,627,58,44),_cycle_size.bind(idx,-1),"quiet",20)
	var right := UI.button(p,"〉",Rect2(689,627,58,44),_cycle_size.bind(idx,1),"quiet",20)
	left.disabled = Game.settings.fullscreen or options.is_empty()
	right.disabled = left.disabled
	UI.label(p,text,Rect2(433,621,256,58),20,UI.BLUE,UI.CENTER)

func _cycle_size(idx: int, dx: int) -> void:
	var choices := Game.window_choices()
	idx = posmod(idx+1+dx,choices.size()+1)-1
	Game.settings.window_width = choices[idx].x if idx>=0 else 0
	Game.apply_display()
	Game.save_settings()
	draw_page("settings")

func _volume(val: float, id: String, num: Label) -> void:
	Game.settings[id] = val
	num.text = "%d%%" % roundi(val*100)
	Game.apply_levels()
	Game.save_settings()

func _store_levels(_changed: bool) -> void:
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
