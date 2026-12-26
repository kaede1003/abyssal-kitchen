extends Control
## A complete expedition, from the winch to a safe return or clone recovery.
## Coordinates in this module use world art pixels. Inventory and currencies
## always go through Game; changing screens is the only way to bank the haul.

const Caverns = preload("res://game/world/caverns.gd")
const Sight = preload("res://game/world/undersky_sight.gd")
const Tether = preload("res://game/world/dive_tether.gd")
const Fauna = preload("res://game/world/dive_fauna.gd")
const Arsenal = preload("res://game/world/arsenal.gd")
const View = preload("res://game/world/dive_view.gd")
const Hud = preload("res://game/world/dive_hud.gd")
const Habitats = preload("res://game/world/habitats.gd")
const Wildlife = preload("res://game/field/life.gd")
const Outfit = preload("res://game/core/outfit.gd")
const TILE := Caverns.TILE
const FOOT := Vector2(0, 9)
const NONE := Vector2i(-999, -999)
const REACH := 40.0
const PRIORITY := ["core", "relic", "chip", "crystal", "ore", "eel", "meat", "spice", "cap", "stone"]
const ORE_COLORS := {
	"stone": "a4b0bf", "ore": "ffa575", "crystal": "57ecff", "spice": "ff705b",
	"cap": "90f6b9", "meat": "ffac8e", "eel": "9abfff", "relic": "ffdb6e",
	"chip": "c199ff", "core": "ffcb59", "rock": "887789", "gate": "ffe187",
	"dense": "719ab5", "sand":"df9e55","spire":"ae98ec","icicle":"ade8ff",
}

const Track=preload("res://game/replay/dive_track.gd") # DEV_REPLAY
var _dispatching:=false # DEV_REPLAY
const Pad=preload("res://game/ui/controller.gd")
var pad:Pad
var cave := Caverns.new()
var _cave_prebuilt := false
var rope := Tether.new()
var current:=preload("res://game/world/wind_current.gd").new()
var debris:=preload("res://game/world/debris.gd").new()
var fauna := Fauna.new()
var life
var ambience:=preload("res://game/world/cave_air.gd").new()
var shops:=preload("res://game/world/shops.gd").new()
var flora
var view
var hud
var actor: Vector2:
	get:
		return rope.center
var vel := Vector2.ZERO
var impact_lock := 0.
var _hitstop := 0.0
var facing := 1
var hp: float
var oxygen: float
var hp_max: float
var air_max: float
var deepest := 0
var depth := 0
var exposure := "air"
var pool_exposure := "air"
var immersion := 0.0
var pool_immersion := 0.0
var wake_delay := 0.0
var submerged := false
var intake := "air"
var grounded := false
var climbing := false
# The old suspended flag is animation state only. No free-space brake.
# Other field effects fill a fraction of the equipped tank.
var JET_CAPACITY:=1.9
var jet_grade:=3
var jet_delay:=0.0
const REPAIR_WAIT:=4.5
var repair_wait:=0.0
var jet_fuel := JET_CAPACITY
var jet_held := false
var _up_jet_held := false
var _w_event_held := false
var _jet_rearm := false
var jet_burst := 0.0
var suspended := false
var fall_distance := 0.0
var _jet_cushion := 0.0
var flash: ColorRect
var _flash_tween: Tween
var recovering := false
var finished := false
var death_cause := ""
var card := ""
var aim := Vector2.RIGHT
var drill_cell := NONE
var drill_part := 0.0
var tile_damage: Dictionary = {}
var _tile_damage_kind: Dictionary = {}
var firing := 0.0
var invincible := 0.0
var strike_cooldown := 0.0
var dry_click := 0.0
var strike_interval := 0.0
var siphon_timer := 0.0
var projectiles:=preload("res://game/world/flight_weapons.gd").new()
var combat_tuning: Dictionary = {} # Transient lab overrides, never written to disk.
var firing_weapon := ""
var firing_duration := .20
var firing_pitch := 0.0
var firing_side := 1
var winch_speed := 0.0
var _take_up := 0.0
var elapsed := 0.0
const BOMB_FUSE := 2.4
const BOMB_HALF := Vector2(4.0, 4.0)
const BOMB_RADIUS := 58.0
var caches: Array = []
var drops: Array[Dictionary] = []
var flying_loot: Array[Dictionary] = []
var active_bombs: Array[Dictionary] = []
var _down_held := false
var seen := PackedByteArray()
var sight := Sight.new()
var keepsake:=-1
var tuned:=false
var lunch_used:=false
var fall_chime:=preload("res://game/world/fall_chime.gd").new()
var reflector:=preload("res://game/world/gate_reflector.gd").new()
var convoy:=preload("res://game/world/convoy.gd").new()
var express:=preload("res://game/world/express_winch.gd").new()
const Inlays=preload("res://game/core/inlays.gd")
var inlays:=Inlays.new()
var saga:=preload("res://game/world/chapters.gd").new()
var partner:=preload("res://game/world/symbiont.gd").new()
var support:=preload("res://game/core/life_support.gd").new()
var reef:=preload("res://game/world/reef.gd").new()
var wilds:=preload("res://game/world/biosphere.gd").new()
var trek:=preload("res://game/world/hidden_cache.gd").new()
var trials:=preload("res://game/world/abyss_trials.gd").new()
var lifeboat:=preload("res://game/world/lifeboats.gd").new()
var depth_events:=preload("res://game/world/depth_events.gd").new()
var field_build:=preload("res://game/world/field_build.gd").new()
var hearth:=preload("res://game/world/hearth.gd").new()
var harvest:=preload("res://game/world/deep_harvest.gd").new()
var relays:=preload("res://game/world/stratum_relays.gd").new()
var mechanisms:=preload("res://game/world/stratum_mechanics.gd").new()
var field_kit: Outfit
var near_cache := -1
var hint_text := ""
var hint_time := 0.0
var hover_cell := NONE
var hover_foe: Dictionary = {}
var surveying := false
var _previous := NONE
var _left_held := false
var _right_held := false
var _jump_buffer := 0.0
var _coyote := 0.0
var _walk_time := 0.0
var fracture:=preload("res://game/world/weapon_fracture.gd").new()
var impact:=preload("res://game/world/drill_impact.gd").new()
var _drill_material:=""
const INTAKE_OFFSET:=Vector2(0,-3)
var _bubble_time := 0.0
var _vent_wet:=false
var _wake_pending:=false
var _alarm_time := 0.0
var _combat_time := 0.0
var _recall_time := 0.0
var _recall_launched := false
var _music := ""
var _pointer_time := 0.0
var _cursor := Vector2.ZERO
var _cursor_valid := false
var _full_time := 0.0
var _rope_warn_at := 0.0
var _supply_cooldown := 0.0
var _braked := false
var _oxygen_starved := 0.0
var _gate_prep_tip_shown := false


static func tile_at(p: Vector2) -> Vector2i:
	return Vector2i((p / TILE).floor())


