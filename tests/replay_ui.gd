extends Control
## Real .akrep files in an isolated temporary library. The fixture supplies
## transport callbacks, never opens a campaign slot or starts simulation.
const Library=preload("res://game/replay/library.gd")
const Tape=preload("res://game/replay/tape.gd")
const UI=preload("res://game/ui/ui.gd")
const Title=preload("res://game/screen/title.gd")
const Menu=preload("res://game/ui/menu.gd")
var page:Library
var shots:=""
var checks:=0
var failures:=0
var recording:=false
var armed:=false
var playing:=false
var paused:=false
var finished:=false
var speed:=1.
var info:Dictionary={}
var index:=0
var position_ticks:=0
var record_ticks:=0
var error:=""
var root:=""
var popup:Control


func check(ok:bool,note:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		push_error(note)
	return ok


func snap(key:String)->void:
	if shots.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(key+".png"))==OK,key)


func close_menu()->void:pass
func quit_game(_force:=false)->void:pass
func return_title()->void:pass


func _fixture(path:String,title:String)->bool:
	var writer:=Tape.new()
	if not writer.create(path,title,42):return false
	for part in ["夕阳码头","烹饪研究所","重返星港"]:
		if not writer.append({"title":part,"state":Game.s.duplicate(true),"phase":Game.s.phase,"ticks":2000,"events":[]}):
			writer.close()
			push_error(writer.error)
			return false
	return writer.finish()


func start_recording()->bool:
	recording=Game.playing
	armed=not recording
	close_library()
	return true


func save_recording(path:String,title:String)->bool:
	if not path.is_empty() and not _fixture(path,title):return false
	armed=false
	recording=false
	page.library()
	return true


func open_replay(path:String)->bool:
	var tape:=Tape.new()
	if not tape.open(path):return false
	info=tape.info
	playing=true
	tape.close()
	close_library()
	return true


func close_library()->void:page.hide_library()
func toggle_pause()->void:
	paused=not paused
	page.refresh()


func set_speed(x:float)->void:
	speed=x
	page.refresh()


func jump(i:int)->void:
	index=i
	position_ticks=i*2000
	page.refresh()


func stop_playback()->void:
	playing=false
	page.library()


func _event(id:String)->void:
	if id=="replays":page.library()


func _clean(folder:String)->void:
	var dir:=DirAccess.open(folder)
	if not dir:return
	for item in dir.get_files():dir.remove(item)
	for child in dir.get_directories():_clean(folder.path_join(child))
	DirAccess.remove_absolute(folder)


