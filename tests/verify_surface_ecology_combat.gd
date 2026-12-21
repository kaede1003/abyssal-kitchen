extends Node
## Verifies Terraria-inspired surface ecology, 10 HD creature species, 8 HD NPC
## designs + 14 roaming surface characters, automatic Combat HUD transition
## outside the ship safe zone, and full surface weapon/supply combat.

const UI = preload("res://game/ui/ui.gd")
const Camp = preload("res://game/screen/camp.gd")
const Surface = preload("res://game/art/surface.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")

var checks := 0
var failures := 0
var shot_dir := ""


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		return
	failures += 1
	push_error("FAIL: " + msg)


func _snap(filename: String) -> void:
	if shot_dir.is_empty():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(shot_dir.path_join(filename))


func _ready() -> void:
	Game.test_mode = true
	Game.settings.motion = true
	Sound.set_levels(0.0, 0.0, 0.0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shot_dir = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shot_dir)

	await _verify_all()
	await Sound.shutdown()
	print("VERIFY_SURFACE_ECOLOGY_COMBAT · %d checks | %d failed" % [checks, failures])
	get_tree().quit(int(failures != 0))


func _verify_all() -> void:
	# 1. Verify all 36 hand-painted surface sprites (creatures + NPCs + flora + props + hazards)
	for k in Surface.WILDLIFE_TEX:
		var tex: Texture2D = Surface.WILDLIFE_TEX[k][0]
		check(tex != null and tex.get_width() > 32, "Wildlife HD sprite loaded: " + k)
	for k in Surface.NPC_TEX:
		var tex: Texture2D = Surface.NPC_TEX[k][0]
		check(tex != null and tex.get_width() > 32, "NPC HD sprite loaded: " + k)
	for k in Surface.PROP_TEX:
		var tex: Texture2D = Surface.PROP_TEX[k][0]
		check(tex != null and tex.get_width() > 32, "Prop HD sprite loaded: " + k)
	check(Surface.FLORA_TEX.has("wind_tree"), "Windswept Cedar breakable flora registered")

	# 2. Verify Terraria-style worldgen layout
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.credits = 600
	Game.s.consumables.med = 3
	Game.s.consumables.bomb = 3
	Game.s.shop.hangar = 1
	Game.give("stone", 10)
	Game.give("ore", 10)
	Game.give("chip", 2)
	Game.craft_rover()

	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var layout := SurfaceWorld.build_layout(Game.cave_seed(), SurfaceWorld.limit(Game.s))
	check(layout.get("pools", []).size() >= 2, "Oasis shallow spore ponds generated")
	check(layout.residents.size() == 4, "4 named residents generated")
	check(layout.get("strollers", []).size() == 10, "10 lively roaming strollers generated")
	check(layout.wildlife.size() >= 16, "Rich multi-niche wildlife community generated (%d)" % layout.wildlife.size())
	check(layout.flora.size() >= 90, "Rich multi-layer Terraria flora generated (%d)" % layout.flora.size())
	var rare_found := false
	for w in layout.wildlife:
		if bool(w.get("rare", false)):
			rare_found = true
		if bool(w.get("hostile", false)):
			check(absf(float(w.home)) > SurfaceWorld.SHIP_OPEN_DIST + 2.0, "Hostile %s stays outside ship safe zone" % str(w.id))
	check(rare_found, "Rare Golden Relic Scarab critter present")

	var camp := Camp.new()
	camp.theme = UI.make_theme()
	camp.size = UI.RECT.size
	add_child(camp)

	# 3. Safe zone (x = 0) -> Peaceful Camp HUD, NO Combat HUD
	surf.player_x = 0.0
	camp.view.cam_x = 0.0
	camp.view.camera = 0.0
	camp.view.t = 2.6
	camp.step_surface(0, 0.05)
	check(camp.hud.find_child("Workshop", true, false) != null, "Camp HUD shown inside ship safe zone")
	check(camp.hud.find_child("CombatWeapon", true, false) == null, "Combat HUD hidden inside ship safe zone")
	await _snap("01_apron_lively_npcs.png")

	# 4. Walk into Spore Oasis (x = -33) -> Combat HUD automatically appears!
	surf.player_x = -33.0
	var rover := SurfaceWorld.ensure_rover(Game.s)
	rover.x = -38.5
	rover.mounted = false
	camp.view.cam_x = -33.0
	camp.view.camera = -33.0 * 16.0
	camp.view.t = 4.2
	camp.step_surface(0, 0.05)
	check(camp.hud.find_child("CombatWeapon", true, false) != null, "Combat HUD automatically shown outside ship safe zone")
	check(camp.hud.find_child("CombatVitals", true, false) != null, "Combat vitals HP bar shown outside ship safe zone")
	check(camp.hud.find_child("Workshop", true, false) == null, "Camp dock replaced by Combat HUD outside safe zone")
	await _snap("02_oasis_pond_ecology.png")

	# 5. Live Surface Combat in Redrock Canyon against Redrock Land-Crab!
	var crab: Dictionary = {}
	for f in camp.combat.foes:
		if str(f.kind) == "crab":
			crab = f
			break
	check(not crab.is_empty(), "Found live combat Redrock Land-Crab")
	if not crab.is_empty():
		var cx := float(crab.wx)
		surf.player_x = cx - 4.8
		surf.facing = 1
		camp.view.cam_x = cx - 2.2
		camp.view.camera = camp.view.cam_x * 16.0
		Game.s.weapon = "pulse"
		camp.combat.attack_cd = 0.0
		camp.step_surface(0, 0.05)
		var hp_before := float(crab.hp)
		check(camp.combat_attack(cx), "Surface pulse rifle fires cleanly in combat zone")
		# Advance projectile travel to hit the crab + capture action frame mid-battle!
		for _i in 6:
			camp.step_surface(0, 0.03)
		camp.combat.attack_cd = 0.0
		camp.combat_attack(cx)
		camp.step_surface(0, 0.04)
		check(float(crab.hp) < hp_before, "Surface attack deals damage to hostile beast (hp %.1f -> %.1f)" % [hp_before, float(crab.hp)])
		check(not camp.combat.active_target().is_empty(), "Damaged beast registers as Combat HUD target")
		camp.rebuild()
		await _snap("03_canyon_surface_combat.png")

		# Test weapon swap (Q), jump dodge (Space), bomb (3), medkit (1), and killing the crab for loot!
		camp._combat_swap_weapon()
		check(str(Game.s.weapon) == "blade", "Weapon swap switches from pulse to blade")
		check(camp.combat.jump() and camp.combat.jump_y > 0.0, "Combat jump dodge launches player upward")
		camp.combat.hp = camp.combat.hp_max * 0.4
		var med_before := int(Game.s.consumables.med)
		camp._combat_use_supply("med")
		check(int(Game.s.consumables.med) == med_before - 1 and camp.combat.hp > camp.combat.hp_max * 0.8, "Medkit [1] restores HP on surface")

		var kills_before := int(Game.s.stats.get("kills", 0))
		var credits_before := int(Game.s.credits)
		# Throw bomb right at crab to finish it off!
		surf.player_x = float(crab.wx) - 3.5
		surf.facing = 1
		camp.combat.supply_cd = 0.0
		camp._combat_use_supply("bomb")
		if bool(crab.alive):
			# Finish remaining HP with blade
			surf.player_x = float(crab.wx) - 1.5
			for _k in 6:
				camp.combat.attack_cd = 0.0
				camp.combat_attack(float(crab.wx))
				if not bool(crab.alive):
					break
		check(not bool(crab.alive), "Surface hostile beast defeated in combat")
		check(int(Game.s.stats.get("kills", 0)) == kills_before + 1, "Surface kill increments Game stats.kills")
		check(int(Game.s.credits) > credits_before, "Defeating surface beast awards credits")

	# 6. Dusk screenshot at Windcarved Outpost (lampposts + Windswept Cedars + Lamplighter Keeper + Stalker!)
	Game.s.evening = true
	surf.minutes = SurfaceWorld.OPEN_MINUTES
	surf.player_x = 80.5
	rover.x = 75.0
	camp.view.cam_x = 80.5
	camp.view.camera = 80.5 * 16.0
	camp.view.dusk = 1.0
	camp.view.t = 6.0
	camp.step_surface(0, 0.05)
	await _snap("04_outpost_dusk_frontier.png")

	# 7. Returning to ship safe zone heals HP & switches back to Camp HUD!
	Game.s.evening = false
	camp.combat.hp = 40.0
	surf.player_x = 0.0
	camp.step_surface(0, 1.0)
	check(camp.combat.hp > 55.0, "Returning to ship safe zone regenerates HP")
	check(camp.hud.find_child("Workshop", true, false) != null, "Camp HUD restored upon returning to ship safe zone")
	check(camp.hud.find_child("CombatWeapon", true, false) == null, "Combat HUD hidden upon returning to ship safe zone")

	camp.queue_free()
	await get_tree().process_frame