static func center_of(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * TILE


static func cache_pos(cache: Dictionary) -> Vector2:
	return center_of(Vector2i(int(cache.x), int(cache.y)))


static func tile_title(kind: String) -> String:
	match kind:
		"rock": return "碎岩"
		"icicle": return "悬冰锥"
		"spire": return "垂晶"
		"sand": return "流沙"
		"dense": return "致密岩"
		"gate": return "遗迹封印"
		"site_wall": return "遗迹石墙"
		"site_pot": return "陶罐"
		"site_crate": return "补给箱"
		"site_chest": return "宝箱"
		"site_door": return "机关门"
		"bedrock": return "不可破坏"
		"air": return ""
		"water": return "暗河"
		"swamp": return "沼泽"
		"lava": return "熔岩"
	return Game.item_name(kind)


func attach_prebuilt_cave(prebuilt: Caverns) -> void:
	if prebuilt == null:
		return
	cave = prebuilt
	_cave_prebuilt = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s: Dictionary = Game.s
	var world: Dictionary = s.world
	if not _cave_prebuilt:
		cave.setup(Game.cave_seed(), int(s.biome), int(s.day), world, s.get("warden", ""))
	harvest.setup(self)
	world.gate_x = cave.gate.x
	world.gate_y = cave.gate.y
	caches = world.get("caches", [])
	seen = Marshalls.base64_to_raw(world.get("seen", ""))
	if seen.size() != cave.width * (cave.depth + 1):
		seen.resize(cave.width * (cave.depth + 1))
		seen.fill(0)
	var saved: Dictionary = s.dive
	support.setup(s,saved.get("support",{}))
	projectiles.restore(saved.get("projectiles",{}))
	_restore_bombs(saved.get("bombs", []))
	if Outfit.enabled(s) and combat_tuning.is_empty():
		field_kit = Outfit.new(s,saved.get("field_kit",{}))
	elapsed = saved.get("elapsed", 0.0)
	fracture.restore(self,saved.get("fractures",[]))
	hp_max = Game.attr("hp")
	air_max = Game.attr("oxygen")
	hp = saved.get("hp", hp_max)
	oxygen = saved.get("air", air_max)
	_oxygen_starved = clampf(saved.get("starved", 0.0), 0.0, .75) if oxygen <= 0.0 else 0.0
	invincible = saved.get("safe", 0.0)
	impact_lock = clampf(saved.get("impact_lock",0.),0.,.24)
	strike_cooldown = clampf(saved.get("reload",0.0),0.0,20.0)
	strike_interval = maxf(strike_cooldown,float(saved.get("interval",0.0)))
	siphon_timer = clampf(saved.get("siphon",0.0),0.0,Arsenal.REPAIR_DELAY)
	deepest = saved.get("deepest", 0)
	facing = saved.get("facing", 1)
	vel = Vector2(saved.get("vx", 0.0), saved.get("vy", 0.0))
	death_cause = saved.get("death", "")
	_braked = saved.get("braked", not cave.solid(int(s.site_x), 0))
	_take_up = clampf(saved.get("take_up", 0.), 0., .067)
	repair_wait=clampf(saved.get("repair_wait",0.0),0.0,REPAIR_WAIT)
	if field_kit:jet_grade=Outfit.level(s,"jet")
	JET_CAPACITY=Inlays.jet_capacity(s,Outfit.JET[jet_grade]+0.40)
	jet_delay=clampf(saved.get("jet_delay",0.),0.,Outfit.SETTLE[jet_grade])
	jet_fuel = clampf(saved.get("jet", JET_CAPACITY),0.0,JET_CAPACITY)
	fall_distance = maxf(0.0,saved.get("fall",0.0))
	relays.prepare(self)
	var anchor_override := Vector2.INF
	var saved_relay_id := ""
	var saved_ra: Variant = saved.get("relay_anchor", {})
	if saved_ra is Dictionary and not str(saved_ra.get("id", "")).is_empty():
		saved_relay_id = str(saved_ra.get("id", ""))
		anchor_override = Vector2(float(saved_ra.get("x", 0.0)), float(saved_ra.get("y", 0.0)))
	rope.setup(cave, Vector2((int(s.site_x) + 0.5) * TILE, -FOOT.y),
		Game.attr("rope"), saved.get("rope", []), world.get("atlas",{}).get("gulf",false),
		anchor_override, saved_relay_id)
	relays.setup(self, saved)
	current.setup(self,saved.get("wind",{}))
	_braked = _braked and rope.length < 0.01 and not rope.is_reanchored()
	fauna.setup(self, saved.get("foes", []), saved.has("foes"))
	_update_position()
	# Compose in 480 × 270 world units, but rasterize directly into the
	# desktop backbuffer so half-pixel ship and cast details survive.
	view = View.new()
	view.scale = Vector2(3, 3)
	view.setup(self)
	add_child(view)
	sight.install(view)
	hud = Hud.new()
	hud.size = Vector2(1440, 810)
	hud.setup(self)
	add_child(hud)
	life=Wildlife.new()
	life.setup(self)
	flora = preload("res://game/world/dive_flora.gd").new()
	flora.setup(self)
	shops.setup(self)
	ambience.setup(self)
	hearth.setup(self,saved.get("hearth",{}))
	keepsake=Game.Keepsakes.slot(Game.s)
	tuned=Game.Keepsakes.tuned(Game.s,keepsake)
	lunch_used=saved.get("lunch_used",false)
	reflector.setup(self,saved.get("reflector",{}))
	convoy.setup(self,saved.get("convoy",{}))
	express.setup(self)
	saga.setup(self,saved.get("chapters",{}))
	inlays.setup(self)
	partner.setup(Game.Biosphere.slot(Game.s) if combat_tuning.is_empty() else -1,saved.get("symbiont",{}))
	wilds.setup(self,saved.get("wilds",{}))
	reef.setup(self,saved.get("reef",{}))
	trek.setup(self,saved.get("hidden",{}))
	trials.setup(self,saved.get("trials",{}))
	lifeboat.setup(self,saved.get("lifeboat",{}))
	depth_events.setup(self,saved.get("depth_events",{}))
	field_build.setup(self,saved.get("field_build",{}))
	mechanisms.setup(self)
	if saved.has("stratum_mechanisms") and saved.stratum_mechanisms is Dictionary:
		mechanisms.restore(saved.stratum_mechanisms)
	if hp <= 0.0:
		show_card("death")
	sync_save()
	call_deferred("_maybe_story_dive_tutorial")


func _maybe_story_dive_tutorial() -> void:
	if finished or hp <= 0.0:
		return
	preload("res://game/ui/story_flow.gd").maybe_show_dive_tutorial(self)


func sync_save() -> void:
	if finished or Game.s.phase != "dive":
		return
	cave.sync_save()
	var lost := []
	for entry in caches:
		if entry.kind == "lost":
			lost.append({"x": int(entry.x), "y": maxi(0, int(entry.y)), "day": int(entry.day)})
	lost.sort_custom(func(a, b): return a.day < b.day)
	var world: Dictionary = Game.s.world
	world.lost = lost
	world.caches = caches
	world.seen = Marshalls.raw_to_base64(seen)
	_record_strata_seen()
	Game.s.dive = {
		"elapsed": elapsed, "hp": hp, "air": oxygen, "starved": _oxygen_starved, "deepest": deepest,
		"vx": vel.x, "vy": vel.y, "facing": facing, "safe": invincible, "impact_lock":impact_lock,
		"death": death_cause, "rope": rope.packed(), "braked": _braked, "take_up": _take_up,
		"reload": strike_cooldown, "interval": strike_interval, "siphon": siphon_timer,
		"projectiles":projectiles.packed(),"rhythm":fauna.rhythm.packed(),
		"foes": fauna.packed(), "jet": jet_fuel, "jet_delay": jet_delay, "fall": fall_distance, "repair_wait":repair_wait,
	}
	if not active_bombs.is_empty():
		Game.s.dive.bombs = _pack_bombs()
	if rope.is_reanchored():
		Game.s.dive.relay_anchor = {"id": rope.relay_id, "x": rope.anchor.x, "y": rope.anchor.y}
	var relay_healed := relays.packed_healed()
	if not relay_healed.is_empty():
		Game.s.dive.relay_healed = relay_healed
	var marks:=fracture.packed(self)
	if not marks.is_empty():Game.s.dive.fractures=marks
	if current.riding():Game.s.dive.wind=current.packed()
	if current.prepared:Game.s.dive.prepared=true
	if lunch_used:Game.s.dive.lunch_used=true
	if not fauna.free_guard.trail.is_empty():Game.s.dive.guard_trail=fauna.free_guard.trail.duplicate()
	var deflector:=reflector.packed()
	if not deflector.is_empty():Game.s.dive.reflector=deflector
	var journey:=convoy.packed()
	if not journey.is_empty():Game.s.dive.convoy=journey
	var companion:=partner.packed()
	if not companion.is_empty():Game.s.dive.symbiont=companion
	if support.kit>=0:Game.s.dive.support=support.state.duplicate()
	var harbor:=reef.packed()
	if not harbor.is_empty():Game.s.dive.reef=harbor
	var wild:=wilds.packed()
	if not wild.is_empty():Game.s.dive.wilds=wild
	var chapters:=saga.packed()
	if not chapters.is_empty():Game.s.dive.chapters=chapters
	if not trek.task.is_empty():Game.s.dive.hidden=trek.packed()
	if not trials.task.is_empty():Game.s.dive.trials=trials.packed()
	if lifeboat.spent or lifeboat.phase:Game.s.dive.lifeboat=lifeboat.packed()
	if field_build.active():Game.s.dive.field_build=field_build.packed()
	if not depth_events.task.is_empty():Game.s.dive.depth_events=depth_events.task.duplicate(true)
	if not hearth.task.is_empty():Game.s.dive.hearth=hearth.task.duplicate(true)
	var mech_saved := mechanisms.packed()
	if not mech_saved.is_empty():
		Game.s.dive.stratum_mechanisms = mech_saved
	if field_kit:
		Game.s.dive.field_kit = field_kit.packed()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		_release_controls()


func _release_controls() -> void:
	if pad:pad.clear()
	jet_held = false
	_up_jet_held = false
	_w_event_held = false
	_jet_rearm = false
	jet_burst = 0.0
	_left_held = false
	_right_held = false
	_jump_buffer = 0.0


func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.pressed:
		if event.keycode == KEY_W or event.keycode == KEY_UP:
			_w_event_held = false
			_up_jet_held = false
			jet_held = false
			_jet_rearm = false
	if event is InputEventMouse:
		# Use the event position for both the click and its reticle. The OS
		# pointer can already be elsewhere by the next physics tick.
		_cursor = get_global_transform_with_canvas().affine_inverse() * event.position
		_cursor_valid = true
	# A mouse release over a button is consumed by the GUI, so catch it here.
	if event is InputEventMouseButton and not event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_left_held = false
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_right_held = false


func _unhandled_input(event: InputEvent) -> void:
	# DEV_REPLAY_BEGIN
	if not Game.replay_sink:
		_dispatch(event)
		return
	# The original key or click is the whole operation. A nested supply,
	# card or cache action must not be recorded as a second command.
	Track.input(self,event)
	_dispatching=true
	_dispatch(event)
	_dispatching=false
	# DEV_REPLAY_ELSE
	# _dispatch(event)
	# DEV_REPLAY_END


func _dispatch(event: InputEvent) -> void:
	if finished or recovering or is_queued_for_deletion():
		return
	if card.is_empty() and reef.performance()!=null:
		if not event is InputEventKey or not event.pressed or event.echo:return
		if event.keycode in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER,KEY_R]:
			reef.performance().skip()
			hud.tick(0.)
			if event.keycode!=KEY_R:
				get_viewport().set_input_as_handled()
				return
		elif event.keycode!=KEY_ESCAPE:return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if not handle_back():
					return
			KEY_B:
				toggle_card("pack")
			KEY_C:
				toggle_card("chef")
			KEY_H:
				toggle_card("medals")
			KEY_G:
				toggle_card("book")
			KEY_TAB, KEY_M:
				toggle_card("map")
			KEY_R:
				toggle_card("return")
			KEY_ENTER, KEY_KP_ENTER:
				if card == "return":
					start_recall()
				elif card == "death":
					_finish(true)
				else:
					return
			_:
				if not card.is_empty():
					return
				match event.keycode:
					KEY_SPACE: _jump_buffer = 0.14
					KEY_W, KEY_UP:
						_w_event_held = true
						_jet_rearm = false
						if not (Input.is_key_pressed(KEY_J) or Input.is_physical_key_pressed(KEY_J) or _left_held or hud.drill_held() or (pad and pad.drill)):
							_up_jet_held = true
							jet_held = true
					KEY_N: fauna.call_hunt()
					KEY_Z: field_build.use(self)
					KEY_Y: hearth.light(self)
					KEY_Q: swap_weapon()
					KEY_V: projectiles.toggle(self)
					KEY_L:
						fauna.Hound.light(self)
						trials.lamp(self)
						saga.lamp(self)
						wilds.lamp(self)
						reef.lamp(self)
						partner.lamp(self)
						convoy.lamp(self)
						mechanisms.on_lamp(self)
					KEY_T: reload_weapon()
					KEY_1: use_supply("med")
					KEY_2: use_supply("air")
					KEY_3: use_supply("bomb")
					KEY_4: summon_guard()
					KEY_5: cycle_guard()
					KEY_E:_interact()
					_: return
		get_viewport().set_input_as_handled()
	elif card.is_empty():
		if event is InputEventMouseMotion:
			_pointer_time = 3.0
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				if near_cache >= 0 and near_cache < caches.size() and pointer().distance_to(cache_pos(caches[near_cache])) < 13:
					collect_cache()
					get_viewport().set_input_as_handled()
					return
				if fauna.free_guard.use_rift(fauna, tile_at(pointer())) or relays.use(self, pointer()) or mechanisms.use(self, pointer()) or reflector.use(self,pointer()) or field_build.click(self,pointer()) or convoy.use(self,pointer()) or reef.use(self,pointer()) or wilds.use(self,pointer()) or saga.use(self,pointer()) or lifeboat.use(self,pointer()) or trials.use(self,pointer()) or trek.use(self,pointer()) or depth_events.use(self,pointer()) or fauna.call_hunt(pointer()) or hearth.light(self,pointer()) or shops.use(self,tile_at(pointer())) or (cave.get("sites") != null and cave.get("sites").use(self, tile_at(pointer()))):
					get_viewport().set_input_as_handled()
					return
				_left_held = true
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				_right_held = true


# Overflow from drilling can land directly on a station. A full bag must
# not intercept the interaction key forever. Direct clicks stay explicit.
func _interact()->void:
	if fauna.free_guard.use_rift(fauna, NONE):return
	if relays.use(self) or mechanisms.use(self) or reflector.use(self) or convoy.use(self) or reef.use(self) or wilds.use(self) or saga.use(self) or lifeboat.use(self) or trials.use(self) or trek.use(self) or depth_events.use(self):return
	if _closest_cache()>=0:
		collect_cache()
		return
	if shops.use(self,NONE) or cave.sites.use(self,NONE):return
	collect_cache()


# Explicit targets used by controllers that already know the bed or
# creature. Still call the same distance, stock and visibility checks.
func interact_life()->bool:
	if Game.replay_sink:Track.emit(self,["life"]) # DEV_REPLAY
	return life!=null and life.use(self,NONE)


func interact_bed(cell:Vector2i)->bool:
	if Game.replay_sink:Track.emit(self,["harvest",cell.x,cell.y]) # DEV_REPLAY
	return harvest.use(self,cell)


func handle_back() -> bool:
	var tut := get_node_or_null("TutorialMask")
	if is_instance_valid(tut) and tut.has_method("handle_back"):
		return tut.handle_back()
	if finished or recovering:
		return true
	if card.is_empty() or card == "death":
		return false
	if Game.replay_sink:Track.emit(self,["back"]) # DEV_REPLAY
	if card=="book" and hud.book_back():
		return true
	_set_card("")
	return true


func toggle_card(id: String) -> void:
	if card != "death" and not recovering and not finished:
		show_card("" if card == id else id)


func show_card(id: String) -> void:
	if Game.replay_sink and id!="death":Track.emit(self,["card",id]) # DEV_REPLAY
	_set_card(id)


func _set_card(id:String)->void:
	_release_controls()
	if id in ["book","chef"]:
		# Starring a specimen or equipping a module autosaves. First capture the current dive
		# to prevent the new entry from being paired with stale terrain.
		sync_save()
	card = id
	hud.rebuild_card()
	if id != "death":
		Sound.fx("back" if id.is_empty() else "open")


func _exit_tree()->void:
	if _vent_wet:Sound.stop_breath()


func start_recall() -> void:
	if card != "return" or finished or recovering:
		return
	if Game.replay_sink:Track.emit(self,["return"]) # DEV_REPLAY
	_set_card("")
	recovering = true
	_recall_launched = false
	Sound.stop_breath()
	suspended = false
	_recall_time = 0.65
	convoy.before_recall(self)
	if rope.is_reanchored():
		winch_speed = maxf(120.0, rope.length / 0.28)
	else:
		winch_speed = maxf(95.0, rope.length / 0.56)
	climbing = true
	firing = 0.0
	_stash_drill_damage()
	drill_cell = NONE
	drill_part = 0.0
	Sound.fx("rope")


func _finish(dead: bool) -> void:
	if finished:
		return
	if Game.replay_sink and dead:Track.emit(self,["clone"]) # DEV_REPLAY
	sync_save()
	finished = true
	lifeboat.land(Game,dead)
	trials.land(Game,dead)
	trek.land(Game,dead)
	saga.land(Game,dead)
	wilds.land(Game,dead)
	reef.land(Game,dead)
	convoy.land(Game,dead)
	Game.finish_dive(dead, deepest)


func trigger_hitstop(duration: float) -> void:
	# DEV_REPLAY_BEGIN
	if Game.test_mode or Game.replay_playing or not Game.settings.motion:
		return
	# DEV_REPLAY_ELSE
	# if Game.test_mode or not Game.settings.motion:
	# 	return
	# DEV_REPLAY_END
	_hitstop = maxf(_hitstop, clampf(duration, 0.0, 0.09))


func _physics_process(dt: float) -> void:
	if finished or is_queued_for_deletion() or not card.is_empty():
		return
	if recovering:
		if Game.replay_sink:Game.replay_sink.event("recall",[]) # DEV_REPLAY
		_recall_step(dt)
		return
	if _hitstop > 0.0:
		_hitstop = maxf(0.0, _hitstop - dt)
		view.queue_redraw()
		return
	var keys := _controls()
	advance(dt, keys.steer, keys.down, keys.winch, keys.mine, keys.shot, keys.assist)


