extends Control
## Traverse the actual options screen once per supported locale. The
## temporary locale change is undone before exiting the test.
const Menu=preload("res://game/ui/menu.gd")
const UI=preload("res://game/ui/ui.gd")
const Manual=preload("res://game/ui/manual.gd")
var tests:=0
var failures:=0
var shots:=""
var widest:=0.
var overs:=0


func check(ok:bool,msg:String)->void:
	tests+=1
	if not ok:
		failures+=1
		push_error(msg)


func _equivalent(a:String,b:String)->bool:
	# The shared typeface uses an ASCII apostrophe in Latin text.
	return a.replace("’","'")==b.replace("’","'")


func photo(key:String)->void:
	if shots.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(key+".png"))==OK,key)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.settings.motion=false
	Game.new_game("story",42)
	Game.go("base")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	var existed:=FileAccess.file_exists(L10n.PATH)
	var previous:=L10n.current
	var table:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://game/i18n/shell.json"))
	var menu:=Menu.new()
	theme=UI.make_theme()
	UI.place(self,menu,UI.RECT)
	menu.draw_page("settings")
	for i in L10n.CODES.size():
		var code:String=L10n.CODES[i]
		menu.find_child("Language",true,false).pressed.emit()
		if i==0:await photo("languages")
		menu.find_child(code,true,false).pressed.emit()
		check(L10n.current==code and menu.find_child("Language",true,false).text==L10n.NAMES[i],"Language selection "+code)
		check(FileAccess.get_file_as_string(L10n.PATH).strip_edges()==code,"Persistence "+code)
		for src in ["游戏设置","继续旅程","录像舱","打开录像舱    F8","开启","已关闭","确认造型","选择章节","操作手册"]:
			check(_equivalent(L10n.t(src),src if i==0 else table[src][i-1]),"Translated "+code+" "+src)
		var date:=L10n.t("苍蓝    第 53 天    ·    餐厅")
		check(date.contains("53") and not date.contains("{0}"),"Template "+code)
		for group in [Manual.LESSONS,Manual.PAD_LESSONS]:
			for section in group:
				for row in section:
					for src in row:
						var value:=L10n.t(src)
						check(not value.is_empty() and _equivalent(value,src if i==0 else table[src][i-1]),"Manual "+code+" "+src)
						check(value.count("@")%2==0,"Balanced key ink")
						if src==row[0]:continue
						var w:=0.
						for part in value.split("@"):w+=UI.FONT.get_string_size(part,0,-1,14).x
						widest=maxf(widest,w)
						if w>399.:
							overs+=1
							print("WIDE ",code," ",w," ",value)
		if code in ["en","ko","ru","de","zh_CN"]:await photo("options-"+code)
		if code=="en":
			menu.draw_page("help")
			await photo("guide")
			menu.draw_page("settings")
	menu.free()
	L10n.choose(previous)
	if not existed:DirAccess.remove_absolute(ProjectSettings.globalize_path(L10n.PATH))
	await Sound.shutdown()
	print("SHELL · %d checks | %d failures | width %.1f | %d long lines"%[tests,failures,widest,overs])
	get_tree().quit(int(failures!=0))
