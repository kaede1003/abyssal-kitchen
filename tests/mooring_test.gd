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
		tape.part.title="主厨出勤 · 飞船留守" if mode=="story" else "自由航行 · 起飞与降落"
	var fuel:int=Game.s.fuel
	var income:int=Game.s.credits
	if mode=="story":check(not Game.launch(),"Crash site launch blocked")
	var story:=mode=="story"
	var ticks:=672 if story else 252
	if story:
		check(not camp.can_shift_shaft(),"Story mode keeps default shaft fixed")
		check(camp.hud.get_node_or_null("Explore")!=null,"Explore hub present in dock")
	var first:float=camp.view.worker_x()
	var last:=first
	var event:=InputEventKey.new()
	event.pressed=true
	var click:Dictionary={36:key}
	for i in ticks:
		if click.has(i):
			event.keycode=click[i]
			if not output.is_empty():tape.event("key",[event.keycode])
			camp._unhandled_input(event)
			if i==36:
				check(Game.s.site_x==(0 if story else -10),"Story ignores shaft switch, endless relocates")
		camp.view._process(1./60.)
		if not output.is_empty():tape.fixed_step(camp)
		var shot:Mooring=camp.view.transit
		if story:
			var now:float=camp.view.worker_x()
			check(camp.view.camera==0. and camp.view.scenery_seed()==seed_id,"Stationary camera and horizon")
			check(absf(now-last)<4.,"Continuous travel")
			last=now
			check(shot==null and now==first and Game.s.site_x==0,"Story stays at fixed default shaft")
		elif i>=36 and i<215:
			if not shot:
				check(false,"Missing move on frame "+str(i))
				break
			check(not shot.grounded,"Free flight")
			if shot.time<1.5 and shot.opacity>0.:check(shot.lift>245.,"Entire vessel leaves before fade")
			if shot.time>1.40 and shot.time<1.65:check(shot.opacity==1. and not camp.hud.visible,"Blackout covers HUD")
			if shot.time>1.66 and shot.time<2.01:check(shot.lift>50. and shot.lift<57.,"Stable hover")
			if shot.time>2.50:check(shot.lift==0.,"Gear touches down")
		if film and i%2==1:await get_tree().process_frame
	check(camp.hud.visible and camp.hud.modulate.a==1.,"HUD restored")
	check(not camp.view.transit and camp.view.camera==Game.ship_x()*20.,"Arrived at selected shaft")
	check(Game.s.fuel==fuel and Game.s.credits==income,"No local fuel or credit charge")
	if not output.is_empty():check(tape.seal(),tape.failed)
	camp.free()


func _boundaries()->void:
	for mode in ["story","endless"]:
		var camp:=_camp(mode,123)
		camp._drive(1)
		camp._drive(1)
		camp.view._process(1.5)
		camp._drive(1)
		camp.view._process(1.5)
		if mode=="story":
			check(Game.s.site_x==0 and camp.view.worker_site==0 and camp.view.camera==0.,"Story ignores manual _drive")
		else:
			check(Game.s.site_x==40 and camp.view.worker_site==20 and camp.view.camera==400.,"Consecutive inputs coalesce before handover")
		camp.view._process(3.)
		if mode=="endless":
			check(not camp.view.transit and camp.view.worker_site==40 and camp.view.camera==800.,"Queued destination arrives")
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
		camp._drive(-1)
		if mode=="story":
			check(not camp.view.transit and camp.view.worker_site==0 and camp.view.camera==0.,"Story stays fixed in reduced motion")
		else:
			check(not camp.view.transit and camp.view.worker_site==-10 and camp.view.camera==-200.,"Reduced motion")
		Game.settings.motion=true
		Game.s.evening=true
		camp._drive(1)
		camp.move_to_district(2)
		check(Game.s.site_x==(0 if mode=="story" else -10) and Game.s.world.district==1,"No move during service")
		camp.free()


func _return_from_dive()->void:
	var camp:=_camp("story",42)
	camp._berth(10)
	camp.view._process(3.)
	camp.free()
	var site:int=Game.s.site_x
	check(site==10 and Game.start_dive(),"Leave from chosen well")
	Game.finish_dive(false,1)
	var receipt:=Camp.new()
	receipt.theme=UI.make_theme()
	receipt.size=UI.RECT.size
	add_child(receipt)
	receipt.view.set_process(false)
	receipt.view._process(1.)
	check(receipt.view.worker_site==10 and receipt.view.transit.time==0.,"Await debrief")
	receipt.close_modal()
	receipt.view._process(3.)
	check(receipt.view.worker_site==0 and receipt.view.camera==0. and Game.s.site_x==site,"Walk back without changing the selected well")
	receipt.free()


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
