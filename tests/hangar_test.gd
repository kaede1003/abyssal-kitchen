extends Node
## Test both entry points, fuel restrictions, preview isolation and real payment.
const Dock=preload("res://game/field/hangar.gd")
const Data=preload("res://game/field/records.gd")
var d
var shots:=""
var errors:=0
var checks:=0
var reduced:=false
var selected:=-1
var chosen_count:=0
var closures:=0
var navigation:=""


func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(label)


func enter(title:bool) -> void:
	d=Dock.new()
	d.setup(title)
	d.chosen.connect(func(h):selected=h;chosen_count+=1)
	d.closed.connect(func():closures+=1)
	d.navigate.connect(func(page):navigation=page)
	add_child(d)
	d.set_process(false)


func press(key:String) -> void:
	var b:Button=d._buttons[key]
	check(b.visible and not b.disabled,"Active control "+key)
	b.pressed.emit()


func keypress(key:Key) -> void:
	var e:=InputEventKey.new()
	e.keycode=key
	e.pressed=true
	d._input(e)


func capture(file:String) -> void:
	if shots.is_empty():return
	d.queue_redraw()
	d._station.queue_redraw()
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	check(image.save_png(shots.path_join(file+".png"))==OK,file)


func _ready() -> void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for value in OS.get_cmdline_user_args():
		if value.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=value.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	Game.fleet={"F01":true}
	Game.new_scenario("story",42)
	Game.go("base")
	Game.settings.motion=true
	Game.settings.hints=true
	enter(true)
	var before:=JSON.stringify(Game.s)
	check(d.selected==0 and d.at_title and not d._buttons.deploy.disabled,"Starter can be selected")
	await capture("01-launch")
	check(d._buttons.ship1.disabled,"Locked tide vessel card disabled")
	d._select(1)
	check(d.selected==0,"Locked tide vessel cannot be selected")
	keypress(KEY_RIGHT)
	check(d.selected==0,"Keyboard cycling skips locked ships")
	check(d._buttons.ship1.tooltip_text=="" and d._buttons.ship1.accessibility_name.begins_with("？？？"),"Locked ship hides attributes with no hover popup")
	check(d._ship_arts[1].material==d._sil_mat,"Locked ship card renders grey silhouette")
	d.selected=1
	d._refresh()
	check(d._buttons.deploy.disabled and not d._buttons.fold.visible,"Unowned state disables deploy and takeoff")
	check(d._labels.name.text=="？？？" and d._labels.role.text=="" and d._labels.unlock.text=="","Locked ship reveals zero attributes")
	check(d._hull_layer.material==d._sil_mat,"Locked hull renders grey silhouette")
	d._fold()
	check(d.deployed,"Takeoff cannot trigger on locked ship")
	keypress(KEY_ENTER)
	check(selected==-1 and chosen_count==0,"Enter never bypasses a lock")
	await capture("02-locked")
	press("ship0")
	press("fold")
	d._process(.56)
	check(d.phase>0 and d.phase<1,"Authentic intermediate pose")
	await capture("03-transform")
	d._process(1.0)
	check(d.phase==0 and not d.deployed,"Retracted")
	await capture("04-flight")
	keypress(KEY_SPACE)
	d._process(1.4)
	check(d.phase==1.0,"Open again")
	press("ship0")
	press("deploy")
	check(selected==0 and chosen_count==1 and closures==0,"Title selection emits exactly one hull")
	check(before==JSON.stringify(Game.s),"Title browsing cannot mutate campaign")
	d.free()
	Game.s.climate=5
	Game.s.credits=220
	Data.hull_info(Game.s,0)
	enter(false)
	check(d._local() and d._assigned() and not d._fitted(),"Unprotected storm on assigned ship")
	check(d._buttons.buy.visible and not d._buttons.buy.disabled,"Installation offered at home")
	await capture("05-storm")
	press("trial")
	d._process(.54)
	check(d._safe() and not Game.s.protected_sky and Game.s.credits==220,"Preview has no cost")
	await capture("06-preview")
	press("climate6")
	check(not d._local() and not d._buttons.buy.visible and not d._safe(),"Cannot buy other planets' modules")
	d._install()
	check(Game.s.credits==220 and not Game.s.guards.has("6"),"Hidden control cannot purchase")
	press("home")
	press("buy")
	check(Game.s.credits==55 and Game.s.guards.has("5") and Game.s.protected_sky,"Pays the catalogue price exactly once")
	d._install()
	check(Game.s.credits==55 and not d._buttons.buy.visible,"No second charge")
	d._process(.6)
	await capture("07-fitted")
	check(d._buttons.ship4.disabled,"Locked ship4 cannot be selected")
	d._select(4)
	check(d.selected==0,"Locked ship4 selection ignored")
	d.handle_back()
	check(closures==1,"Surface can close")
	d.free()
	Game.fleet={"F01":true,"F02":true,"F03":true,"F04":true,"F05":true}
	Game.s.fuel=12
	enter(false)
	press("ship3")
	d._accept()
	check(d._buttons.deploy.disabled and Game.s.hull==0 and Game.s.fuel==12,"No silent fuel loss on smaller tank")
	await capture("08-over-capacity")
	press("ship4")
	press("deploy")
	check(Game.s.hull==4 and d._assigned() and int(Game.s.base_seats)==4,"Switch updates active ship and cabin")
	d._clock=1.5
	await capture("09-polar")
	Game.s.fuel=6
	for i in range(5):
		press("ship%d"%i)
		press("climate%d"%int(Data.db().ships[i].guard))
		d._process(.3)
		await capture("10-F0%d"%(i+1))
		for key in ["power","cost","unlock"]:
			var l:Label=d._labels[key]
			check(l.get_line_count()<=l.get_visible_line_count(),"No clipped "+str(key)+" for hull "+str(i))
	Game.settings.motion=false
	press("fold")
	check(d.phase==0,"Motion preference respected")
	keypress(KEY_LEFT)
	check(d.selected==3,"Keyboard can cycle through hulls")
	d.handle_back()
	d.free()
	Game.settings.hints=false
	Game.s.climate=7
	Game.s.credits=0
	Data.hull_info(Game.s,0)
	enter(false)
	check(d._buttons.buy.visible and d._buttons.buy.disabled,"Insufficient credits")
	for b in d._buttons.values():check(b.tooltip_text=="","Tooltip preference")
	await capture("11-low-credit")
	d.free()
	await Sound.shutdown()
	print("HANGAR · ",checks," checks | ",errors," failed")
	get_tree().quit(1 if errors else 0)
