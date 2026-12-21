extends Node
## Tab must give bearings without exposing uncharted rooms or altering the run.
const Dive = preload("res://game/world/expedition.gd")
const Journal = preload("res://game/world/dive_journal.gd")
const Inlays = preload("res://game/core/inlays.gd")
const UI = preload("res://game/ui/ui.gd")
var shots := ""
var checks := 0
var failed := 0


func check(value: bool, note: String) -> void:
	checks += 1
	if value: return
	failed += 1
	push_error(note)


func _capture(tag: String) -> void:
	if shots.is_empty(): return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(tag+".png")) == OK,"Screenshot")


func _course(d, mode: String) -> void:
	var before: PackedByteArray = d.seen.duplicate()
	var strip: Journal.Strata = d.hud.find_child("InlayTrail",true,false)
	if mode == "legacy":
		check(strip==null,"No new legend controls on legacy charts")
		return
	var map: Journal.Scanner = d.hud.find_child("Chart",true,false)
	var paper: Journal.InlayNote = d.hud.find_child("InlayHint",true,false)
	var flip: Button = d.hud.find_child("MapLegend",true,false)
	var zones: Array = Journal.Habitat.layers(Game.cave_seed()).zones
	check(strip.zones == zones and zones.size()==16,"Ribbon uses local layer order")
	var local := strip.focus_zone()
	check(local==Journal.Habitat.zone_at(d.tile_at(d.actor).x,d.depth,Game.cave_seed(),Game.s.climate),"Local selection")
	check(not strip.routes.is_empty() and map._tiles.size()==d.seen.count(1),"No inferred tiles")
	var pins := map.pins.duplicate(true)
	var state: Dictionary = Game.s.duplicate(true)
	var move := InputEventMouseMotion.new()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	for i in zones.size():
		move.position = Vector2(strip.size.x*(i+.5)/zones.size(),32)
		strip._gui_input(move)
		var z: int = zones[i]
		check(strip.focus_zone()==z and not strip._get_tooltip(move.position).is_empty(),"Preview layer %d"%i)
		if strip.routes.has(z):
			var route: Dictionary = strip.routes[z]
			check(route.high-route.low==3 and route.near%5==0,"Only coarse bearings")
			check(not route.has("chest") and not route.has("x"),"No coffer or exact abscissa")
		if i==zones.size()-1:
			click.position=move.position
			strip._gui_input(click)
	strip.mouse_exited.emit()
	check(strip.focus_zone()==zones.back(),"Pin survives pointer exit")
	flip.pressed.emit()
	check(not paper.visible and not strip.visible,"Original legend remains reachable")
	flip.pressed.emit()
	check(paper.visible and strip.visible,"Restore selected layer")
	Game.settings.hints=false
	check(paper._get_tooltip(Vector2.ZERO)=="" and strip._get_tooltip(click.position)=="","Respect hidden hints")
	Game.settings.hints=true
	strip._gui_input(click)
	strip.mouse_exited.emit()
	check(strip.focus_zone()==local,"Clear a pin to follow the player again")
	check(map.pins==pins and before==d.seen and state==Game.s,"Browsing cannot alter fog, pins or gameplay")
	for pin in map.pins: check(map._tiles.has(pin.p),"No map pins outside the explored area")
	if mode!="story": return
	await _capture("chart")
	var han := RegEx.create_from_string("[一-龥]")
	for code in L10n.CODES:
		L10n._activate(code)
		for label in [paper._get_tooltip(Vector2.ZERO),L10n.t("向东约 20 格"),L10n.t("图例"),L10n.t("地层镶片")]:
			if code not in ["zh_CN","zh_TW","ja"]:check(not han.search(label),code+" "+label)
		for zone in zones:
			for label in [Inlays.enhanced(zone),Inlays.condition(Game.s,zone)]:
				var value:=L10n.t(label)
				if code not in ["zh_CN","zh_TW","ja"]:check(not han.search(value),code+" "+value)
				var width:=239 if label==Inlays.condition(Game.s,zone) else 219
				var px:=L10n.fit(UI.FONT,value,width,18)
				check(UI.FONT.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width,code+" width "+value)
		if code=="en":
			await _capture("chart-en")
			strip._gui_input(move)
			await _capture("preview-en")
	L10n._activate("zh_CN")
	strip.mouse_exited.emit()
	# The HUD is rebuilt at Tab open. Verify both in-flight states without
	# simulating a completion or crediting an item to an actual player.
	d.show_card("")
	Game.s.world[Inlays.CARRY] = {str(local):{}}
	Game.s.world.atlas[Inlays.LEDGER] = {"16":{}}
	d.show_card("map")
	strip=d.hud.find_child("InlayTrail",true,false)
	check(strip.marks[local]==1 and strip.marks[16]==2,"Distinct carried and banked states")
	paper=d.hud.find_child("InlayHint",true,false)
	check(paper.bonus(16)==Inlays.BONUS[16],"Normal inlay value")
	Game.s.world.atlas.tuned_inlay=16
	check(paper.bonus(16)==Inlays.enhanced(16),"Show the tuned attribute")
	Game.s.world.atlas.erase("tuned_inlay")
	Game.s.world.erase(Inlays.CARRY)
	Game.s.world.atlas.erase(Inlays.LEDGER)


func _ready() -> void:
	Game.test_mode=true
	Game.settings.motion=false
	Game.settings.hints=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	L10n._activate("zh_CN")
	for mode in ["story","endless","legacy"]:
		if mode=="legacy":Game.new_scenario("story",42)
		else:Game.new_game(mode,42 if mode=="story" else 71)
		Game.go("base")
		check(Game.start_dive(),"Start dive")
		var d:=Dive.new()
		d.size=UI.RECT.size
		d.theme=UI.make_theme()
		add_child(d)
		d.set_physics_process(false)
		for j in 200:d.advance(1./60.,0,true,false,Vector2.DOWN)
		d.show_card("map")
		await _course(d,mode)
		d.free()
	await Sound.shutdown()
	print("INLAY MAP · %d checks | %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))
