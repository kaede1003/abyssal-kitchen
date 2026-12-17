extends Control

const UI = preload("res://game/ui/ui.gd")
var page := ""
var previous := ""
var help_index := 0
var owner_game: Control

func _ready() -> void:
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
	if page in ["help","settings","quit"] and previous=="pause":
		draw_page("pause")
	else:
		owner_game.close_menu()

func _pause() -> void:
	var p := UI.panel(self,Rect2(466,108,508,594),Color("111d31fc"),UI.BORDER,11)
	UI.label(p,"旅程暂停",Rect2(50,24,408,64),36,UI.CREAM,UI.CENTER)
	UI.label(p,"%s   ·   第 %d 天   /   %s" % [Game.s.planet,Game.s.day,Game.PHASE_NAMES[Game.s.phase]],Rect2(29,87,450,38),19,UI.DIM,UI.CENTER)
	UI.button(p,"继续游戏",Rect2(50,150,408,59),back,"primary",23)
	UI.button(p,"操作手册",Rect2(50,221,408,59),draw_page.bind("help"))
	UI.button(p,"游戏设置",Rect2(50,292,408,59),draw_page.bind("settings"))
	UI.button(p,"保存并返回标题",Rect2(50,363,408,59),owner_game.return_title)
	if not OS.has_feature("web"):
		UI.button(p,"退出游戏",Rect2(50,434,408,59),draw_page.bind("quit"),"quiet")
	UI.label(p,"存档 %02d   ·   已自动保存" % Game.slot if Game.last_save_ok else "未能保存，请检查磁盘空间",Rect2(20,515,468,40),18,UI.MINT if Game.last_save_ok else UI.RED,UI.CENTER)

func _exit_dialog() -> void:
	var p := UI.panel(self,Rect2(410,249,620,312))
	var fail := page=="failed"
	UI.label(p,"无法保存" if fail else "退出游戏？",Rect2(41,30,518,57),32)
	var detail := "将保存当前进度。" if Game.playing else "下次见，船长。"
	UI.paragraph(p,"存档写入失败。现在退出可能会丢失本次进度。" if fail else detail,Rect2(41,92,535,82),21)
	UI.button(p,"取消",Rect2(41,211,251,56),back)
	UI.button(p,"仍然退出" if fail else "确认退出",Rect2(321,211,257,56),owner_game.quit_game.bind(fail),"danger")

func _options() -> void:
	var p := UI.panel(self,Rect2(320,66,800,678),Color("111c30fc"))
	UI.label(p,"游戏设置",Rect2(49,27,530,55),32)
	UI.button(p,"返回",Rect2(637,30,116,48),back,"quiet")
	for i in 3:
		var id: String = ["master","music","fx"][i]
		var y := 110+i*72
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
	UI.swatch(p,Rect2(47,336,706,2),UI.BORDER)
	for i in range(4):
		var id: String = ["fullscreen","motion","hints","autopause"][i]
		if id=="fullscreen" and OS.has_feature("web"):
			continue
		var y := 346+i*55
		UI.label(p,["全屏显示","环境动态与转场","悬停提示","失焦暂停"][i],Rect2(55,y,523,52),21)
		var switch:=UI.button(p,"开启" if Game.settings[id] else "关闭",Rect2(600,y+4,145,44),_toggle.bind(id),"selected" if Game.settings[id] else "quiet",19)
		if id=="fullscreen": UI.tip(switch,"切换全屏    F11")
	if not OS.has_feature("web"):
		_window_size(p)
	UI.label(p,"已加载 %d 个内容包  ·  胡椒号重燃   v0.1.0" % Game.dlc.packs.size(),Rect2(52,621,680,33),16,UI.DIM)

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
	UI.label(p,"输出分辨率" if Game.settings.fullscreen else "窗口分辨率",Rect2(55,563,260,58),21)
	var left := UI.button(p,"〈",Rect2(375,569,58,44),_cycle_size.bind(idx,-1),"quiet",20)
	var right := UI.button(p,"〉",Rect2(689,569,58,44),_cycle_size.bind(idx,1),"quiet",20)
	left.disabled = Game.settings.fullscreen or options.is_empty()
	right.disabled = left.disabled
	UI.label(p,text,Rect2(433,563,256,58),20,UI.BLUE,UI.CENTER)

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
		if id=="hints":
			UI.refresh_hints(owner_game.screen)
		Game.save_settings()
	draw_page("settings")

func _guide() -> void:
	var p := UI.panel(self,Rect2(192,77,1056,656),Color("111c30fd"),UI.BORDER)
	UI.label(p,"胡椒号操作手册",Rect2(44,25,610,55),32)
	UI.button(p,"返回",Rect2(881,29,125,48),back,"quiet")
	for i in 3:
		UI.button(p,["下井与生存","餐厅与委托","维修与航行"][i],Rect2(44+326*i,102,315,51),_show_help.bind(i),"selected" if help_index==i else "quiet",21)
	var tips := [
		[
			["A / D  ·  空格","左右移动、跳跃。按住 S 下凿，W 收绳，F 悬停。"],
			["左键  ·  J","向鼠标方向钻岩，或配合方向键和 J 凿开身边的岩块。"],
			["右键  ·  K  ·  Q","攻击，K 自动瞄准。Q 切换热能刃和脉冲枪。"],
			["1 / 2 / 3","医疗包、氧气罐、爆破弹。氧气耗尽后会受伤。"],
			["Tab  ·  M  ·  E","查看背包和地图。靠近地上的物资或遗失包，按 E 拾取。"],
			["R 返回地表","成功撤回会将货物入仓。死亡后找回遗失包才能收回物资。"]
		],[
			["备菜","选一款招牌菜，然后开店。食材不够时，烤饼能免费补位。"],
			["空格  ·  1 至 5","空格优先接最急的单。数字键或点客单可指定座位。"],
			["T  ·  X","送茶延长耐心，每晚一次。X 在正常和双倍速度间切换。"],
			["好评与情报","每服务三位客人可得一份星酵。每晚可打听一条情报。"],
			["机库","装好机库才有星际来客。最后一条情报需要招待星际客人。"],
			["委托与黑市","白天到航行日志交货领赏。在商人来访后到补给站买燃料。"]
		],[
			["地表营地","让胡椒号低空移泊，更换井口。牵引绳绕过岩石会消耗长度。"],
			["古门","带够三条情报，在地图标记处向下凿。三级牵引绳更稳妥。"],
			["船坞","把带回的矿物、遗物和地心焰用于维修。用星酵提炼燃料。"],
			["航行","最短航线消耗三格燃料。通关故事后，原存档进入无尽模式。"],
			["换星","转让当地店面和设施，带走装备、仓库和星币。别忘了遗失包。"],
			["航图","点击行星飞往轨道，按 L 降落。星门通往另一片星系。"]
		]
	]
	for i in range(6):
		var y := 182+i*71
		var row: Array = tips[help_index][i]
		UI.label(p,row[0],Rect2(56,y,218,57),21,UI.AMBER)
		UI.label(p,row[1],Rect2(281,y,733,57),20,UI.CREAM)
		if i<5:
			UI.swatch(p,Rect2(48,y+66,950,1),UI.BORDER)

func _show_help(which: int) -> void:
	help_index = which
	draw_page("help")