func _recall_step(dt:float)->void:
	if not Game.settings.motion:
		_finish(false)
		return
	elapsed += dt
	_recall_time -= dt
	if rope.is_reanchored():
		if not _recall_launched and rope.length > 2.0:
			rope.reel(winch_speed * dt)
		else:
			if not _recall_launched:
				_recall_launched = true
				Sound.fx("thruster")
				if view != null:
					view.ring(actor, Color("70f4de"), 28.0, 0.36)
					view.burst(actor + FOOT, Color("96ffea"), 10, 48.0)
			var lift := maxf(240.0, absf(rope.center.y - rope.home_anchor.y) * 2.4)
			rope.center.y = maxf(rope.home_anchor.y, rope.center.y - lift * dt)
			rope.anchor = rope.center
			rope.bends = [rope.center]
			rope.length = 0.0
	else:
		rope.reel(winch_speed * dt)
	var cell := tile_at(actor)
	if cell != _previous:
		_previous = cell
		_reveal(cell)
	depth = maxi(0, roundi((actor.y + FOOT.y) / TILE))
	view.tick(dt)
	hud.tick(dt)
	if _recall_time <= 0.0:
		_finish(false)


func pointer() -> Vector2:
	return (_cursor if _cursor_valid else get_local_mouse_position()) / 3.0 + view.cam


func jet_tap() -> void:
	if Game.replay_sink:Track.emit(self,["tap"]) # DEV_REPLAY
	if not finished and not recovering and card.is_empty():
		jet_burst = .28


func _controls() -> Dictionary:
	var left := Input.is_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right := Input.is_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var w_up := Input.is_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_W)
	var up := w_up or Input.is_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_UP) or _w_event_held
	var down := Input.is_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	if pad:
		left=left or pad.move.x < -.35
		right=right or pad.move.x > .35
		up=up or pad.move.y < -.65
		down=down or pad.move.y > .65
	var steer := int(right) - int(left)
	var use_pointer := (pointer() - actor).normalized()
	var mine := Vector2.ZERO
	var shot := Vector2.ZERO
	var assist := Input.is_key_pressed(KEY_K) or Input.is_physical_key_pressed(KEY_K) or (pad and pad.shoot and pad.aim.is_zero_approx())
	if _right_held:
		shot = use_pointer
	elif assist:
		shot = fauna.assist(Vector2(facing, 0))
	elif pad and pad.shoot:
		shot = pad.aim.normalized()
	elif _left_held:
		mine = use_pointer
	elif pad and pad.drill and not pad.aim.is_zero_approx():
		mine = pad.aim.normalized()
	elif Input.is_key_pressed(KEY_J) or Input.is_physical_key_pressed(KEY_J) or hud.drill_held() or (pad and pad.drill):
		mine = Vector2(steer, int(down) - int(up)).normalized()
		if mine.is_zero_approx():
			mine = Vector2(facing, 0)
	# Down/S alone never digs: excavation is always an explicit player action
	# (J / drill button / left mouse / pad drill). S only drops through rails.
	# W / Up Arrow / stick-up never retract the tether rope and never jump;
	# holding W directly ignites the jetpack even when standing grounded.
	# Space is the dedicated jump key.
	var up_active := up and mine.is_zero_approx()
	if not up_active or jet_fuel >= minf(JET_CAPACITY, 0.35):
		_jet_rearm = false
	if up_active and not _jet_rearm:
		_up_jet_held = true
		jet_held = true
	elif _up_jet_held:
		_up_jet_held = false
		jet_held = false
	return {"steer": steer, "down": down, "winch": false,
		"mine": mine, "shot": shot, "assist": assist}


# No frame-dependent game logic in _draw: a fixed input stream can exercise
# the same controls, physics, combat and loot operations in headless tests.
func advance(dt: float, steer := 0, down := false, reel := false, mine := Vector2.ZERO,
		shot := Vector2.ZERO, assist := false) -> void:
	if not card.is_empty() or finished or recovering:
		return
	if Game.replay_sink:Track.record(self,steer,down,reel,mine,shot,assist) # DEV_REPLAY
	_down_held = down
	elapsed += dt
	var stage=reef.performance()
	if stage!=null:
		stage.show(self,dt)
		_update_music()
		view.tick(dt)
		hud.tick(dt)
		return
	_tick_timers(dt)
	field_build.tick(self,dt)
	_step_terrain(dt)
	if life and life.arm_lock()>0.0:
		# The weapon/drill joint is jammed, but locomotion, winch and
		# previously fired projectiles must all continue independently.
		mine=Vector2.ZERO
		shot=Vector2.ZERO
	if hp <= 0.0:
		_die()
		return
	if steer != 0 or down or _jump_buffer > 0.0 or _up_jet_held or jet_held or jet_burst > 0.0 or (pad and pad.jet) or not mine.is_zero_approx():
		_braked = false
	express.input(self,steer,down,reel,mine,shot)
	fauna.gate_drive=steer!=0 or down or reel or jet_held or _up_jet_held or jet_burst>0. or _jump_buffer>0. or (pad and pad.jet)
	var gliding:=current.step(self,dt,steer,down,reel,mine,shot) or mechanisms.is_riding_cart()
	if not gliding:_step_body(dt, steer, down, reel)
	if hp<=0:
		_die()
		return
	if steer != 0 and not gliding:
		facing = steer
	hover_cell = NONE
	hover_foe = {}
	surveying = false
	fauna.rhythm.tick(dt)
	fauna.rhythm.trigger(shot,assist)
	if not shot.is_zero_approx():
		_aim(shot)
		if strike_cooldown <= 0.0 and _discharge():
			var stats := weapon_stats()
			strike_interval = stats.cooldown
			strike_cooldown = strike_interval
			firing_weapon = stats.id
			firing_side = facing
			firing_pitch = atan2(aim.y,absf(aim.x))
			var fx_life: float = float(preload("res://game/art/weapon_fx.gd").LIFE.get(stats.id, 0.24)) + 0.04
			firing_duration = minf(strike_interval + 0.08, maxf(minf(strike_interval, 0.22 if stats.id in ["pulse", "blade"] else 0.34), fx_life))
			firing = firing_duration
			fauna.attack(aim, stats.ranged, assist)
			var shot_end: Vector2 = rope.clip(actor, actor + aim * float(stats.reach), Vector2.ONE * 1.5)
			mechanisms.on_shot_hit(self, shot_end, aim)
			if stats.ranged:
				lifeboat.on_shot(self,aim)
				trials.on_shot(self,aim)
				# Alternate projectiles get aim feedback only. Hitscan is resolved in weapon_fire.
				if stats.has("mode"):
					saga.on_shot(self,aim)
					wilds.on_shot(self,aim)
					reef.on_shot(self,aim)
					convoy.on_shot(self,aim)
	projectiles.tick(self,dt,shot)
	_step_bombs(dt)
	_cancel_drill_if_idle(mine)
	if not mine.is_zero_approx() and firing <= 0.0:
		_aim(mine)
		_drill(dt)
		mechanisms.on_drill(self, actor + aim * REACH, aim, dt)
		trials.on_drill(self,aim,dt)
		saga.on_drill(self,aim,dt)
		wilds.on_drill(self,aim,dt)
		reef.on_drill(self,aim,dt)
		convoy.on_drill(self,aim,dt)
	elif _pointer_time > 0.0 and firing <= 0.0:
		_survey_pointer()
	_update_position()
	_breathe(dt)
	current.brief(self)
	if support.kit>=0:
		var before:int=support.state.charges
		support.tick(self,dt,major_combat())
		if support.state.charges<before:
			view.ring(actor,Color("fbc56c"),27.,.35)
			hud.float_text(actor+Vector2.UP*16,"热餐",Color("ffe49f"))
			Sound.fx("pickup")
	if field_kit:
		field_kit.tick(self,dt)
		if field_kit.exposure=="mask" and intake!="swamp" and not climbing and combat_tuning.is_empty():
			ambience.rate+=field_kit.intensity
	ambience.tick(self,dt)
	if hp > 0.0:
		fauna.tick(dt)
		if hp > 0.0:fauna.boss_o2.tick(self,dt)
		if hp > 0.0:relays.tick(self,dt)
		if hp > 0.0:mechanisms.tick(self,dt)
		if hp>0:reflector.tick(self,dt)
		if hp>0:hearth.tick(self,dt)
		if hp>0:depth_events.tick(self,dt)
		if hp>0:lifeboat.tick(self,dt)
		if hp>0:trials.tick(self,dt)
		if hp>0:trek.tick(self,dt)
		if hp>0:saga.tick(self,dt)
		if hp>0:inlays.tick(self)
		if hp>0:wilds.tick(self,dt)
		if hp>0:reef.tick(self,dt)
		if hp>0:partner.tick(self,dt)
		if hp>0:convoy.tick(self,dt)
		if life:life.tick(self,dt)
		if flora:
			flora.tick(self, dt)
	if hp <= 0.0:
		_die()
		return
	_update_music()
	view.tick(dt)
	fall_chime.tick(self,mine,dt)
	hud.tick(dt)


func _tick_timers(dt: float) -> void:
	repair_wait=maxf(0.0,repair_wait-dt)
	firing = maxf(0.0, firing - dt)
	invincible = maxf(0.0, invincible - dt)
	strike_cooldown = maxf(0.0, strike_cooldown - dt)
	dry_click = maxf(0.0, dry_click - dt)
	if Arsenal.Magazines.tick(Game.s,dt):Sound.fx("select")
	siphon_timer = maxf(0.0,siphon_timer-dt)
	hint_time -= dt
	_pointer_time -= dt
	_full_time -= dt
	_supply_cooldown -= dt
	_bubble_time -= dt
	_alarm_time -= dt
	impact.tick(self,dt)
	_walk_time -= dt
	_combat_time -= dt
	_jump_buffer -= dt
	_coyote -= dt


func _update_music() -> void:
	if fauna.combat:
		_combat_time = 3.6
	var track := "depths" if depth >= 28 else "dive"
	if _combat_time > 0.0:
		track = "battle"
	if fauna.boss_active or not fauna.free_guard.active.is_empty() or (reef.parts.has(3) and (reef.parts[3].active() or reef.parts[3].finale())):
		track = "boss"
	if _music != track:
		_music = track
		Sound.music(track)


func _aim(v: Vector2) -> void:
	if absf(v.x) > 0.05:
		facing = 1 if v.x >= 0.0 else -1
	aim = v.normalized()


func wet() -> bool:
	return exposure in ["water", "swamp", "lava"]


# A winding approach brings the tether back at an angle. A foot a few
# pixels under the real deck would otherwise alternate between catching
# the lip and being reeled sideways. Never bridge a gap or cross rock.
func _step_onto_rail()->void:
	var level:=INF
	for index in [5,6,7]:
		if not saga.parts.has(index):continue
		var part=saga.parts[index]
		if part.task.is_empty():continue
		if index==7:
			if part.loom:level=part.loom.deck_level(actor)
		elif part.task.has("lift"):
			var dx:float=actor.x-part.anchor.x
			if dx>=-part.task.arms[0]*TILE-8 and dx<=part.task.arms[1]*TILE+8:
				level=part.top().y
	if lifeboat.phase and lifeboat.loom:level=lifeboat.loom.deck_level(actor)
	var rise:=actor.y-(level+TILE*.5-FOOT.y)
	if rise>.001 and rise<=3.5 and rope.clear(actor,actor-Vector2.DOWN*rise):
		rope.move_axis(1,-rise)


