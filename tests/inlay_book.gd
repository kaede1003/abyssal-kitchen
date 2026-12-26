extends Node
const Ship=preload("res://game/screen/camp.gd")
const Pages=preload("res://game/screen/inlay_book.gd")
const Cave=preload("res://game/world/caverns.gd")
const UI=preload("res://game/ui/ui.gd")
var folder:=""
var checks:=0
var failures:=0


func expect(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		push_error(why)
		failures+=1


func _key(control,key:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=key
	e.pressed=true
	control._unhandled_input(e)


func _photo(label:String)->void:
	if folder.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	expect(img.save_png(folder.path_join(label+".png"))==OK,"Screenshot "+label)


func _menu()->void:
	Game.new_game("story",42)
	Game.go("base")
	var camp:=Ship.new()
	camp.theme=UI.make_theme()
	camp.size=UI.RECT.size
	add_child(camp)
	camp.close_modal()
	camp.open_device("chapters")
	var book=camp.overlay
	var original:=Game.s.duplicate(true)
	_key(book,KEY_I)
	var page:Pages=book.inlays
	expect(page.bands.size()==16 and page.selected==0,"Early recommendation is reachable")
	expect(page.bands[0].routes.size()==1,"No western tutorial shrine")
	_key(book,KEY_X)
	expect(not Game.s.world.atlas.has("tuned_inlay"),"A missing inlay cannot be tuned")
	await _photo("shallow")
	expect(page.get_node_or_null("Deep")==null,"Deep counter button removed from header")
	_key(book,KEY_TAB)
	var first_deep_zone:int=page.bands[page.selected].zone
	expect(not page.bands[page.selected].routes.is_empty() and page.bands[page.selected].routes[0].depth>=101,"Tab finds the first deep hall")
	_key(book,KEY_TAB)
	var next_deep_zone:int=page.bands[page.selected].zone
	expect(next_deep_zone!=first_deep_zone and not page.bands[page.selected].routes.is_empty() and page.bands[page.selected].routes[0].depth>=101,"Tab cycles through other deep halls")
	expect(Game.s==original,"Index generation must have no side effects")
	_key(book,KEY_END)
	var has_wrench:=false
	for child in page.paper.get_children():
		if str(child.get_meta("hover_text","")).contains("整备"):has_wrench=true
	expect(not has_wrench,"Supply wrench button removed from inlay detail panel")
	_key(book,KEY_T)
	expect(camp.modal_id=="protection" and camp.overlay.selected=="bit","Drill shortage goes to correct workshop")
	Game.s.gear.rope=4
	Game.s.protection.bit=6
	Game.s.world.atlas.inlays={}
	Game.s.book.seen["C006"]=true
	Game.s.world.atlas.traces={"event/rescue":42,"event/tune":42}
	for k in range(1,8):
		Game.s.world.atlas.inlays[str(k)]={"room":"R%03d"%(2*k),"depth":10*k-3,"day":1,"district":0,"via":"key"}
	camp.open_device("chapters")
	book=camp.overlay
	await _photo("entry")
	book.get_node("Inlays").pressed.emit()
	page=book.inlays
	var zone:int=page.bands[page.selected].zone
	var sel_routes:Array=page.bands[page.selected].routes
	expect(page.owned==7 and page.deep==0 and not page.bands[page.selected].done and not sel_routes.is_empty() and sel_routes[0].depth>=101,"First reachable deep reward comes before shallow leftovers")
	await _photo("deep")
	var before_side:=page.side
	_key(book,KEY_D)
	var path:Dictionary=page.bands[page.selected].routes[page.side]
	expect((page.bands[page.selected].routes.size()<=1 or page.side!=before_side) and path.depth>=101,"Side selection switches shafts on deep hall")
	if not folder.is_empty():
		L10n._activate("en")
		await _photo("deep-en")
		L10n._activate("zh_CN")
	expect(camp.handle_back() and not book.inlays and book.visible and camp.modal_id=="chapters","Esc goes back to the parent")
	expect(book.get_node("Inlays").visible and book.buttons[0].visible,"Existing entries are restored")
	_key(book,KEY_I)
	var prev_side:int=book.inlays.side
	_key(book,KEY_D)
	expect((book.inlays.bands[book.inlays.selected].routes.size()<=1 or book.inlays.side!=prev_side) and Game.ship_x()==0 and Game.s.phase=="base","Preview shaft without moving the crashed ship or diving")
	Game.s.evening=true
	camp.open_device("chapters")
	book=camp.overlay
	_key(book,KEY_I)
	page=book.inlays
	_key(book,KEY_HOME)
	expect(camp.modal_id=="chapters" and page.paper.get_node_or_null("Depart")==null,"No fast-travel Depart button in evening view")
	var volume:=Game.attr("volume")
	var mass:=Game.attr("weight")
	var cash:int=Game.s.credits
	expect(page.paper.get_node("Tune").get_meta("hover_text").contains(Pages.Inlays.enhanced(1)),"Hover previews the tuned value")
	page.paper.get_node("Tune").pressed.emit()
	expect(Pages.Inlays.tuned(Game.s,1) and Game.attr("volume")==volume+3,"Click tunes immediately even at night")
	await _photo("owned")
	_key(book,KEY_S)
	_key(book,KEY_X)
	expect(Pages.Inlays.tuned(Game.s,2) and Game.attr("volume")==volume and Game.attr("weight")==mass+4,"Switch one effect without erasing either inlay")
	_key(book,KEY_X)
	expect(not Game.s.world.atlas.has("tuned_inlay") and Game.attr("weight")==mass and Game.s.credits==cash,"Undo with no fee")
	_key(book,KEY_DOWN)
	_key(book,KEY_X)
	expect(not Game.s.world.atlas.has("tuned_inlay"),"An unfinished quest blocks tuning despite owning the inlay")
	camp.free()
	Game.s.world.continent.erase("relief")
	expect(Pages.approach_chart().is_empty(),"No new route in a legacy chart")


func _routes(mode:String,seed_id:int,port:=0)->void:
	Game.new_game(mode,seed_id)
	if mode=="story":Game.go("base")
	if port:
		Game.s.repaired=3
		expect(Game.move_district(port),"Switch to district %d"%port)
	var before:=Game.s.duplicate(true)
	var rows:=Pages.approach_chart()
	expect(before==Game.s,"An unopened district remains unopened")
	var cave:=Cave.new()
	cave.setup(Game.cave_seed(),Game.s.biome,Game.s.day,Game.s.world,Game.s.warden)
	expect(rows==Pages.approach_chart(),"Predicted and saved layout agree")
	var remaining:=0
	for room in cave.sites.rooms:
		if room.micro or room.mode=="district":continue
		remaining+=1
		var zone:=(int(room.id.substr(1))+1)/2
		var count:=0
		for row in rows:
			if row.zone!=zone:continue
			for route in row.routes:
				if route.shaft*room.dir<=0:continue
				expect(route.depth<=room.chest.y and room.chest.y-route.depth<=10,"Depth from selected hall")
				expect(cave.stops.has(route.shaft) and (room.origin.x-route.shaft)*room.dir>=0,"Leave room to enter on foot")
				count+=1
		expect(count==1,"One route per available hall")
	for row in rows:remaining-=row.routes.size()
	expect(remaining==0,"No phantom halls")


func _locales()->void:
	var labels:=["遗迹镶片","向东  ·  103–106 m","西 20 井","第 9 天  ·  16 m  ·  破解机关","精调","取消精调",
		"需完成主线「表层勘探图谱」","需完成主线「暗河遗迹测绘」","需完成主线「深渊核心信标」","需完成主线「古械圣殿密匙」"]
	for lang in L10n.CODES:
		if lang in ["zh_CN","zh_TW"]:continue
		L10n._activate(lang)
		for label in labels:
			var translated:=L10n.t(label)
			expect(not translated.is_empty() and not translated.contains("%d") and translated!=label,lang+" · "+label+" => "+translated)
	L10n._activate("zh_CN")


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://inlay-book-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			folder=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(folder)
	L10n._activate("zh_CN")
	await _menu()
	if folder.is_empty():
		_routes("story",42)
		_routes("story",163,3)
		_routes("endless",531)
		_routes("endless",577377,18)
		_locales()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("INLAY BOOK · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