func _ready()->void:
	Game.test_mode=true
	var published:={"source":"随船录像","info":{"title":"从坠机到星海"}}
	var language:=L10n.current
	L10n._activate("en")
	check(Library._display_title(published,"")=="From Crash to Cosmos","Translate bundled recordings")
	published.source="我的录像"
	check(Library._display_title(published,"")=="从坠机到星海","Do not translate user titles")
	L10n._activate(language)
	Game.settings.motion=false
	Sound.set_levels(0,0,0)
	if DisplayServer.get_name()=="X11":get_window().gui_embed_subwindows=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	theme=UI.make_theme()
	root=ProjectSettings.globalize_path("user://replay-ui-%d"%OS.get_process_id())
	Game.storage.folder=root.path_join("saves")
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.new_game("story",42)
	Game.go("base")
	Game.playing=false
	Game.menu_requested.connect(_event)
	check(Game.storage.write(1,Game.s,true),"Isolated title save")
	var opening:=Title.new()
	UI.place(self,opening,UI.RECT)
	page=Library.new()
	UI.place(self,page,UI.RECT)
	page.setup(self)
	var shelf:=page.shelf
	shelf.home=root.path_join("my")
	shelf.executable=root.path_join("bin/Kitchen")
	await snap("title")
	opening.buttons[4].pressed.emit()
	check(page.opened and shelf.files.size()==0,"Title key opens empty library")
	await snap("empty")
	page.drawer.get_node("Start").pressed.emit()
	check(armed and not page.opened,"Arm on title")
	page.library()
	page.drawer.get_node("Cancel").pressed.emit()
	check(not armed and page.opened,"Cancel armed take")
	page.back()
	Game.playing=true
	var menu:=Menu.new()
	UI.place(self,menu,UI.RECT)
	menu.draw_page("pause")
	await snap("pause")
	menu.free()
	page.library()
	page.drawer.get_node("Start").pressed.emit()
	check(recording and not page.opened,"Record live session")
	record_ticks=6000
	page.library()
	await snap("save")
	page.drawer.get_node("Cancel").pressed.emit()
	check(recording and page.abandon,"Discard asks before ending the active recording")
	page.back()
	page.field.text="冰海上的最后一班船"
	page.field.text_changed.emit(page.field.text)
	page.drawer.get_node("Save").pressed.emit()
	check(shelf.files.size()==1 and not recording,"Save inside personal folder")
	check(_fixture(shelf.home.path_join(".hidden.akrep"),"不应显示"),"Temporary fixture")
	for i in 5:
		check(_fixture(root.path_join("bin/Replays/星际餐厅/海图/%02d.akrep"%i),
			["海底回声","重返赤炉","晶翼巢见闻","深渊中的银河宴","礁海上的一道曙光"][i]),"Nested published tape")
	var outside:=root.path_join("便携录像.akrep")
	check(_fixture(outside,"从深井到盛宴"),"Portable fixture")
	page._reload()
	check(shelf.files.size()==6,"Skip temporary files and include all nested published tapes")
	check(Library.Shelf.beside("/Users/me/AK.app/Contents/MacOS/AK")=="/Users/me/Replays","Outside Mac application bundle")
	check(Library.Shelf.beside("D:/Game/game.exe")=="D:/Game/Replays","Windows sibling folder")
	page._import(outside)
	check(shelf.files.size()==7 and shelf.files[page.selected].path.get_base_dir()==shelf.home,"Import to local folder")
	page._select(0)
	await snap("library")
	page._scroll(5)
	check(page.selected==5,"Turn page")
	page.drawer.get_node("Watch").pressed.emit()
	check(playing and not page.opened,"Play valid reel")
	var keys:=page.transport.keys
	keys.next.pressed.emit()
	check(index==1 and position_ticks==2000,"Next segment")
	keys.play.pressed.emit()
	check(paused,"Pause")
	await snap("transport")
	keys.speed.pressed.emit()
	check(speed==2.,"Double speed")
	keys.previous.pressed.emit()
	check(index==0,"Previous segment")
	keys.next.pressed.emit()
	keys.replay.pressed.emit()
	check(index==0,"Replay from start")
	keys.play.pressed.emit()
	check(not paused,"Continue")
	# A long catalogue has bounded pages. Segment offsets retain frame
	# accuracy, independent of the number of visible marks on the bar.
	for i in 147:info.parts.append({"title":"第 %d 天 · 返回矿区"%(i+4),"phase":"base","ticks":2000,"seed":42})
	info.total=300000
	var cuts:=page.transport.cuts
	cuts.reset(self)
	page.transport.chooser.pressed.emit()
	check(cuts.visible and cuts.page==0 and cuts.pick(.5)==75 and cuts.pick(1.)==149,"Chapter boundaries on 150 cuts")
	cuts.get_node("Later").pressed.emit()
	check(cuts.page==1 and cuts.has_node("Chapter7"),"Paged choice")
	await snap("chapters")
	cuts.get_node("Chapter10").pressed.emit()
	check(not cuts.visible and index==10,"Start at exact segment")
	keys.leave.pressed.emit()
	check(page.opened and not playing,"Exit to catalogue")
	var bad:=FileAccess.open(root.path_join("bad.akrep"),FileAccess.WRITE)
	bad.store_string("not a replay")
	bad.close()
	page._import(root.path_join("bad.akrep"))
	check(not page.message.text.is_empty() and shelf.files.size()==7,"Reject malformed import")
	page.drawer.get_node("Start").pressed.emit()
	page.library()
	page._choose_file(true)
	check(page.picker.file_mode==FileDialog.FILE_MODE_SAVE_FILE,"Custom file picker")
	page.picker.hide()
	page._picked(root.path_join("custom"))
	page._save()
	check(FileAccess.file_exists(root.path_join("custom.akrep")) and shelf.files.size()==8,"Custom extension and listing")
	page._choose_file(false)
	check(page.picker.file_mode==FileDialog.FILE_MODE_OPEN_FILE,"Open file picker")
	page.picker.hide()
	page.back()
	page.free()
	opening.free()
	_clean(root)
	await Sound.shutdown()
	print("REPLAY UI · %d checks | %d failures"%[checks,failures])
	get_tree().quit(int(failures>0))