func _step_body(dt: float, steer: int, down: bool, reel: bool) -> void:
	# Preserve the first few frames of a heavy blow. Sweep the same
	# tether, terrain and fluids as normal, then restore air control.
	var launched:=impact_lock>0.
	impact_lock=maxf(0.,impact_lock-dt)
	if launched:
		reel=false
		down=false
		_coyote=0.
	if debris.buried>0.0:
		vel=Vector2.ZERO
		fall_distance=0.0
		climbing=false
		suspended=false
		return
	rope.taut = false
	var thrust:= not launched and (jet_held or _up_jet_held or jet_burst>0.0 or (pad and pad.jet)) and not (down or reel or _braked) and jet_fuel>0.0001
	jet_burst=maxf(0.0,jet_burst-dt)
	if thrust and not suspended:
		Sound.fx("hiss")
	if down or reel:jet_burst=0.0
	suspended=thrust
	if _braked:
		# Only the physical collar at the surface can hold the pilot.
		grounded=true
		fall_distance=0.0
		vel=Vector2.ZERO
		climbing=false
		jet_delay=0.
		jet_fuel=minf(JET_CAPACITY,jet_fuel+dt)
		return
	# Take up slack before pulling a falling body uphill. A single tap
	# cannot zero vertical speed. The safety brake can still catch a
	# dangerous fall, then pays out again as soon as W is released.
	_take_up = minf(.067, _take_up + dt) if reel else 0.
	var braking := reel and not grounded and vel.y > 0. and not wet() and _take_up < .065
	if reel and not braking:
		jet_delay=Outfit.SETTLE[jet_grade]
		fall_distance=0.0
		if not climbing and rope.length > 0.3:
			Sound.fx("rope")
		climbing = true
		vel = Vector2.ZERO
		winch_speed = move_toward(winch_speed, 146.0, dt * 560.0)
		if not current.lift(self,winch_speed*dt):rope.reel(winch_speed * dt)
		_braked = rope.length <= 0.01 and not rope.is_reanchored()
		grounded = not rope.fits(actor + Vector2.DOWN * 0.2)
		return
	climbing = braking
	winch_speed = 0.0
	if grounded:
		_coyote = 0.11
	var in_pool := pool_immersion >= 0.18
	var speed := 49.0 if (in_pool and pool_exposure == "swamp") else (72.0 if in_pool else (88.0 if exposure == "swamp" else 103.0))
	var desired := Game.Kit.scale_value(Game.s,"move",speed) * steer
	if down and steer == 0:
		# Magnetise to the centre of the shaft underfoot. Hitting S while
		# straddling a tile edge must never leave the avatar stuck on a lip.
		desired = clampf((center_of(tile_at(actor)).x - actor.x) * 25.0, -80.0, 80.0)
	if not launched:vel.x = move_toward(vel.x, desired, (920.0 if grounded else 630.0) * dt)
	var jump_scale := maxf(1.0, sqrt(cave.gravity / 392.0))
	if not launched and _jump_buffer > 0.0 and (_coyote > 0.0 or in_pool):
		vel.y = (-132.0 if in_pool else -172.0) * jump_scale
		_jump_buffer = 0.0
		_coyote = 0.0
		Sound.fx("jump")
		view.burst(actor + FOOT, Color("d2cebc"), 4, 20)
	# Only standing pools provide hydrostatic buoyancy and swim drag. Falling
	# streams push downward under gravity so the player cannot float up jets.
	if pool_immersion > 0.0:
		var drag := (10.0 if pool_exposure=="swamp" else 6.2)*pool_immersion
		var lift := (580.0 if pool_exposure=="swamp" else 740.0)*pool_immersion
		var eff_grav: float = cave.gravity * float(mechanisms.gravity_scale(actor))
		vel.y = (vel.y + dt*(eff_grav-lift)) / (1.0+dt*drag)
		if down:
			vel.y = move_toward(vel.y, 43.0 if pool_exposure=="swamp" else 81.0, 1250.0*dt)
		elif not (thrust or launched or reel) and vel.y> -45.:
			# Magnetic terminal gantries hold boots within four pixels.
			# Jump, winch, thrust or dive to break contact normally.
			if lifeboat.rail(self,4.)<4. or (saga.parts.has(7) and saga.parts[7].rail(self,4.)<4.):
				vel.y=maxf(vel.y,22.)
		vel.y = minf(vel.y, 202.0-116.0*pool_immersion)
		wake_delay -= dt
		if wake_delay<=0 and absf(vel.x)+absf(vel.y)>24.0:
			wake_delay = .17
			if submerged:
				# The movement step still has the previous intake sample.
				# Emit only after sweeping the body to its new position.
				_wake_pending=true
			else:
				view.burst(actor + Vector2(0, 9.0-18.0*pool_immersion), Color("a1edff") if pool_exposure=="water" else Color("fac787") if pool_exposure=="lava" else Color("acd36c"), 3, 19)
	else:
		var g_scale: float = float(mechanisms.gravity_scale(actor))
		if g_scale < 0.99:
			vel.y = minf(vel.y + cave.gravity * g_scale * dt, 132.0)
		else:
			vel.y = express.descent(self,dt)
		if immersion > 0.0 and not thrust and not reel:
			# Falling liquid pulls slightly downward instead of floating.
			vel.y = minf(202.0, vel.y + minf(68.0, immersion * 140.0) * dt)
		if braking:
			var catch_fall := vel.y > 136. and fall_distance > 52.
			vel.y *= exp(-dt * (94. if catch_fall else 10.))
			if catch_fall:
				fall_distance = 0.
				view.burst(actor + Vector2.UP * 7., Color("91e2fd"), 4, 24)
				Sound.fx("rope")
	if thrust:
		var jet_g := float(mechanisms.gravity_scale(actor))
		var used:=minf(dt * (0.65 if jet_g < 0.7 else 1.0), jet_fuel)
		jet_fuel=maxf(0.0,jet_fuel-used)
		if jet_fuel<0.0001:
			jet_fuel=0.
			jet_held=false
			_up_jet_held=false
			_jet_rearm=true
			jet_burst=0.0
		if grounded and vel.y > 0.0:
			vel.y = 0.0
		vel.y=move_toward(vel.y,-140.0,dt*1280.0)
		if used>0.0:
			fall_distance=0.0
			_jet_cushion=0.28
	elif _jet_cushion>0.0:
		_jet_cushion=maxf(0.0,_jet_cushion-dt)
	# A swimmer can rest just above a one-tile passage. Follow its lip
	# through water, without skipping a solid corner or bypassing the tether.
	if in_pool and steer!=0 and vel.x*steer>0 and not rope.taut:
		var next:=Vector2(vel.x*dt,0)
		if not rope.fits(actor+next):
			var lane:=Vector2(actor.x,center_of(tile_at(actor)).y)
			if absf(lane.y-actor.y)<=3. and rope.fits(lane+next) and rope.clear(actor,lane) and rope.clear(lane,lane+next):
				rope.move_axis(1,lane.y-actor.y)
	if steer and not down and not launched and not thrust and not reel and absf(vel.y)<90.:_step_onto_rail()
	if rope.move_axis(0, vel.x * dt):
		vel.x = 0.0
	var before := vel.y
	var drop := vel.y * dt
	var step := field_kit.descent(self,drop) if field_kit else drop
	var floor_step:=step
	if not down and step>0:
		step=clampf(saga.rail(self,step),0.0,step)
		step=clampf(depth_events.rail(self,step),0.0,step)
		step=clampf(lifeboat.rail(self,step),0.0,step)
		step=clampf(wilds.rail(self,step),0.0,step)
		step=clampf(reef.rail(self,step),0.0,step)
		step=clampf(convoy.rail(self,step),0.0,step)
		step=clampf(mechanisms.rail(self,step),0.0,step)
	var on_rail:=step<floor_step
	var old_y:=actor.y
	var contact := rope.move_axis(1,step)
	var hit := contact or step < drop
	# At a locked boundary the perforated safety deck carries the boots
	# across gaps. A rope reaching its limit is never a landing surface,
	# but hanging supported on the taut tether recharges the jetpack so a
	# diver dangling at max cable length can never soft-lock at 0.00s fuel.
	grounded = hit and before >= 0.0 and (contact or on_rail or (field_kit and is_equal_approx(actor.y+FOOT.y,field_kit.cap*TILE)))
	var rope_hung := not grounded and not climbing and (
		rope.taut
		or (rope.max_length > 0.0 and rope.length >= rope.max_length - 1.5 and vel.y >= -4.0)
	)
	var jet_supported := grounded or rope_hung
	if before<=0 or immersion>=0.25 or thrust or _jet_cushion>0.0:
		fall_distance=0.0
	else:
		fall_distance+=maxf(0.0,actor.y-old_y)
	if thrust or not jet_supported:
		jet_delay=Outfit.SETTLE[jet_grade]
	if grounded:
		if fall_distance>5.0*TILE and before>150.0 and not thrust and _jet_cushion<=0.0 and _dry_landing():
			var harm:=roundf(clampf((fall_distance/TILE-5.0)*4.0,4.0,75.0))
			if keepsake==5:harm*=.40 if tuned else .65
			if Inlays.has(Game.s,3):harm*=.50 if Inlays.tuned(Game.s,3) else .75
			hurt(harm,actor,"高处坠落")
			view.burst(actor+FOOT,Color("f7c99b"),11,64)
		fall_distance=0.0
		_jet_cushion=0.0
	elif hit or rope_hung:
		fall_distance=0.0
		_jet_cushion=0.0
	if jet_supported and not thrust:
		if jet_delay>0.:
			jet_delay=maxf(0.,jet_delay-dt)
		else:
			var boost:=1.30
			if keepsake==1:boost*=1.75 if tuned else 1.4
			if Inlays.has(Game.s,7):boost*=1.35 if Inlays.tuned(Game.s,7) else 1.15
			jet_fuel=minf(JET_CAPACITY,jet_fuel+dt*Outfit.CHARGE[jet_grade]*boost)
	if hit:
		vel.y = 0.0
	if rope.taut:
		vel = rope.limit_velocity(vel)
	if grounded and before >= 129.0:
		view.burst(actor + FOOT, Color("d2cebc"), 5, 30)
		view.quake(0.9)
		Sound.fx("step")
	if grounded and absf(vel.x) > 18.0 and _walk_time <= 0.0:
		_walk_time = 0.26
		Sound.fx("step")
		view.burst(actor + FOOT, Color("c2c4c8"), 1, 10)


func _dry_landing()->bool:
	for dx in [-4,0,4]:
		if cave.fluid_at(actor+Vector2(dx,8.9))!="air":return false
	return true


# A pressure regulator offsets part of the *extra* air cost, in
# addition to the tank's physical capacity. The shallow rim stays safe.
static func air_rate(metres:int,tank:int)->float:
	var depth_below_rim:=maxf(0,metres-8) * 0.42
	var pressure:=.006*depth_below_rim+.000052*depth_below_rim*depth_below_rim
	var relief:float=[0.0, 0.18, 0.34, 0.50, 0.62][clampi(tank-1,0,4)]
	return 1.0+pressure*(1.0-relief)


func water_rate()->float:
	var factor:=1.40 if Game.s.get("hull",0)==1 else 2.
	if keepsake==2:factor*=.50 if tuned else .70
	if Inlays.has(Game.s,9):factor*=.62 if Inlays.tuned(Game.s,9) else .8
	return factor


func _breathe(dt: float) -> void:
	ambience.rate=debris.SAND_DRAIN if debris.buried>0.0 else 0.0
	if depth <= 0:
		oxygen = minf(air_max, oxygen + dt * 12.0)
	else:
		var drain := 1.0 + maxf(0.0, depth - 25.0) * 0.006
		if cave.continental:
			drain = air_rate(depth,Game.s.gear.oxygen)
		if submerged:
			# Only the fluid at the intake governs breathing. Boots can be
			# immersed in a different liquid, and molten contact still burns.
			var toxin := intake == "swamp" and cave.continental
			if toxin:
				drain = drain*2.0+Outfit.exposure_value(Game.s,"mask")
				if Inlays.has(Game.s,12):drain*=.6 if Inlays.tuned(Game.s,12) else .8
				if keepsake==3 and Outfit.level(Game.s,"mask")>=1:drain*=.60 if tuned else .75
				drain *= (1.0 - float(mechanisms.poison_mitigation(actor)))
			elif intake=="water":
				var w_mit: float = float(mechanisms.water_mitigation(actor))
				drain *= lerpf(water_rate(), 1.05, w_mit)
			else:drain*=1.55
			if _vent_wet:
				if _bubble_time <= 0.0:
					_bubble_time=1.5
					if intake=="lava":Sound.fx("hiss")
					else:Sound.exhale()
				if int(elapsed*60.)%9==0:view.bubbles(actor+INTAKE_OFFSET,intake)
		elif current.riding() and not wet() and debris.buried<=0.:
			drain*=Game.Rig.wind_air(Game.s)
		drain *= float(mechanisms.sanctum_o2_efficiency(self))
		ambience.rate+=drain
		oxygen = maxf(0.0, oxygen - drain * dt)
	if exposure == "lava":
		hurt((7.15 if Inlays.tuned(Game.s,15) else 9.75) if Inlays.has(Game.s,15) else 13., actor, "熔岩灼伤")
	if oxygen <= 0.0:
		_oxygen_starved += dt
		if _oxygen_starved >= 0.75:
			_oxygen_starved -= 0.75
			hurt(11.0, actor, "氧气耗尽")
	else:
		_oxygen_starved = 0.0
	if (oxygen <= 25.0 or hp <= hp_max * 0.2) and _alarm_time <= 0.0:
		_alarm_time = 6.0
		Sound.fx("alarm")


