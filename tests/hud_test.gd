extends Node
## Click the live controls using native-resolution mouse events. Run at each
## desktop resolution so stretch, clipping, and hit shapes share a transform.
const Dive = preload("res://game/world/expedition.gd")
const DT := 1.0 / 60.0
var d
var failures := 0
var tests := 0
var prior := Vector2.ZERO


func check(ok: bool, message: String) -> void:
	tests += 1
	if not ok:
		failures += 1
		push_error(message)


func _ready() -> void:
	Game.test_mode = true
	Game.settings.motion = false
	Game.settings.hints = true
	Sound.set_levels(0, 0, 0)
	Game.new_scenario("story", 43)
	Game.go("base")
	Game.start_dive()
	d = Dive.new()
	d.size = Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	await get_tree().process_frame
	_regions()
	_encounter()
	_interact()
	_navigation()
	await get_tree().process_frame
	d.free()
	await Sound.shutdown()
	print("HUD ", get_window().size, " · ", tests, " checks | ", failures, " failed")
	get_tree().quit(1 if failures else 0)


func _move(p: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	p = (get_viewport().get_screen_transform() * p).round()
	motion.position = p
	motion.global_position = p
	motion.relative = p - prior
	prior = p
	get_viewport().push_input(motion, false)


func _button(p: Vector2, down: bool) -> void:
	var button := InputEventMouseButton.new()
	p = (get_viewport().get_screen_transform() * p).round()
	button.button_index = MOUSE_BUTTON_LEFT
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	button.pressed = down
	button.position = p
	button.global_position = p
	get_viewport().push_input(button, false)


func _center(id: String) -> Vector2:
	var b: Control = d.hud._regions[id]
	if b is Dive.Hud.RoundTarget:
		return b.position + Vector2.ONE * b.radius
	return b.get_rect().get_center()


func _click(id: String) -> void:
	var point := _center(id)
	_move(point)
	_button(point, true)
	_button(point, false)


func _regions() -> void:
	var regions: Dictionary = d.hud._regions
	check(regions.size() == 17, "Both displays, five tools, navigation, ammo, avatar, rope and boss remain addressable")
	check(not regions.magazine.visible, "The blade has no reload button")
	var primary:String=Game.s.weapon
	Game.s.gear.scatter=1
	Game.s.weapon="scatter"
	Game.s.magazines.scatter.loaded=2
	d.hud.tick(.3)
	check(regions.magazine.visible and regions.magazine.tooltip_text.contains("霰弹"), "Ammo counter with refill hint")
	_click("magazine")
	check(Game.s.magazines.scatter.wait>0 and not d._left_held, "Pressing counter reloads without drilling")
	for id in regions:
		var area: Control = regions[id]
		check(not area.tooltip_text.is_empty(), "Hover detail present for " + id)
		check(Rect2(0,0,1440,810).encloses(area.get_rect()), "Target is fully on screen: " + id)
		if area is Button:
			check(area.text.is_empty(), "No persistent input legend on " + id)
		if area is Dive.Hud.RoundTarget:
			check(area._has_point(_center(id) - area.position), "Active center of " + id)
			check(not area._has_point(Vector2(1,1)), "The corners of " + id + " do not steal world input")
	Game.s.weapon=primary
	Game.s.gear.erase("scatter")
	Game.s.magazines=Game.Arsenal.Magazines.fresh()
	Game.settings.hints = false
	d.hud.tick(0.3)
	for id in regions:
		check(regions[id].tooltip_text.is_empty(), "Hints preference clears " + id)
	Game.settings.hints = true
	d.hud.tick(0.3)
	check(regions.pack.tooltip_text.contains("B") and not regions.pack.tooltip_text.contains("Tab"), "B belongs to the pack")
	check(regions.map.tooltip_text.contains("Tab") and regions.minimap.tooltip_text.contains("Tab"), "Both map actions advertise Tab")
	check(regions.position.tooltip_text.contains("Tab") and regions.map.tooltip_text.contains("M"), "Both survey keys are discoverable")
	check(d.hud.SHORTCUTS==["J","Q","1","2","3"],"Belt badges match real controls")
	check(regions.drill.tooltip_text.contains("×%.2f"%Game.attr("drill")),"Current drilling multiplier on hover")
	for i in d.hud.TOOLS.size():
		var id:String=d.hud.TOOLS[i]
		var control:Dive.Hud.RoundTarget=regions[id]
		check(control.tooltip_text.contains(d.hud.SHORTCUTS[i]),"Hover identifies the shortcut for "+id)
		check(control._has_point(Vector2(58,58)) and control._has_point(Vector2(6,10)),"Key and count stay inside "+id+" hit area")
		var detail=control._make_custom_tooltip(control.tooltip_text)
		check(detail is Label and detail.text==L10n.t(control.tooltip_text),"Localised hover for "+id)
		if detail:detail.free()
		_move(_center(id)+Vector2(20,20))
		check(d.hud._active==id,"Visible key belongs to the correct belt slot "+id)
	_move(Vector2(440,100))


func _interact() -> void:
	var w: String = Game.s.weapon
	_click("weapon")
	check(Game.s.weapon != w and d.hud._hand == "weapon", "Clicking the hand swaps the actual weapon")
	var p := _center("drill")
	_move(p)
	_button(p, true)
	check(d.hud.drill_held(), "Held drill button is polled by the simulation")
	check(not d._controls().mine.is_zero_approx(), "Held tool drives the actual drill")
	_button(p, false)
	check(not d.hud.drill_held() and d.hud._hand == "drill", "Releasing the tool stops digging")
	check(not d._left_held and not d._right_held, "Toolbar click cannot leak to the world")
	d.hp = 25
	var med := int(Game.s.consumables.med)
	_click("med")
	check(d.hp > 25 and int(Game.s.consumables.med) == med - 1, "Click consumes one medical pack")
	for i in 50:
		d.advance(DT)
	d.oxygen = 30
	var tank := int(Game.s.consumables.air)
	_click("air")
	check(d.oxygen > 30 and int(Game.s.consumables.air) == tank - 1, "Click consumes one air bottle")
	for i in 72:
		d.advance(DT, 0, true, false, Vector2.DOWN)
	_click("rope")
	d.advance(DT)
	check(d.suspended and d.jet_fuel<1.5, "Jet icon consumes fuel")
	for i in 19:d.advance(DT)
	check(not d.suspended, "Click produces only a short thrust")
	var bombs := int(Game.s.consumables.bomb)
	_click("bomb")
	check(int(Game.s.consumables.bomb) == bombs - 1, "Click consumes one explosive")


func _navigation() -> void:
	for id in ["position","minimap","map","return","pack","medals","chef"]:
		var page := "map" if id in ["position", "minimap"] else String(id)
		_click(id)
		check(d.card == page, "Actual pointer opens " + page)
		check(d.hud._dialogs.visible and not d.hud._rail.visible, "World HUD is disabled under " + page)
		if page in ["chef", "medals", "pack"]:
			var dialog: Control = d.hud._dialogs.get_child(0)
			check(dialog is Dive.Hud.Overlay and dialog.page == page and dialog.dive == d, "Shared overlay owns " + page)
			check(is_instance_valid(dialog.panel), "Mounted real content for " + page)
		d.handle_back()
		check(d.card.is_empty() and d.hud._rail.visible, "Back restores HUD from " + page)

func _encounter()->void:
	var g:Dictionary=d.fauna.guardian
	var hud=d.hud
	var original:int=g.hp
	var slots := {}
	for id in hud.TOOLS: slots[id] = _center(id)
	d.fauna.boss_active=true
	hud.tick(DT)
	var area:Rect2=hud._regions.boss.get_rect()
	check(area.position.y>705 and area.encloses(Rect2(399,715,636,78)) and area.get_center().x==720,
		"Centered encounter meter includes portrait, health and breakable plates")
	for id in hud._regions:
		if id!="boss":check(not area.intersects(hud._regions[id].get_rect()),"Clear of "+id)
	for id in hud.TOOLS:
		check(_center(id).y<110 and _center(id)==hud._tool_at(hud.TOOLS.find(id)) and slots[id]==_center(id), "Tool and hit area stay fixed at encounter start")
	check(hud._regions.health.position.x > 1000 and hud._regions.air_stat.position.x > 1000, "Life and oxygen share the right edge")
	check(hud._regions.minimap.position.y > hud._regions.air_stat.get_rect().end.y, "Map below the vital signs")
	g.hp-=g.plates[1]
	check(is_equal_approx(hud._fraction(),float(g.hp)/original), "One full meter includes plate damage")
	g.hp=original
	d.fauna.boss_active=false
	hud.tick(DT)
	check(not hud._regions.boss.visible, "Clear the bar on retreat")
	for id in hud.TOOLS:
		check(slots[id] == _center(id), "Stable tool position on retreat: " + id)
	hud.float_text(d.actor, "击穿 70", Color.WHITE)
	hud.float_text(d.actor, "18", Color.WHITE)
	hud.float_text(d.actor, "-25", Color.WHITE)
	var count: int = hud._notes.size()
	check(count >= 3 and hud._notes[-3].size > hud._notes[-2].size, "Weak hits stand out from regular hits")
	check(hud._notes[-1].color != hud._notes[-2].color, "Incoming hits use a distinct color")
	hud.tick(1.1)
	check(hud._notes.is_empty(), "Expired hits release their space")
