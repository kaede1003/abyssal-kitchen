extends Node
## godot --headless --audio-driver Dummy res://tests/rare_meal_test.tscn
const Dinner = preload("res://game/food/dinner.gd")
const Shift = preload("res://game/food/shift.gd")
const UI = preload("res://game/ui/ui.gd")
var screen: Dinner
var checks := 0
var errors := 0
var shots := ""


func check(ok: bool, detail: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error("Deep menu / "+detail)


func _mount() -> void:
	screen=Dinner.new()
	screen.theme=UI.make_theme()
	add_child(screen)
	screen.set_process(false)


func _open(dish:String,stock:int,hull:=0) -> void:
	Game.new_game("story",42)
	Game.s.phase="dinner"
	Game.s.credits=0
	Game.s.hull=hull
	Game.s.shop.stove=2
	Game.s.protected_sky=true
	Game.s.stock={"eel":2,"cap":2} if dish=="rice" else {"eel":2,"spice":2,"meat":2}
	Game.s.stock[Shift.SPECIALTIES[dish].item]=stock
	Game.s.field_stock={"P031":1}
	Game.s.dinner={}
	_mount()


func _photo(label:String) -> void:
	if shots.is_empty():return
	await get_tree().process_frame
	screen.room.queue_redraw()
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(label+".png"))==OK,"Photo "+label)


func _resume() -> void:
	screen.free()
	Game.s=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	check(Game.storage._valid(Game.s),"Valid save")
	_mount()


func _finish(serve:=true) -> void:
	for i in 500:
		if screen.stage=="report":break
		if serve:screen.shift.choose()
		screen._process(.2)
	check(screen.stage=="report","Night concludes")


func _test(dish: String,hull: int) -> void:
	_open(dish,1,hull)
	var extra: Dictionary = Shift.SPECIALTIES[dish]
	var item: String = extra.item
	var entry := screen.menu[Shift.DISHES.find(dish)]
	var named := "月白蚌釜饭" if dish=="rice" else "焰心果盛宴"
	var source := "西 36 格" if dish=="rice" else "西 85 格"
	var basic := 60 if dish=="rice" else 100
	var value := 100 if dish=="rice" else 175
	if hull==1:
		basic=68 if dish=="rice" else 113
		value=113 if dish=="rice" else 196
	check(screen.shift.d.special==dish and entry.nameplate.text==named, "Named specialty on menu")
	check(source in entry.button.tooltip_text and Game.item_name(item) in entry.button.tooltip_text,"Ingredient source on hover")
	check(entry.price.text==str(value) and entry.quantity.text=="1份","Sale value and limited number")
	if hull==0:await _photo(dish+"-prep")
	screen._begin()
	for i in 34:screen._process(.1)
	check(screen.cards[0].meal.text==named and screen.cards[1].meal.text==Game.item_name(dish),"First claim only")
	check(Game.count(item)==1,"No charge on arrival")
	if hull==0:await _photo(dish+"-orders")
	# The second guest cannot consume the first guest's reservation.
	screen._choose(1)
	check(Game.count(item)==1,"Out-of-order tickets respect claims")
	screen._choose(0)
	for i in 110:
		screen._process(.1)
		if screen.shift.d.slots[0].get("state")=="fly":break
	check(screen.shift.d.slots[0].get("state")=="fly" and Game.count(item)==0,"One charge in the kitchen")
	_resume()
	_finish()
	var r:Dictionary=screen.shift.d.report
	check(r.served==r.total and r.dishes.get(dish)==2,"Both base portions served")
	check(r.specialties.get(dish)==1 and r.rare_sales==value-basic,"Premium revenue exactly once")
	check(r.bonus_dishes==1 and r.bonus_sales==24,"Garnish accounting independent")
	check(r.base==basic+value+24+(r.total-2)*4,"Receipt counts specialty once")
	check(Game.s.credits==r.earned and r.earned==r.base+r.tips,"Meal, tip and balance agree")
	check(screen.bonus_line and named in screen.bonus_line.tooltip_text,"Receipt itemization")
	if hull==0:await _photo(dish+"-receipt")
	var end_cash:=int(Game.s.credits)
	_resume()
	check(Game.s.credits==end_cash and Game.count(item)==0,"Reopening receipt is idempotent")
	screen.free()


func _fallback(dish:String) -> void:
	var item:String=Shift.SPECIALTIES[dish].item
	_open(dish,0)
	check(screen.menu[Shift.DISHES.find(dish)].nameplate.text==Game.item_name(dish),"Base recipe still available")
	screen._begin()
	_finish()
	var r:Dictionary=screen.shift.d.report
	check(not r.has("rare_sales") and r.dishes[dish]==2,"No premiums without rare supplies")
	screen.free()
	_open(dish,1)
	screen._select(5)
	screen._begin()
	_finish()
	check(Game.count(item)==1 and Game.count("P031")==1 and Game.count("eel")==2,"Bread reserves meals and snacks")
	screen.free()
	_open(dish,1)
	screen._begin()
	_finish(false)
	check(Game.count(item)==1 and Game.count("eel")==2,"Late guests never spend ingredients")
	screen.free()
	_open(dish,1)
	screen._begin()
	for i in 35:screen._process(.1)
	screen.shift.d.slots[0].wait=.01
	screen._process(.1)
	screen._choose(1)
	check(Game.count(item)==0 and screen.shift.d.slots[1].ingredient==item,"A lost guest releases the claim")
	screen.free()


func _ready() -> void:
	Game.test_mode=true
	Game.settings.hints=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):shots=arg.trim_prefix("--shots=")
	if not shots.is_empty():
		if DisplayServer.get_name()=="headless" or not shots.is_absolute_path() or DirAccess.make_dir_recursive_absolute(shots)!=OK:
			get_tree().quit(1)
			return
		get_window().size=Vector2i(1440,810)
		await get_tree().process_frame
	for dish in ["rice","feast"]:
		for hull in 2:
			await _test(dish,hull)
		_fallback(dish)
	print("Rare meals • %d checks • %d errors"%[checks,errors])
	await Sound.shutdown()
	get_tree().quit(1 if errors else 0)