func _update_position() -> void:
	var cell := tile_at(actor)
	var old := exposure
	# Sample the actual fluid height on both sides of the hull, even
	# across two neighbouring cells. A single molten contact is hazardous.
	intake = cave.fluid_at(actor + INTAKE_OFFSET)
	submerged = intake != "air"
	# The mouth can be clear while the boots are still swimming. The
	# extra margin applies to the sprite and cue only, never air usage.
	var was_wet:=_vent_wet
	_vent_wet=submerged and view!=null and view.bubble_fits(actor+INTAKE_OFFSET,intake)
	if was_wet and (not _vent_wet or intake=="lava"):
		Sound.stop_breath()
	if not _vent_wet:_bubble_time=0.
	if _wake_pending:
		_wake_pending=false
		if _vent_wet:view.bubbles(actor+FOOT,cave.fluid_at(actor+FOOT))
	exposure = "air"
	pool_exposure = "air"
	var volume := 0.0
	var pool_volume := 0.0
	for dx in [-4,0,4]:
		for i in 7:
			var sample_pt := actor + Vector2(dx, -8.75 + i*17.5/6)
			var contact := cave.fluid_at(sample_pt)
			if contact == "air":continue
			volume += 1.0
			if exposure=="air" or contact=="lava" or (contact=="swamp" and exposure=="water"):
				exposure = contact
			var standing := cave.standing_fluid_at(sample_pt)
			if standing != "air":
				pool_volume += 1.0
				if pool_exposure=="air" or standing=="lava" or (standing=="swamp" and pool_exposure=="water"):
					pool_exposure = standing
	immersion = volume/21.0
	pool_immersion = pool_volume/21.0
	if old != exposure and view != null:
		var kind := old if exposure=="air" else exposure
		var tint := Color("ff9050") if kind=="lava" else Color("9cc577") if kind=="swamp" else Color("82dbe0")
		var at := actor + FOOT - Vector2(0,18.0*immersion)
		Sound.fx("hiss" if kind=="lava" else "splash")
		view.burst(at,tint,7+int(absf(vel.y)/16),35+absf(vel.y)*.31)
		view.ring(at,tint,12.0,.24)
	depth = maxi(0, roundi((actor.y + FOOT.y) / TILE))
	deepest = maxi(deepest, depth)
	if cell != _previous:
		_previous = cell
		_reveal(cell)
		if Game.depth_meters(depth) >= (200 if cave.continental else 40) and not Game.s.achievements.has("deep"):
			Game.achieve("deep")
	elif sight.needs_refresh(cave, elapsed, fauna.boss_active or fauna.aftermath.focus>0.0):
		_reveal(cell)
	near_cache = _closest_cache()


func _record_strata_seen() -> void:
	if ResourceLoader.exists("res://game/core/strata.gd"):
		var strata_mod = load("res://game/core/strata.gd")
		if strata_mod and strata_mod.has_method("record_seen"):
			strata_mod.record_seen(Game.s, cave, seen)


func _reveal(cell: Vector2i) -> void:
	sight.scan(cave, cell, seen, fauna.boss_active or fauna.aftermath.focus>0.0, elapsed,
		field_kit.lamp if field_kit and combat_tuning.is_empty() else 0, 2 if Inlays.tuned(Game.s,16) else int(Inlays.has(Game.s,16)))
	_record_strata_seen()
	if not _gate_prep_tip_shown and combat_tuning.is_empty() and not Game.s.boss_dead and not bool(Game.s.world.get("gate_prep_tip", false)) and cave.gate.y > 0:
		var gidx: int = cave.gate.y * cave.width + cave.gate.x + cave.half_width
		if gidx >= 0 and gidx < sight.visible.size() and sight.visible[gidx] != 0:
			_gate_prep_tip_shown = true
			Game.s.world["gate_prep_tip"] = true
			hint("古门圣殿将开启 · 攻击首领与地热气孔可获取氧气气泡", 3.6)


# Exposure is neither a melee strike nor a projectile. Never let it
# consume or refresh combat immunity, grant fuel, or interrupt movement.
func corrosion(amount:int,cause:String)->void:
	if amount<=0 or recovering or hp<=0:return
	hp=maxf(0.,hp-amount)
	if hp<=0:death_cause=cause
	# A prolonged swim should not flash as strongly as a heavy landing.
	_damage_flash(.10+.01*amount)
	var hue:=Color("c9ef69")
	view.burst(actor+FOOT,hue,5,24.)
	hud.float_text(actor+Vector2.UP*12,"-%d"%amount,hue)
	Sound.fx("hiss")


func major_combat()->bool:
	if fauna.boss_active or not fauna.free_guard.active.is_empty():return true
	if not reef.parts.has(3):return false
	var h=reef.parts[3]
	return h.active() and h.task.phase in ["pin","charge","ebb","siege"]


func hurt(amount: float, source: Vector2, cause: String) -> void:
	if invincible > 0.0 or recovering or hp <= 0.0:
		return
	if reflector.block(self,amount,source,cause):return
	invincible = 0.80
	if support.state.shield and major_combat() and cause not in ["高处坠落","熔岩灼伤","氧气耗尽"]:
		amount=support.reduce(amount)
		if not support.state.shield:
			view.ring(actor,Color("62f8d0"),32.,.35)
			Sound.fx("seal")
	var guard: float = weapon_stats().guard
	if guard>0.0 and amount>0.0:
		amount *= 1.0-guard
		view.ring(actor,Arsenal.TINT.ward,17.0,.26)
	suspended = false
	if Game.test_mode and "--damage-trace" in OS.get_cmdline_user_args():
		print("Impact ",snappedf(elapsed,.001)," · ",cause," · ",actor," · ",source," · ",amount," · ",hp)
	hp = maxf(0.0, hp - amount)
	if amount>0.0:
		_damage_flash()
		if keepsake==4 and jet_fuel<JET_CAPACITY and hp>0.0:
			jet_fuel=minf(JET_CAPACITY,jet_fuel+(.6 if tuned else .35))
			view.ring(actor,Color("ffa776"),18,.32)
	if not source.is_equal_approx(actor):
		vel += Vector2((1 if source.x < actor.x else -1) * 65, -58)
	if hp <= 0.0:
		death_cause = cause
	view.quake(2.5)
	view.burst(actor, Color("ff725d"), 7, 44.0)
	hud.float_text(actor + Vector2.UP * 9.0, "-%d" % roundi(amount), Color("ff846a"))
	Sound.fx("hurt")


