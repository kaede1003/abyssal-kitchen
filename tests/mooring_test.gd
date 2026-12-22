extends Node
## In-engine travel test. Optional --output=/absolute/travel.akrep exports
## the two surface moves from independent, fresh, unmodified campaigns.
## With Godot --write-movie use --fixed-fps 30 and -- --film.
const Mooring=preload("res://game/art/mooring.gd")
const Camp=preload("res://game/screen/camp.gd")
const Comic=preload("res://game/screen/comic.gd")
const UI=preload("res://game/ui/ui.gd")
const Capture=preload("res://game/replay/capture.gd")

var checks:=0
var failures:=0
var tape:=Capture.new()
var film:=false
var output:=""


func check(value:bool,why:String)->void:
	checks+=1
	if value:return
	failures+=1
	push_error(why)


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	for arg in OS.get_cmdline_user_args():
		if arg=="--film":film=true
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
	if film:
		Sound.set_levels(.8,.66,.9)
		Sound.music("base")
	else:Sound.set_levels(0.,0.,0.)
	await _route("story",42,KEY_D)
	await _route("endless",13,KEY_A)
	if not output.is_empty():
		check(tape.export_to(output,"基地与远行"),tape.failed)
		if tape.failed:tape.cancel()
	if not film:
		_boundaries()
		_return_from_dive()
		_orbit()
	await Sound.shutdown()
	print("MOORING · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures!=0))


func _camp(mode:String,seed_id:int)->Camp:
	Game.new_game(mode,seed_id)
	if mode=="story":Game.go("base")
	var camp:=Camp.new()
	camp.theme=UI.make_theme()
	camp.size=UI.RECT.size
	add_child(camp)
	camp.view.set_process(false)
	return camp


func _route(mode:String,seed_id:int,key:Key)->void:
	var camp:=_camp(mode,seed_id)
	if not output.is_empty():
		check(tape.begin("base"),tape.failed)
		tape.part.title="地表自由漫游 · 随时下井" if mode=="story" else "自由航行 · 地表勘探"
	var fuel:int=Game.s.fuel
	var income:int=Game.s.credits
	if mode=="story":check(not Game.launch(),"Crash site launch blocked")
	check(camp.hud.get_node_or_null("Explore")!=null,"Explore hub present in dock")
	var start_x:float=float(Game.s.surface.player_x)
	var down:=InputEventKey.new()
	down.pressed=true
	down.keycode=key
	var up:=InputEventKey.new()
	up.pressed=false
	up.keycode=key
	for i in 120:
		if i==10:
			if not output.is_empty():tape.event("key",[down.keycode,true])
			camp._unhandled_input(down)
		if i==80:
			if not output.is_empty():tape.event("key",[up.keycode,false])
			camp._unhandled_input(up)
		camp._process(1./60.)
		camp.view._process(1./60.)
		if not output.is_empty():tape.fixed_step(camp)
		if film and i%2==1:await get_tree().process_frame
	var end_x:float=float(Game.s.surface.player_x)
	check((end_x>start_x+5.0) if key==KEY_D else (end_x<start_x-5.0),"Free-roam surface walking moves player smoothly")
	check(Game.s.site_x==roundi(end_x),"Dig-anywhere shaft coordinates track current surface position")
	check(camp.hud.visible and camp.hud.modulate.a==1.,"HUD restored")
	check(Game.s.fuel==fuel and Game.s.credits==income,"No local fuel or credit charge")
	if not output.is_empty():check(tape.seal(),tape.failed)
	camp.free()


func _boundaries()->void:
	for mode in ["story","endless"]:
		var camp:=_camp(mode,123)
		if mode=="story":Game.s.repaired=1
		var old:=Game.cave_seed()
		camp.move_to_district(1)
		check(old!=Game.cave_seed() and camp.view.transit!=null,"District switch")
		var move:Mooring=camp.view.transit
		if move:
			check(move.grounded==(mode=="story"),"District travel mode")
			camp.view._process(1.45)
			check(camp.view.scenery_seed()==old and move.opacity==(0. if mode=="story" else 1.),"Origin coast")
			camp.view._process(.1)
			check(camp.view.scenery_seed()==Game.ship_seed() and move.opacity==(0. if mode=="story" else 1.),"Camera follows only free flights")
		Game.settings.motion=false
		camp.view._process(.01)
		check(not camp.view.transit and camp.hud.visible and camp.view.camera==0.,"Disabling motion mid-trip")
		Game.settings.motion=true
		Game.s.evening=true
		camp.move_to_district(2)
		check(Game.s.world.district==1,"No district move during evening closure")
		camp.free()


func _return_from_dive()->void:
	var camp:=_camp("story",42)
	Game.s.surface.player_x=-9.0
	Game.s.site_x=-9
	camp.free()
	var site:int=Game.s.site_x
	check(site==-9 and Game.start_dive(),"Leave from chosen apron position")
	Game.finish_dive(false,1)
	check(absf(float(Game.s.surface.player_x)+9.0)<0.5,"Emerge back at apron drill spot after dive")
	check(absf(float(Game.s.surface.player_x))<=14.0,"Surface player position stays bounded to ship apron")
	Game.test_mode=false
	check(Game.start_dinner(),"Can open 19:00 restaurant directly around ship apron")
	Game.test_mode=true
	Game.finish_dinner({"served":3,"earned":30,"base":30,"tips":0,"lost":0,"yeast":0,"clue":0,"aliens":0,"market":false})


func _orbit()->void:
	# Separate launch contract: a repaired story can still reach the credits.
	Game.new_scenario("story",42)
	Game.go("base")
	Game.s.fuel=4
	Game.s.repaired=3
	Game.s.clues=3
	Game.s.boss_dead=true
	check(Game.launch() and Game.s.phase=="ending","Repaired story launches")
	var comic:=Comic.new()
	add_child(comic)
	comic.set_process(false)
	comic._process(4.67)
	check(comic.flight.altitude()>255. and comic.veil.modulate.a==0.,"Launch clears sky before fade")
	comic._process(.82)
	check(comic.veil.modulate.a==1.,"Flight captions also fade")
	comic._process(.22)
	check(Game.s.phase=="credits","Credits still reachable")
	comic.free()
	Game.finish_credits()
	check(Game.s.mode=="endless" and Game.s.phase=="space","Enters free exploration")
	check(Game.fly_to(2) and Game.advance_flight(8.) and Game.land(2),"Real orbit and landing")
	comic=Comic.new()
	add_child(comic)
	comic.set_process(false)
	check(comic.veil.modulate.a==1.,"Start under cover")
	comic._process(1.25)
	check(comic.veil.modulate.a==0. and comic.flight.altitude()>60.,"Visible arrival hover")
	comic._next()
	check(not comic.veil.visible and comic.stage=="summary","Skip landing leaves report readable")
	comic._next()
	check(Game.s.phase=="base","New surface")
	comic.free()
