extends Control
## Choose a service from the live dinner scene, reopen it and check the bill.
const UI = preload("res://game/ui/ui.gd")
const Dinner = preload("res://game/food/dinner.gd")
const Shift = preload("res://game/food/shift.gd")
var screen:Dinner
var checks:=0
var failures:=0
var shots:=""


func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		push_error(why)
		failures+=1


func _key(key:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=key
	e.pressed=true
	get_viewport().push_input(e,true)


func _click(button:Button)->void:
	var point:=button.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	get_viewport().push_input(motion,true)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=point
		e.global_position=point
		e.pressed=pressed
		get_viewport().push_input(e,true)


func _snap(name_:String)->void:
	if shots.is_empty():return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots.path_join(name_+".png"))


func _open()->void:
	if is_instance_valid(screen):screen.free()
	screen=Dinner.new()
	screen.theme=UI.make_theme()
	add_child(screen)
	screen.set_process(false)


func _start(yeast:int,storm:=false)->void:
	Game.new_game("story")
	Game.go("base")
	Game.s.shop.cook=1
	Game.s.shop.guard=1
	if storm:
		Game.s.climate=Shift.Weather.ICE
		Game.s.protected_sky=false
	Game.give("yeast",yeast)
	check(Game.start_dive() and Game.carry("cap",9)==9,"Morning ingredients")
	Game.finish_dive(false,8)
	Game.start_dinner()
	_open()


func _reload()->void:
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Dinner ledger round-trip")
	_open()


func _layout()->void:
	var signboard:=screen.signboard
	var bounds:=signboard.get_global_rect()
	check(UI.RECT.encloses(bounds),"Centered sign inside the viewport")
	check(not screen.title_back.get_global_rect().intersects(bounds),"Clear of guests and offers")
	check(not screen.cash_back.get_global_rect().intersects(bounds),"Clear of credits and journal")
	var guests:=screen.layer.get_node_or_null("Guestbook") as Control
	if guests:
		check(not bounds.intersects(guests.get_global_rect()),"Guestbook has its own clear hit area")
	for node in signboard.get_children():
		if node is Label:
			var width:=UI.FONT.get_string_size(node.text,0,-1,node.get_theme_font_size("font_size")).x
			check(width<=node.size.x+1 and bounds.encloses(node.get_global_rect()),"Label fits: "+node.text)
			check("Q / E" not in node.text,"No persistent instructions")


func _blocked()->void:
	_start(0)
	_key(KEY_1)
	_key(KEY_E)
	check(screen.signboard.choice=="chef","Cycle to chef")
	check(screen.open.button.disabled and "星酵" in screen.style_warning.text,"Insufficient yeast")
	check("Q / E" in screen.signboard.buttons.rush.tooltip_text,"Keyboard hint on hover")
	_key(KEY_ENTER)
	check(screen.stage=="prep" and Game.count("yeast")==0,"Cannot bypass with Enter")
	_layout()
	_key(KEY_Q)
	check(screen.signboard.choice=="normal" and not screen.open.button.disabled,"Free fallback")
	_key(KEY_ENTER)
	check(screen.stage=="service" and Game.count("yeast")==0,"Free opening")
	_start(4,true)
	_key(KEY_Q)
	check(screen.signboard.choice=="rush" and screen.open.button.disabled,"No extra seats in a storm")
	check("防护" in screen.style_warning.text and screen.count.text=="0 / 3","Emergency queue unchanged")
	await _snap("storm")
	_start(4)
	_key(KEY_6)
	_key(KEY_E)
	check(screen.open.button.disabled and "主菜" in screen.style_warning.text,"Bread-only restriction")
	_key(KEY_1)
	check(not screen.open.button.disabled and not screen.style_warning.visible,"Select a main course")
	Game.settings.hints=false
	screen._process(.02)
	check(screen.signboard.buttons.chef.tooltip_text.is_empty(),"Follow hint setting")
	Game.settings.hints=true
	screen._process(.02)
	check(not screen.signboard.buttons.chef.tooltip_text.is_empty(),"Restore hints")


func _play(id:String)->void:
	_start(5)
	_key(KEY_1)
	var bookings:int=screen.shift.guest_total()
	var initial:int=Game.s.credits
	_click(screen.signboard.buttons[id])
	var fee:int=Shift.Style.COST[id]
	var count:int=bookings+(Shift.Style.EXTRA_GUESTS if id=="rush" else 0)
	check(screen.signboard.choice==id and Game.count("yeast")==5,"Preview at no cost")
	check(screen.signboard.cost.text=="−%d"%fee,"Expense preview")
	check(screen.count.text=="0 / %d"%count,"Live reservation count")
	check(not screen.open.button.disabled,"Can open")
	_reload()
	_layout()
	check(screen.signboard.choice==id and Game.count("yeast")==5,"Retain unlocked menu before opening")
	await _snap(id)
	_key(KEY_ENTER)
	check(screen.stage=="service" and not is_instance_valid(screen.signboard),"Full service area restored")
	check(Game.count("yeast")==5-fee and screen.shift.d.queue.size()==count,"One real charge at opening")
	_reload()
	check(Game.count("yeast")==5-fee and screen.shift.d.queue.size()==count,"No second charge after reload")
	_key(KEY_E)
	check(screen.shift.style_id()==id,"Service style is locked after opening")
	for i in 800:
		if screen.stage=="report":break
		screen._choose()
		screen._process(.15)
	check(screen.stage=="report","Reach receipt")
	if screen.stage!="report":return
	_layout()
	var r:Dictionary=screen.shift.d.report
	var income:=int(r.get("style_bonus",0) if id=="chef" else r.get("style_sales",0))
	check(income>0 and screen.signboard.payout.text.ends_with("+%d"%income),"Actual "+id+" itemisation")
	check(screen.signboard.cost.text=="消耗 %d"%fee,"Expense itemisation")
	check(Game.s.credits==initial+r.earned and Game.count("yeast")==5-fee+r.yeast,"Gross and net match")
	check(r.yeast>0 and screen.signboard.detail.text=="酿得 %d"%r.yeast,"Brewed yeast shown separately")
	if id=="rush":check("%d 位"%r.style_extra in screen.signboard.payout.text,"Count only paid extra covers")
	await _snap(id+"-receipt")
	_reload()
	check(screen.signboard.payout.text.ends_with("+%d"%income) and Game.s.credits==initial+r.earned,"Receipt is read-only after restore")


func _ready()->void:
	Game.test_mode=true
	Game.settings.hints=true
	Game.settings.motion=false
	Game.settings.autopause=false
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://style-ui-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):shots=arg.trim_prefix("--shots=")
	await _blocked()
	await _play("chef")
	await _play("rush")
	Game.new_scenario("story",42)
	Game.go("base")
	Game.start_dinner()
	_open()
	_key(KEY_E)
	check(not screen.signboard and screen.shift.style_id()=="normal","Legacy basin intact")
	screen.free()
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("SERVICE SIGN · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