func _damage_flash(strength:=.28)->void:
	if not is_inside_tree():return
	if not is_instance_valid(flash):
		flash=ColorRect.new()
		flash.name="DamageFlash"
		flash.mouse_filter=Control.MOUSE_FILTER_IGNORE
		flash.z_index=150
		flash.color=Color("ff1633")
		flash.size=Vector2(1440,810)
		add_child(flash)
	if _flash_tween and _flash_tween.is_valid():_flash_tween.kill()
	flash.modulate.a=strength if Game.settings.motion else strength*.32
	_flash_tween=create_tween()
	_flash_tween.tween_property(flash,"modulate:a",0.0,.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _die() -> void:
	if finished or card == "death":
		return
	Sound.stop_breath()
	var cargo: Dictionary = Game.s.bag.duplicate()
	if not cargo.is_empty():
		_store(actor, "lost", cargo)
		Game.s.bag.clear()
	Sound.music("silence")
	Sound.fx("death")
	sync_save()
	Game.save_game()
	show_card("death")


func hint(text: String, duration := 2.6) -> void:
	hint_text = text
	hint_time = duration


func surveyed(tile:Vector2i)->bool:
	if tile.y<0:return true
	if tile.y>cave.depth or absi(tile.x)>cave.half_width:return false
	if fauna.boss_active and absi(tile.x-cave.vault.x)<=9 and tile.y>=cave.gate.y and tile.y<=cave.vault.y+1:
		return true
	return seen[tile.y*cave.width+tile.x+cave.half_width]!=0

func _survey_pointer() -> void:
	if hud and not hud._active.is_empty():return
	var p := pointer()
	if not surveyed(tile_at(p)):return
	var pos: Vector2 = p - view.cam
	if pos.y > 232.0 or (pos.y < 38.0 and (pos.x < 104 or pos.x > 369)):
		return
	for foe in fauna.mobs:
		if foe.kind != "boss" and p.distance_squared_to(foe.p) < 121.0:
			hover_foe = foe
			return
	var cell := tile_at(p)
	if cell.y >= 0 and cave.solid(cell.x, cell.y):
		var reach_cell := find_tile((p - actor).normalized())
		if cell == reach_cell:
			hover_cell = cell
			surveying = false


func find_tile(direction: Vector2) -> Vector2i:
	if debris.buried>0.0:
		var pocket:=debris.cover(cave,actor,Tether.HALF)
		if pocket!=NONE:return pocket
	if direction.is_zero_approx():
		return NONE
	var previous := NONE
	for distance in range(2, int(REACH) + 1, 2):
		var cell := tile_at(actor + direction * distance)
		if previous != cell and cave.solid(cell.x, cell.y):
			return cell
		previous = cell
	return NONE


func _stash_drill_damage() -> void:
	if drill_cell != NONE and drill_part > 0.01 and cave.solid(drill_cell.x, drill_cell.y):
		var cur_kind := cave.tile(drill_cell.x, drill_cell.y)
		if _drill_material.is_empty() or cur_kind == _drill_material:
			tile_damage[drill_cell] = clampf(drill_part, 0.0, 0.99)
			_tile_damage_kind[drill_cell] = cur_kind


func _clear_tile_damage(cell: Vector2i) -> void:
	tile_damage.erase(cell)
	_tile_damage_kind.erase(cell)


func _cancel_drill_if_idle(mine: Vector2) -> void:
	if mine.is_zero_approx() or firing > 0.0:
		_stash_drill_damage()
		drill_cell = NONE
		drill_part = 0.0


func _drill(dt: float) -> void:
	if not aim.is_zero_approx():
		var tip_p := actor + aim * REACH
		if flora:
			flora.strike(self, actor, tip_p, false, false)
		if harvest:
			harvest.hit(self, actor, tip_p, false)
	var target := find_tile(aim)
	# A steel grate can span air or liquid. Stop the cutting ray at its
	# near face instead of sparking on a wall below it, or nothing at all.
	if field_kit and field_kit.cap<cave.depth and aim.y>0 and combat_tuning.is_empty():
		if target==NONE or target.y>field_kit.cap:
			var reach:float=(field_kit.cap*TILE-actor.y)/aim.y
			if reach>=0 and reach<=REACH:
				target=Vector2i(floori((actor.x+aim.x*reach)/TILE),field_kit.cap)
	var kind:=cave.tile(target.x,target.y) if target!=NONE else ""
	# A falling rock may replace a softer deposit under the same cursor.
	if target != drill_cell or kind != _drill_material:
		if target != drill_cell:
			_stash_drill_damage()
		else:
			_clear_tile_damage(target)
		drill_cell = target
		_drill_material = kind
		if target != NONE and cave.solid(target.x, target.y):
			if _tile_damage_kind.has(target) and _tile_damage_kind[target] != kind:
				_clear_tile_damage(target)
			drill_part = clampf(float(tile_damage.get(target, 0.0)), 0.0, 0.999)
		else:
			drill_part = 0.0
	hover_cell=target
	var cap_denied: bool = field_kit != null and target != NONE and not field_kit.allows(self, target, true)
	if not cap_denied and aim.y > 0.55 and rope.taut and rope.length >= rope.max_length - 2.0 and str(Game.s.get("mode", "")) == "story" and int(Game.s.get("gear", {}).get("rope", 1)) < 4 and elapsed >= _rope_warn_at:
		_rope_warn_at = elapsed + 3.0
		hint("牵引绳已达极限  ·  东西横探本层完成主线解锁更长绞盘", 2.6)
	if target==NONE:return
	var denied:bool=field_kit!=null and not field_kit.allows(self,target)
	var duration:float=impact.seconds(self,target,aim)
	var sealed:bool=kind=="gate" and int(Game.s.clues)<3
	impact.contact(self,target,kind,denied or sealed or duration<=0)
	if denied or sealed or duration<=0:
		drill_part=0.0
		_clear_tile_damage(target)
		if denied:return
		if sealed:
			hint("古门封印  ·  %d / 3" % int(Game.s.clues), 1.8)
		elif target.y==cave.gate.y and int(Game.s.clues)>=1 and absi(cave.gate.x-target.x)>2:
			var offset:=cave.gate.x-target.x
			hint("古门  %s %d 米" % ["→" if offset > 0 else "←", absi(offset)], 1.6)
		else:
			hint("基岩坚不可摧", 1.2)
		return
	if absf(aim.x)>.70 and Inlays.has(Game.s,10):duration/=1.45 if Inlays.tuned(Game.s,10) else 1.2
	if kind!="gate":duration/=Game.Rig.cutter(Game.s,aim)
	var column:=tile_at(actor).x
	if target.x!=column:duration/=Game.Rig.flank_cutter(Game.s,aim,kind,column-Game.s.site_x)
	drill_part+=dt/duration
	if drill_part>=1.0:
		_excavate(target, false, aim)
		rope.polish()
		drill_cell = NONE
		hover_cell = NONE
		drill_part = 0.0
	elif drill_part > 0.01:
		tile_damage[target] = clampf(drill_part, 0.0, 0.99)
		_tile_damage_kind[target] = kind


func _excavate(cell: Vector2i, blast: bool, aim:=Vector2.ZERO) -> void:
	if field_kit and not field_kit.allows(self,cell,blast):
		return
	var kind := cave.tile(cell.x, cell.y)
	if cave.hardness(cell.x, cell.y) < 0 or (kind == "gate" and int(Game.s.clues) < 3):
		return
	_clear_tile_damage(cell)
	var pos := center_of(cell)
	if kind == "gate":
		Sound.fx("seal")
		hint(fauna.gate_hint(), 2.4)
		cave.lift_pillars()
		for x in range(cave.gate.x - 2, cave.gate.x + 3):
			if cave.tile(x, cave.gate.y) == kind:
				_clear_tile_damage(Vector2i(x, cave.gate.y))
				cave.dig(x, cave.gate.y)
				view.burst(center_of(Vector2i(x, cave.gate.y)), Color("ffd964"), 12, 68)
	else:
		if cave.get("sites") != null:
			cave.get("sites").mined(self, cell, blast)
		cave.dig(cell.x, cell.y)
		if not blast:
			preload("res://game/core/crosscut.gd").drill(self,cell,kind,aim)
			current.sample(self,cell,kind,aim)
		if kind in Caverns.DEPOSITS:
			var previous:=Game.count(kind,true)
			award(kind, 1, pos)
			if not blast and Game.count(kind,true)>previous:
				preload("res://game/world/assay.gd").collect(self,cell,kind)
			if not blast and kind in ["ore","stone","crystal","chip","relic"]:
				_survey_seam(cell,kind)
				if kind=="crystal":fauna.free_guard.grant(self)
	Game.inc("mined")
	impact.shatter(self,cell,kind,blast)
	if not blast:
		view.quake(1.6 if kind in impact.HARD else 1.0)
		Sound.fx("break")


func _survey_seam(cell:Vector2i,kind:String)->void:
	# A drill can separate a mineral sample from a vein. Explosives,
	# impacts and drilling ordinary stone never yield geological blocks.
	var adjacent:=false
	for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		if cave.tile(cell.x+delta.x,cell.y+delta.y)==kind:
			adjacent=true
			break
	if not adjacent or cell.x==Game.s.site_x:return
	var region:=Habitats.zone_at(cell.x,cell.y,Game.cave_seed(),Game.s.climate)
	var variant:=int(absi(hash(Vector3i(cell.x,cell.y,Game.cave_seed())))%3)
	if region==14 and cell.y==cave.ceiling+11:
		var offset:=(cell.x-cave.gate.x)*signi(cave.gate.x)
		variant=0 if offset<=-5 else 2 if offset>=6 else 1
	var r:Dictionary=Game.Records.db().places[(region-1)*3+variant]
	var sampled:Dictionary=Game.s.world.get("samples",{})
	if sampled.get(r.id,0)==Game.s.day:return
	sampled[r.id]=Game.s.day
	Game.s.world["samples"]=sampled
	var discovered:=Game.Records.award(Game.s,r.id)
	award(r.oreId,1,center_of(cell))
	if discovered:Game.refresh_collection()

func summon_guard() -> bool:
	if Game.replay_sink:Track.emit(self,["key",KEY_4]) # DEV_REPLAY
	return fauna.free_guard.summon(fauna)


func cycle_guard() -> void:
	if Game.replay_sink:Track.emit(self,["key",KEY_5]) # DEV_REPLAY
	fauna.free_guard.cycle(self)


func enter_rift(room: Dictionary) -> bool:
	return fauna.free_guard.enter_rift(fauna, room)


func use_supply(id: String) -> void:
	if Game.replay_sink:Track.emit(self,["supply",id]) # DEV_REPLAY
	if finished or recovering or not card.is_empty() or _supply_cooldown > 0.0:
		return
	var supplies: Dictionary = Game.s.consumables
	if int(supplies.get(id, 0)) <= 0:
		hint(Game.item_name(id) + "已用尽", 1.4)
		Sound.fx("deny")
		return
	if (id == "med" and hp >= hp_max) or (id == "air" and oxygen >= air_max):
		hint("生命已满" if id == "med" else "氧气已满")
		Sound.fx("deny")
		return
	match id:
		"med":
			if repair_wait>0.0:
				hint("修复冷却  %.1f s"%repair_wait,.65)
				return
			if cave.continental:repair_wait=REPAIR_WAIT
			var amount := minf(hp_max - hp, ceilf(hp_max * 55.0 / 100.0)+((24. if Inlays.tuned(Game.s,4) else 12.) if Inlays.has(Game.s,4) else 0.))
			hp += amount
			hud.float_text(actor, "生命 +%d" % int(amount), Color("80efaa"))
			Sound.fx("pickup")
		"air":
			var amount := minf(air_max - oxygen, ceilf(air_max * 0.60)+((45. if Inlays.tuned(Game.s,6) else 20.) if Inlays.has(Game.s,6) else 0.))
			oxygen += amount
			hud.float_text(actor, "氧气 +%d" % roundi(amount), Color("89d9ff"))
			Sound.fx("pickup")
		"bomb":
			_spawn_bomb()
		_: return
	supplies[id] = int(supplies[id]) - 1
	if keepsake==7 and not lunch_used and id in ["med","air"]:
		lunch_used=true
		hp=minf(hp_max,hp+(24 if tuned else 12))
		oxygen=minf(air_max,oxygen+(40 if tuned else 20))
		view.ring(actor,Color("86ffe9"),31,.38)
		hud.float_text(actor+Vector2.UP*21,"昨日餐盒",Color("ffdb88"))
	_supply_cooldown = 0.24


func _spawn_bomb() -> void:
	var drop_down := _down_held or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var start: Vector2
	var launch_v: Vector2
	if drop_down:
		start = actor + Vector2(0.0, 3.0)
		if not _bomb_fits(start):
			start = actor
		launch_v = Vector2(vel.x * 0.20, 24.0)
	else:
		start = actor + Vector2(facing * 5.0, -3.0)
		if not _bomb_fits(start):
			start = actor
		launch_v = Vector2(facing * 86.0, -76.0) + vel * 0.25
	active_bombs.append({
		"p": start,
		"v": launch_v,
		"fuse": BOMB_FUSE,
		"max_fuse": BOMB_FUSE,
		"rot": 0.0,
		"grounded": false,
		"spark_t": 0.04,
		"tick_idx": 0,
	})
	if view != null:
		view.burst(start, Color("ffd278"), 4, 24)
	Sound.fx("whoosh")
	Sound.fx("hiss")


func _bomb_fits(p: Vector2) -> bool:
	var eps := 0.01
	var tl := Vector2i(((p - BOMB_HALF + Vector2.ONE * eps) / TILE).floor())
	var br := Vector2i(((p + BOMB_HALF - Vector2.ONE * eps) / TILE).floor())
	return not (
		cave.solid(tl.x, tl.y) or cave.solid(br.x, br.y)
		or cave.solid(tl.x, br.y) or cave.solid(br.x, tl.y)
	)


func _bomb_rail_step(p: Vector2, drop: float) -> float:
	if drop <= 0.0:
		return drop
	var best := drop
	var foot_y := p.y + BOMB_HALF.y
	if field_kit != null and cave != null and combat_tuning.is_empty():
		if int(field_kit.cap) < int(cave.depth):
			var cap_y := float(field_kit.cap) * TILE
			if foot_y <= cap_y + 2.0:
				best = minf(best, maxf(0.0, cap_y - foot_y))
	var saved_center: Vector2 = rope.center
	rope.center = Vector2(p.x, foot_y - FOOT.y)
	var r := best
	if mechanisms != null:
		r = clampf(float(mechanisms.rail(self, r)), 0.0, r)
	if lifeboat != null:
		r = clampf(float(lifeboat.rail(self, r)), 0.0, r)
	if depth_events != null:
		r = clampf(float(depth_events.rail(self, r)), 0.0, r)
	if saga != null:
		r = clampf(float(saga.rail(self, r)), 0.0, r)
	if wilds != null:
		r = clampf(float(wilds.rail(self, r)), 0.0, r)
	if reef != null:
		r = clampf(float(reef.rail(self, r)), 0.0, r)
	if convoy != null:
		r = clampf(float(convoy.rail(self, r)), 0.0, r)
	rope.center = saved_center
	return minf(best, r)


func _step_bombs(dt: float) -> void:
	if active_bombs.is_empty():
		return
	const TICK_MARKS := [2.0, 1.5, 1.0, 0.6, 0.3]
	for i in range(active_bombs.size() - 1, -1, -1):
		var b: Dictionary = active_bombs[i]
		var p: Vector2 = b.p
		var v: Vector2 = b.v
		var fluid := cave.fluid_at(p)
		var g_scale := float(mechanisms.gravity_scale(p)) if mechanisms != null else 1.0
		var grav := cave.gravity * g_scale
		if fluid != "air":
			var drag := 7.2 if fluid == "swamp" else 4.6
			v.y = (v.y + grav * 0.42 * dt) / (1.0 + drag * dt)
			v.x /= (1.0 + drag * dt)
		else:
			v.y = minf(v.y + grav * dt, 240.0)
		# Horizontal sweep & wall bounce
		var dx := v.x * dt
		if absf(dx) > 0.001:
			var nx := p + Vector2(dx, 0.0)
			if _bomb_fits(nx):
				p = nx
			else:
				var side := signf(dx)
				var edge := (nx.x + side * (BOMB_HALF.x - 0.01)) / TILE
				p.x = (floorf(edge) if dx > 0.0 else ceilf(edge)) * TILE - side * BOMB_HALF.x
				if absf(v.x) > 36.0:
					v.x = -v.x * 0.38
				else:
					v.x = 0.0
		# Vertical sweep against solid terrain + one-way bridges/safety-grates
		var dy := v.y * dt
		var hit_floor := false
		if absf(dy) > 0.001:
			var clamped_dy := _bomb_rail_step(p, dy) if dy > 0.0 else dy
			var on_rail := dy > 0.0 and clamped_dy < dy - 0.0001
			var ny := p + Vector2(0.0, clamped_dy)
			if _bomb_fits(ny):
				p = ny
				if on_rail:
					hit_floor = true
			else:
				var side_y := signf(clamped_dy)
				var edge_y := (ny.y + side_y * (BOMB_HALF.y - 0.01)) / TILE
				p.y = (floorf(edge_y) if clamped_dy > 0.0 else ceilf(edge_y)) * TILE - side_y * BOMB_HALF.y
				if clamped_dy > 0.0:
					hit_floor = true
				else:
					v.y = 0.0
		if hit_floor:
			if absf(v.y) > 48.0:
				v.y = -v.y * 0.28
				v.x *= 0.72
				Sound.fx("step")
			else:
				v.y = 0.0
				b.grounded = true
		else:
			b.grounded = false
		if b.grounded:
			v.x = move_toward(v.x, 0.0, 320.0 * dt)
		b.p = p
		b.v = v
		b.rot = float(b.get("rot", 0.0)) + v.x * dt * 0.09
		var fuse: float = maxf(0.0, float(b.fuse) - dt)
		b.fuse = fuse
		# Sizzling wick spark trail
		var spark_t: float = float(b.get("spark_t", 0.0)) - dt
		if spark_t <= 0.0:
			spark_t = 0.042 if fuse <= 0.85 else 0.085
			if view != null:
				var wick := p + Vector2(0.0, -5.8).rotated(float(b.rot))
				var scol := Color("ff6c4a") if fuse <= 0.85 else Color("ffd878")
				view.burst(wick, scol, 1, 22)
		b.spark_t = spark_t
		# Accelerating fuse countdown audio ticks
		var tidx: int = int(b.get("tick_idx", 0))
		while tidx < TICK_MARKS.size() and fuse <= TICK_MARKS[tidx]:
			if fuse > 0.0:
				Sound.fx("fuse_pop" if TICK_MARKS[tidx] <= 1.0 else "click")
			tidx += 1
		b.tick_idx = tidx
		if fuse <= 0.0:
			active_bombs.remove_at(i)
			_detonate_bomb(b)


func _detonate_bomb(b: Dictionary) -> void:
	var pos: Vector2 = b.p
	var center := tile_at(pos)
	for x in range(-2, 3):
		for y in range(-2, 3):
			if absi(x) + absi(y) <= 3:
				_excavate(center + Vector2i(x, y), true)
	rope.polish()
	fauna.explode(pos)
	if view != null:
		view.bomb_blast(pos, BOMB_RADIUS)
	Sound.fx("bomb")
	if drill_cell != NONE and not cave.solid(drill_cell.x, drill_cell.y):
		drill_cell = NONE


func _pack_bombs() -> Array:
	var out := []
	for b in active_bombs:
		out.append([
			float(b.p.x), float(b.p.y),
			float(b.v.x), float(b.v.y),
			float(b.fuse), float(b.get("rot", 0.0)),
		])
	return out


func _restore_bombs(rows: Array) -> void:
	active_bombs.clear()
	for row in rows:
		if not row is Array or row.size() != 6:
			continue
		var fuse := clampf(float(row[4]), 0.05, BOMB_FUSE)
		active_bombs.append({
			"p": Vector2(float(row[0]), float(row[1])),
			"v": Vector2(float(row[2]), float(row[3])),
			"fuse": fuse,
			"max_fuse": BOMB_FUSE,
			"rot": float(row[5]),
			"grounded": false,
			"spark_t": 0.04,
			"tick_idx": 0,
		})


func _discharge()->bool:
	var id:String=Game.s.weapon
	if Arsenal.Magazines.discharge(Game.s,id):return true
	if dry_click<=0.0 and Game.s.magazines[id].wait<=0.0:
		dry_click=1.5
		Sound.fx("deny")
	return false


func reload_weapon()->void:
	if Game.replay_sink:Track.emit(self,["reload"]) # DEV_REPLAY
	if finished or recovering or not card.is_empty():return
	if Arsenal.Magazines.reload_gun(Game.s,Game.s.weapon):
		Sound.fx("click")


func issue_ammo(source:String,pos:Vector2)->void:
	var ammo:=Arsenal.Magazines.salvage(Game.s,source)
	var y:=26.0+10.*(ammo.size()-1)
	for id in ammo:
		hud.float_text(pos-Vector2(0,y),"%s +%d"%[Arsenal.Magazines.FEEDS[id].name,ammo[id]],Arsenal.TINT[id])
		y-=10.0


func weapon_stats(id := "") -> Dictionary:
	if id.is_empty():id=Game.s.weapon
	return Arsenal.profile(Game.s,id,combat_tuning,projectiles.modes.has(id))


func mode_tip()->String:
	return projectiles.tip(Game.s.weapon)


func swap_weapon() -> void:
	if Game.replay_sink:Track.emit(self,["swap"]) # DEV_REPLAY
	if finished or recovering or not card.is_empty():
		return
	projectiles.cord.clear()
	Arsenal.swap(Game.s)
	Sound.fx("select")


func _store(at: Vector2, kind: String, items: Dictionary) -> void:
	var cell := tile_at(at)
	# Items dropped while jumping above the ground settle on the surface.
	cell.y = maxi(-1, cell.y)
	for entry in caches:
		if int(entry.x) == cell.x and int(entry.y) == cell.y and entry.kind == kind:
			for id in items:
				entry.items[id] = int(entry.items.get(id, 0)) + int(items[id])
			entry.day = int(Game.s.day)
			return
	caches.append({"x": cell.x, "y": cell.y, "day": int(Game.s.day), "kind": kind, "items": items.duplicate()})


func _closest_cache() -> int:
	var best := -1
	var best_score := INF
	for i in caches.size():
		var p := cache_pos(caches[i])
		var distance := actor.distance_to(p)
		if distance > 34.0:
			continue
		# When the diver frees space beside a lost bag, prefer the lost
		# cargo over instantly picking up what was just dropped.
		var tier := 0 if caches[i].items.has("core") else (1 if caches[i].kind == "lost" else 2)
		var score := tier * 40.0 + distance
		if score < best_score and rope.clear(actor, p, Vector2.ONE * 0.5):
			best = i
			best_score = score
	return best


func _carry(id: String, count: int, p: Vector2, from_flight := false) -> int:
	var taken := Game.carry(id, count)
	if taken > 0:
		if id == "relic":
			Game.achieve("relic")
		var label := "%s +%d" % [Game.item_name(id), taken]
		var col := Color(ORE_COLORS.get(id, "ffffff"))
		if view != null and Game.settings.motion and not from_flight:
			_spawn_loot_flight(id, p, label, col, taken)
		else:
			hud.float_text(p, label, col, true)
			Sound.fx("pickup")
	return taken


func _spawn_loot_flight(id: String, p: Vector2, label: String, col: Color, taken: int) -> void:
	var count := mini(taken, 4)
	var base_h := absi(hash(Vector3i(roundi(p.x * 10.0), roundi(p.y * 10.0), flying_loot.size() * 37 + hash(id))))
	for k in count:
		var h := absi(hash(Vector2i(base_h, k * 97 + 13)))
		var side := -1.0 if ((h + k) % 2 == 0) else 1.0
		var vx := side * lerpf(24.0, 48.0, float(h % 100) / 99.0)
		var vy := -lerpf(76.0, 114.0, float((h / 100) % 100) / 99.0)
		var trail: Array[Vector2] = [p]
		flying_loot.append({
			"id": id,
			"p": p,
			"vel": Vector2(vx, vy),
			"age": 0.0,
			"pop_dur": 0.22,
			"fly_dur": 0.36,
			"tint": col,
			"trail": trail,
			"curve_side": side,
			"label": label if k == 0 else "",
			"sound": k == 0,
		})


func award(id: String, count: int, p: Vector2) -> void:
	var remaining := count - _carry(id, count, p)
	if remaining <= 0:
		return
	_store(p, "stock", {id: remaining})
	if _full_time <= 0.0 or id == "core":
		_full_time = 3.0
		hint("背包已满  ·  %s留在原地" % Game.item_name(id), 2.2)
		Sound.fx("deny")


func drop_one(id: String, redraw:bool=true) -> void:
	if finished or recovering or hp <= 0.0:
		return
	if Game.replay_sink:Track.emit(self,["drop",id,redraw]) # DEV_REPLAY
	if card != "pack" or Game.count(id, true) <= 0:
		return
	Game.s.bag[id] = int(Game.s.bag[id]) - 1
	if int(Game.s.bag[id]) == 0:
		Game.s.bag.erase(id)
	_store(actor, "stock", {id: 1})
	near_cache = _closest_cache()
	sync_save()
	Sound.fx("back")
	if redraw:hud.rebuild_card()


func discard_item(id: String, qty: int = 1, redraw: bool = true) -> int:
	if finished or recovering or hp <= 0.0 or card != "pack" or qty <= 0:
		return 0
	var taken := 0
	if Game.Catalog.SUPPLIES.has(id):
		var cur := int(Game.s.consumables.get(id, 0))
		if cur <= 0:
			return 0
		taken = mini(cur, qty)
		Game.s.consumables[id] = cur - taken
	else:
		var cur := Game.count(id, true)
		if cur <= 0:
			return 0
		taken = mini(cur, qty)
		var left := cur - taken
		if left > 0:
			Game.s.bag[id] = left
		else:
			Game.s.bag.erase(id)
	sync_save()
	Sound.fx("back")
	if hud != null:
		hud.float_text(actor + Vector2(0.0, -18.0), "已丢弃 %s ×%d" % [Game.item_name(id), taken], Color("ff9e7d"))
	if redraw and hud != null:
		hud.rebuild_card()
	return taken


func drop_all(id: String, redraw: bool = true) -> int:
	var cur := int(Game.s.consumables.get(id, 0)) if Game.Catalog.SUPPLIES.has(id) else Game.count(id, true)
	if cur <= 0:
		return 0
	return discard_item(id, cur, redraw)


func collect_cache() -> void:
	if finished or recovering or hp <= 0.0:
		return
	if Game.replay_sink:Track.emit(self,["cache"]) # DEV_REPLAY
	near_cache = _closest_cache()
	if near_cache < 0:
		hint("附近没有物资", 1.2)
		return
	var entry: Dictionary = caches[near_cache]
	var p := cache_pos(entry)
	var contents: Dictionary = entry.items
	var total := 0
	var priority:Array=PRIORITY.duplicate()
	for extra in contents:
		if not priority.has(extra):
			priority.append(extra)
	for id in priority:
		if not contents.has(id):
			continue
		var count := int(contents[id])
		var taken := _carry(id, count, p)
		total += taken
		if taken == count:
			contents.erase(id)
		else:
			contents[id] = count - taken
	if total > 0 and entry.kind == "lost":
		Game.achieve("recover")
	if contents.is_empty():
		caches.remove_at(near_cache)
		hint("已收回 %d 件物资" % total)
	else:
		Sound.fx("deny")
		hint("背包空间不足", 1.8)
	near_cache = _closest_cache()
	sync_save()


# Fauna may expose a reservoir or undermine a roof without going through
# the player's harvesting logic. Veins and the guardian seal are protected.
func break_support(cell: Vector2i) -> bool:
	if not cave.can_break_support(cell.x, cell.y):
		return false
	var kind := cave.tile(cell.x, cell.y)
	_clear_tile_damage(cell)
	cave.dig(cell.x, cell.y)
	var p := center_of(cell)
	if actor.distance_squared_to(p) < 236.0 * 236.0:
		view.burst(p, Color(ORE_COLORS[kind]), 9, 57)
		if fauna.dens.ringing():Fauna.Dens.Voice.play(Fauna.Dens.Voice.FORGE,"break",p,actor,-4.)
		elif fauna.boss_active:Fauna.Voice.rock(Fauna.Voice.number(fauna.guardian),p,actor)
		else:Sound.fx("break", clampf((p.x - actor.x) / 225, -1.0, 1.0))
	rope.polish()
	return true


func _step_caches(dt: float) -> void:
	for entry in caches:
		var cx := int(entry.x)
		var cy := int(entry.y)
		if cy < 0 or cy >= cave.depth - 1 or cave.solid(cx, cy + 1):
			entry.erase("_fy")
			entry.erase("_vy")
			continue
		var vy := minf(240.0, float(entry.get("_vy", 0.0)) + cave.gravity * dt)
		var fy := float(entry.get("_fy", 0.0)) + vy * dt
		entry["_vy"] = vy
		while fy >= TILE:
			if cy >= cave.depth - 1 or cave.solid(cx, cy + 1):
				fy = 0.0
				vy = 0.0
				break
			fy -= TILE
			cy += 1
		entry.y = cy
		if cave.solid(cx, cy + 1):
			entry.erase("_fy")
			entry.erase("_vy")
		else:
			entry["_fy"] = fy


const DROP_PICKUP_RANGE := 54.0


func _drop_can_fit(id: String) -> bool:
	var uw := Game.unit_weight(id)
	var uv := Game.unit_volume(id)
	if uw <= 0.0 or uv <= 0:
		return false
	return (Game.attr("weight") - Game.weight()) + 0.0001 >= uw and (Game.attr("volume") - Game.volume()) >= uv


func _drop_pickup_range() -> float:
	var r := DROP_PICKUP_RANGE
	var active_gems: Array = preload("res://game/world/gems.gd").installed(Game.s, str(Game.s.get("weapon", "")))
	if "ore_magnet" in active_gems:
		r *= 2.15
	return r


func spawn_drop(id: String, qty: int, origin: Vector2, tint: Color = Color("ffd97d")) -> void:
	if id.is_empty() or qty <= 0:
		return
	var h := absi(hash(Vector3i(roundi(origin.x * 10.0), roundi(origin.y * 10.0), drops.size() * 73 + hash(id))))
	var side := -1.0 if (h % 2 == 0) else 1.0
	var vx := side * (22.0 + float(h % 28))
	var vy := -86.0 - float((h / 7) % 30)
	var start_p := origin + Vector2(0.0, -3.0)
	var trail: Array[Vector2] = [start_p]
	drops.append({
		"p": start_p,
		"vel": Vector2(vx, vy),
		"id": id,
		"qty": qty,
		"age": 0.0,
		"tint": tint,
		"trail": trail,
		"flying": false,
		"fly_age": 0.0,
		"curve_side": side,
	})
	if view:
		view.burst(origin, tint, 5, 28.0)


func _step_drops(dt: float) -> void:
	var fi := flying_loot.size() - 1
	while fi >= 0:
		var orb: Dictionary = flying_loot[fi]
		var age := float(orb.age) + dt
		orb.age = age
		var op: Vector2 = orb.p
		var pop_dur := float(orb.pop_dur)
		var fly_dur := float(orb.fly_dur)
		var otrail: Array = orb.trail
		var target := actor + Vector2(0.0, -3.0)
		var arrived := false
		if age < pop_dur:
			var ov: Vector2 = orb.vel
			ov.y = minf(240.0, ov.y + 310.0 * dt)
			var onx := op.x + ov.x * dt
			var ocx := tile_at(Vector2(onx, op.y))
			if cave.solid(ocx.x, ocx.y):
				ov.x = -ov.x * 0.45
			else:
				op.x = onx
			var ony := op.y + ov.y * dt
			var ocy := tile_at(Vector2(op.x, ony + (3.0 if ov.y >= 0.0 else -3.0)))
			if cave.solid(ocy.x, ocy.y):
				if ov.y > 0.0:
					op.y = float(ocy.y) * TILE - 3.0
					ov.y = -ov.y * 0.35
				else:
					ov.y = 0.0
			else:
				op.y = ony
			orb.vel = ov
		else:
			var fly_u := clampf((age - pop_dur) / maxf(0.01, fly_dur), 0.0, 1.0)
			var to_target := target - op
			var odist := to_target.length()
			if odist <= 7.0 or age >= 0.80:
				arrived = true
			else:
				var dir := to_target / odist
				var perp := Vector2(-dir.y, dir.x) * float(orb.curve_side)
				var speed := lerpf(145.0, 410.0, fly_u)
				var step_vec := dir * speed * dt + perp * (1.0 - fly_u) * 52.0 * dt
				if step_vec.length() >= odist - 2.0:
					op = target
					arrived = true
				else:
					op += step_vec
		if otrail.is_empty() or Vector2(otrail[-1]).distance_squared_to(op) > 0.25:
			otrail.append(op)
			if otrail.size() > 9:
				otrail.pop_front()
		orb.p = op
		if arrived or age >= 0.80:
			var tint: Color = orb.tint
			if view != null:
				view.ring(actor, tint, 14.0, 0.22)
				view.burst(actor, tint, 4, 28.0)
			if bool(orb.sound):
				Sound.fx("pickup")
			var lbl := str(orb.label)
			if not lbl.is_empty() and hud != null:
				hud.float_text(actor + Vector2(0.0, -14.0), lbl, tint, true)
			flying_loot.remove_at(fi)
		fi -= 1
	if drops.is_empty():
		return
	var pickup_range := _drop_pickup_range()
	var magnet_target := actor + Vector2(0.0, -3.0)
	var has_cap_bridge := field_kit != null and int(field_kit.cap) < int(cave.depth) and combat_tuning.is_empty()
	var cap_y := float(field_kit.cap) * TILE if has_cap_bridge else INF
	var i := drops.size() - 1
	while i >= 0:
		var drop: Dictionary = drops[i]
		drop.age = float(drop.age) + dt
		var p: Vector2 = drop.p
		var v: Vector2 = drop.vel
		var item_id := str(drop.id)
		var flying: bool = bool(drop.get("flying", false))
		var dist := p.distance_to(magnet_target)
		if hp <= 0.0 or recovering:
			flying = false
		elif flying:
			if not _drop_can_fit(item_id):
				flying = false
				drop["fly_age"] = 0.0
		elif float(drop.age) >= 0.22 and dist <= pickup_range:
			if _drop_can_fit(item_id):
				flying = true
				drop["fly_age"] = 0.0
			elif dist <= 16.0 and _full_time <= 0.0:
				_full_time = 2.6
				hint("背包已满  ·  %s留在原地" % Game.item_name(item_id), 2.0)
				Sound.fx("deny")
		drop["flying"] = flying
		if flying:
			var fly_age := float(drop.get("fly_age", 0.0)) + dt
			drop["fly_age"] = fly_age
			var fly_u := clampf(fly_age / 0.30, 0.0, 1.0)
			var to_target := magnet_target - p
			var cur_dist := to_target.length()
			if cur_dist <= 7.5:
				p = magnet_target
			else:
				var dir := to_target / cur_dist
				var cside := float(drop.get("curve_side", 1.0))
				var perp := Vector2(-dir.y, dir.x) * cside
				var pull_speed := lerpf(155.0, 410.0, fly_u)
				var step_vec := dir * pull_speed * dt + perp * (1.0 - fly_u) * 44.0 * dt
				if step_vec.length() >= cur_dist - 2.0:
					p = magnet_target
				else:
					p += step_vec
			v = Vector2.ZERO
			if p.distance_to(magnet_target) <= 7.5:
				var need := int(drop.qty)
				var taken := _carry(item_id, need, p, true)
				if taken >= need:
					if view != null:
						view.ring(actor, drop.tint, 14.0, 0.22)
						view.burst(actor, drop.tint, 4, 28.0)
					drops.remove_at(i)
					i -= 1
					continue
				elif taken > 0:
					drop.qty = need - taken
					drop["flying"] = false
				else:
					drop["flying"] = false
					if _full_time <= 0.0:
						_full_time = 2.6
						hint("背包已满  ·  %s留在原地" % Game.item_name(item_id), 2.0)
						Sound.fx("deny")
		else:
			# Gravity & cave floor / safety-bridge bounce until resting on ground
			v.y = minf(220.0, v.y + cave.gravity * 0.72 * dt)
			var next_x := p.x + v.x * dt
			var cx := tile_at(Vector2(next_x, p.y))
			if cave.solid(cx.x, cx.y):
				v.x = -v.x * 0.45
			else:
				p.x = next_x
			var next_y := p.y + v.y * dt
			var landed := false
			var floor_y := INF
			if v.y >= 0.0:
				var cy := tile_at(Vector2(p.x, next_y + 4.0))
				if cave.solid(cy.x, cy.y):
					floor_y = float(cy.y) * TILE - 4.0
					landed = true
				if has_cap_bridge and p.y + 4.0 <= cap_y + 2.0 and next_y + 4.0 >= cap_y:
					var bridge_y := cap_y - 4.0
					if not landed or bridge_y < floor_y:
						floor_y = bridge_y
						landed = true
			if landed:
				p.y = floor_y
				if absf(v.y) > 42.0:
					v.y = -v.y * 0.34
					v.x *= 0.65
				else:
					v.y = 0.0
					v.x *= exp(-dt * 12.0)
					if absf(v.x) < 1.0:
						v.x = 0.0
			else:
				var top_c := tile_at(Vector2(p.x, next_y - 4.0))
				if v.y < 0.0 and cave.solid(top_c.x, top_c.y):
					v.y = 0.0
				else:
					p.y = next_y
		var dtrail: Array = drop.get("trail", [])
		if not drop.has("trail"):
			dtrail = []
			drop["trail"] = dtrail
		if not flying and v.length_squared() < 1.0:
			if dtrail.size() > 1:
				dtrail.pop_front()
		elif dtrail.is_empty() or Vector2(dtrail[-1]).distance_squared_to(p) > 0.25:
			dtrail.append(p)
			if dtrail.size() > 9:
				dtrail.pop_front()
		drop.p = p
		drop.vel = v
		i -= 1


func _step_terrain(dt: float) -> void:
	var events := cave.step(dt)
	debris.tick(self,dt)
	ambience.events(self,events)
	shops.tick(self,dt)
	_step_caches(dt)
	_step_drops(dt)
	if cave.get("sites") != null:
		cave.get("sites").tick(self,dt)
	if not tile_damage.is_empty():
		for dmg_cell: Vector2i in tile_damage.keys():
			if not cave.solid(dmg_cell.x, dmg_cell.y):
				_clear_tile_damage(dmg_cell)
	if events.is_empty():
		return
	var settled := false
	var opened := false
	var breaking := false
	var landing := false
	var dust := 0
	for e in events:
		var i: int = e[1]
		var cell := Vector2i(i % cave.width - cave.half_width, i / cave.width)
		var p := center_of(cell)
		var kind: String = e[2]
		var near := absf(p.x - actor.x) < 264.0 and absf(p.y - actor.y) < 169.0
		var heavy := kind == "dense"
		match e[0]:
			"crack":
				_clear_tile_damage(cell)
				opened = true
				if near and dust < 24:
					dust += 1
					view.burst(p + Vector2(0, 7), Color("e7c58d"), 3, 23.0)
					breaking = true
			"fall":
				_clear_tile_damage(cell)
				if flora:
					flora.crush(self, cell)
				debris.contact(self,cell,kind,p,e[3])
			"steam","fume":
				_clear_tile_damage(cell)
				settled=true
			"splash":
				if near:
					debris.plume(p,kind,true,e[3])
					if not landing:Sound.fx("splash")
			"land":
				_clear_tile_damage(cell)
				settled = settled or heavy or kind=="sand"
				if near:
					landing = true
					if cave.fluid_level(cell.x,cell.y)==0 and dust<24:
						debris.plume(p+Vector2(0,8),kind)
					if dust < 32:
						dust += 1
						var tint := Color("9adce5" if heavy else "e2ab81")
						if cave.fluid_level(cell.x, cell.y) > 0:
							tint = Color("89eceb")
						view.burst(p + Vector2(0, 7), tint, 8 if heavy else 13, 67.0)
						if heavy:
							view.ring(p, Color("bdfcff"), 22, 0.25)
	if breaking:
		Sound.fx("break")
		view.quake(1.0)
	if landing:
		view.quake(1.9 if settled else 1.1)
		Sound.fx("step" if settled else "dig")
	if settled:
		_secure_occupants()
	elif opened:
		rope.polish()


func _nearest_gap(origin: Vector2i, body := Vector2(6, 7)) -> Vector2:
	# Search the perimeter of increasing diamonds, preferring the top of a
	# newly landed stone. Caches and creatures must never end up inside it.
	for radius in range(1, cave.depth + 3):
		for x in range(-radius, radius + 1):
			var extent := radius - absi(x)
			for delta in [-extent, extent]:
				var cell := origin + Vector2i(x, delta)
				if cell.y < -1 or cave.solid(cell.x, cell.y):
					continue
				var p := center_of(cell)
				var lo := tile_at(p - body + Vector2.ONE * 0.01)
				var hi := tile_at(p + body - Vector2.ONE * 0.01)
				var legal := true
				for xx in range(lo.x, hi.x + 1):
					for yy in range(lo.y, hi.y + 1):
						if cave.solid(xx, yy):
							legal = false
							break
					if not legal:
						break
				if legal:
					return p
	return rope.anchor


func _secure_occupants() -> void:
	debris.settle(self)
	var nudged := rope.reroute_in_place()
	if not rope.fits(actor):
		rope.center = _nearest_gap(tile_at(actor), Tether.HALF)
		rope.polish()
		nudged = true
	if nudged:
		vel = Vector2.ZERO
		suspended = false
		climbing = false
		_braked = rope.length < 0.01 and not rope.is_reanchored()
	for entry in caches:
		var cell := Vector2i(int(entry.x), int(entry.y))
		if cave.solid(cell.x, cell.y):
			var free := tile_at(_nearest_gap(cell))
			entry.x = free.x
			entry.y = free.y
	for mob in fauna.mobs:
		if mob.has("field_boss"):continue # Its chase reacquires open ground.
		if debris.cover(cave,mob.p,Vector2(6,7))!=NONE:continue
		var body := Vector2(25, 27) if mob.kind == "boss" else Vector2(6, 7)
		var a := tile_at(mob.p - body + Vector2.ONE * 0.01)
		var b := tile_at(mob.p + body - Vector2.ONE * 0.01)
		if cave.solid(a.x, a.y) or cave.solid(a.x, b.y) or cave.solid(b.x, a.y) or cave.solid(b.x, b.y):
			mob.p = _nearest_gap(tile_at(mob.p), body)
			mob.vel = Vector2.ZERO

func issue_gem(cell:Vector2i,_culture:int)->void:
	if not cave.continental:return
	var piece:Dictionary=cave.sites.pieces.get(cell,{})
	if piece.get("kind")!="chest":return
	var room:Dictionary=cave.sites.rooms[piece.which]
	var band:=Arsenal.Gems.band(cell.y)
	if band.is_empty() or not room.state.open:return
	var before:=Arsenal.Gems.seals(Game.s.world,band).size()
	var id:=Arsenal.Gems.unseal(Game.s,room)
	var p:=center_of(cell)
	if id=="relic":
		award("relic",1,p)
	elif not id.is_empty():
		view.burst(p,Arsenal.Gems.TINT[id],13,42)
		hud.float_text(p+Vector2.UP*35,Arsenal.Gems.LABELS[id]+" +1",Arsenal.Gems.TINT[id])
		Game.log_line("遗迹宝石 · "+Arsenal.Gems.LABELS[id])
	elif Arsenal.Gems.seals(Game.s.world,band).size()>before:
		hud.float_text(p+Vector2.UP*35,"解封印记 +1",Color("ffda80"))
		Game.log_line(Arsenal.Gems.ruin_hint(Game.s.world,cell.y))
		return
