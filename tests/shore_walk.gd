extends "res://tests/hearth_fight.gd"
## Supplemental reel. Gear fixture as in hearth_fight. Capture every
## round and use normal recall and restaurant controls to collect the letter.
const Camp=preload("res://game/screen/camp.gd")
const Meals=preload("res://game/core/shore_suppers.gd")


func send(node,code:Key)->void:
	var key:=InputEventKey.new()
	key.keycode=code
	key.pressed=true
	node._unhandled_input(key)


func _walk()->void:
	if not _begin():return
	film.mark("ignite")
	await _fight()
	if errors:return
	await film.hold(1.2)
	press(KEY_R)
	await film.hold(.45)
	press(KEY_ENTER)
	for i in 100:
		d._physics_process(STEP)
		if Game.s.phase=="base":break
		if i%5==0:await film.sample(2,true)
	d.free()
	check(Game.s.phase=="base" and Game.local_food_count("cap")>=2,"Landed with dinner")
	if errors:return
	film.mark("haul")
	var arrive=film.mount(Camp)
	await film.hold(1.7)
	arrive.free()
	check(Game.start_dinner(),"Evening")
	film.mark("menu soup")
	var room=film.mount(preload("res://game/food/dinner.gd"))
	send(room,KEY_1)
	await film.hold(1.7)
	send(room,KEY_ENTER)
	film.mark("service")
	for i in 900:
		send(room,KEY_SPACE)
		room._process(.1)
		await film.sample()
		if room.shift.d.stage=="report":break
	check(room.shift.d.stage=="report" and room.shift.d.report.get("local_dishes",{}).get("soup",0)>0,"Delivered soup")
	room._process(.25) # The report ignores the key that served the final order.
	film.mark("bill")
	await film.hold(1.6)
	send(room,KEY_ENTER)
	room.free()
	check(Game.s.phase=="base" and Meals.chapter(Game.s.world)==1,"Letter waiting")
	if errors:return
	var dock=film.mount(Camp)
	dock.view._process(3.1)
	await film.hold(1.25)
	send(dock,KEY_M)
	film.mark("letter")
	await film.hold(1.6)
	send(dock.overlay,KEY_LEFT)
	await film.hold(4.2)
	dock.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://shore-walk-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	if film.open(self):
		await _walk()
		check(await film.close(),"Save film "+film.error)
	else:check(false,film.error)
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("SHORE WALK · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
