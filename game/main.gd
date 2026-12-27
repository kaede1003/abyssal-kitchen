extends Control

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const Menu = preload("res://game/ui/menu.gd")
const DemoFinale = preload("res://game/ui/demo_finale.gd")
const SCENES := {
	"splash":"res://game/screen/splash.gd",
	"title":"res://game/screen/title.gd",
	"intro":"res://game/screen/comic.gd",
	"base":"res://game/screen/camp.gd",
	"dive":"res://game/world/expedition.gd",
	"dinner":"res://game/food/dinner.gd",
	"ending":"res://game/screen/comic.gd",
	"credits":"res://game/screen/credits.gd",
	"space":"res://game/screen/chart.gd",
	"landing":"res://game/screen/comic.gd",
}

var pad:=preload("res://game/ui/controller.gd").new()
var screen: Control
var phase := "title"
var menu: Control
var credits_view: Control
var credits_owns_pause := false
var demo_finale_view: Control
var demo_owns_pause := false
var curtain: ColorRect
var dive_loader: Control
var displayed_toast: Panel
var queue: Array[String] = []
var last_save := 0.0
var changing := false
var running := false
# Focus suspension owns only the pause it acquired. Never dismiss the
# player's own menu or settings on focus return.
var focus_hold:=false
var _stale_pause:=0.
var focus_indicator:Control
var away_seconds:=0.
var save_on_suspend:=false
var steam_overlay_hold:=false
var replay # DEV_REPLAY


class DiveLoader extends Control:
	const CARD := Rect2(430, 248, 580, 294)
	const BAR := Rect2(478, 434, 484, 22)
	const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
	var progress := 0.0
	var _clock := 0.0
	var _title: Label
	var _stage: Label
	var _percent: Label
	var _tip: Label

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		process_mode = Node.PROCESS_MODE_ALWAYS
		_title = UI.label(self, "正在下潜 · 深渊勘探", Rect2(CARD.position.x + 28, CARD.position.y + 114, CARD.size.x - 56, 34), 25, UI.GOLD, UI.CENTER)
		_stage = UI.label(self, "正在校准深渊坐标...", Rect2(BAR.position.x, BAR.position.y - 36, BAR.size.x - 86, 28), 18, UI.MINT, HORIZONTAL_ALIGNMENT_LEFT)
		_percent = UI.label(self, "0%", Rect2(BAR.position.x + BAR.size.x - 84, BAR.position.y - 36, 84, 28), 20, UI.GOLD, UI.RIGHT)
		_tip = UI.label(self, "W 键喷气背包  ·  空格跳跃  ·  R 键返航  ·  左键或 J 键钻探", Rect2(CARD.position.x + 24, BAR.position.y + 40, CARD.size.x - 48, 24), 14, UI.DIM, UI.CENTER)
		for lbl in [_title, _stage, _percent, _tip]:
			lbl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED

	func set_stage(pct: float, caption: String) -> void:
		progress = clampf(pct, 0.0, 1.0)
		if is_instance_valid(_stage):
			_stage.text = caption
		if is_instance_valid(_percent):
			_percent.text = "%d%%" % roundi(progress * 100.0)
		queue_redraw()

	func _process(delta: float) -> void:
		if not visible:
			return
		_clock += delta
		queue_redraw()

	func _draw() -> void:
		# Warm deep umber-sepia expedition lantern gradient.
		var bg_pts := PackedVector2Array([Vector2(0, 0), Vector2(1440, 0), Vector2(1440, 810), Vector2(0, 810)])
		var bg_cols := PackedColorArray([Color("21150c"), Color("21150c"), Color("110a05"), Color("110a05")])
		draw_polygon(bg_pts, bg_cols)
		var pulse := 0.5 + 0.5 * sin(_clock * 3.1)
		var card_center := CARD.get_center()
		# Soft warm lantern aura behind central parchment sheet.
		var aura_r := 420.0 + 18.0 * pulse
		draw_texture_rect(SOFT_GLOW, Rect2(card_center + Vector2(-aura_r, -aura_r - 16.0), Vector2(aura_r * 2.0, aura_r * 2.0)), false, Color("c48a3c", 0.18 + 0.05 * pulse))
		var warm_r := 250.0 + 12.0 * pulse
		draw_texture_rect(SOFT_GLOW, Rect2(card_center + Vector2(-warm_r, -warm_r - 30.0), Vector2(warm_r * 2.0, warm_r * 2.0)), false, Color("f0be63", 0.14 + 0.05 * pulse))
		# Drifting warm lantern dust motes.
		for i in 22:
			var mx := fposmod(float(i * 197 + 63) + sin(_clock * 0.65 + float(i)) * 18.0, 1440.0)
			var my := fposmod(float(i * 113 + 41) - _clock * (14.0 + float(i % 5) * 4.0), 810.0)
			var ma := 0.16 + 0.22 * (0.5 + 0.5 * sin(_clock * 2.2 + float(i) * 1.4))
			var mc := Color("7ad9c4", ma) if i % 2 == 0 else Color("f2ca78", ma)
			draw_circle(Vector2(mx, my), 1.6 + float(i % 3) * 0.55, mc)
		# Hand-drawn aged parchment diving ledger panel.
		Ink.ConsolePlate.draw_plate(self, CARD, 0.98)
		# Pulsing brass drill / abyssal lantern emblem at top center of parchment card.
		var emblem := Vector2(720.0, CARD.position.y + 62.0)
		var er := 48.0 + 5.0 * pulse
		draw_texture_rect(SOFT_GLOW, Rect2(emblem - Vector2(er, er), Vector2(er * 2.0, er * 2.0)), false, Color("d49238", 0.22 + 0.07 * pulse))
		draw_arc(emblem, 26.0, _clock * 1.35, _clock * 1.35 + PI * 1.15, 28, Color("16695e", 0.78), 2.2, true)
		draw_arc(emblem, 26.0, _clock * 1.35 + PI * 1.35, _clock * 1.35 + TAU - 0.2, 20, Color("9a520d", 0.85), 2.2, true)
		draw_arc(emblem, 18.5, -_clock * 1.8, -_clock * 1.8 + PI * 1.35, 24, Color("7d562d", 0.65), 1.5, true)
		# Lantern brass cap & glowing drill-lantern core.
		draw_rect(Rect2(emblem + Vector2(-9, -15), Vector2(18, 4)), Color("8c5d23"))
		draw_circle(emblem + Vector2(0, -1), 10.5, Color("2b1b0e"))
		draw_circle(emblem + Vector2(0, -1), 8.2, Color("269a8b").lerp(Color("e8a63c"), 0.45 + 0.35 * pulse))
		draw_circle(emblem + Vector2(-2, -3), 3.0, Color("fff8e2", 0.92))
		# Downward brass drill chevron under the lantern.
		var drill_y := 13.0 + sin(_clock * 5.2) * 1.6
		var tri := PackedVector2Array([
			emblem + Vector2(-8.0, drill_y),
			emblem + Vector2(8.0, drill_y),
			emblem + Vector2(0.0, drill_y + 11.0),
		])
		draw_colored_polygon(tri, Color("c47d24"))
		draw_polyline(PackedVector2Array([tri[0], tri[2], tri[1]]), Color("5e3a16", 0.9), 1.4, true)
		# Recessed vellum progress groove with botanical-teal to honey-amber fill.
		draw_style_box(UI.box(Color("e2cfa9"), Color("7d5830"), 6, 2), BAR)
		var inner := BAR.grow(-3.0)
		var fill_w := inner.size.x * progress
		if fill_w > 1.0:
			var f_rect := Rect2(inner.position, Vector2(fill_w, inner.size.y))
			var left_col := Color("1c8276")
			var right_col := Color("2ca392").lerp(Color("d98c26"), clampf(progress * 1.05, 0.2, 1.0))
			var pts := PackedVector2Array([
				f_rect.position,
				Vector2(f_rect.end.x, f_rect.position.y),
				f_rect.end,
				Vector2(f_rect.position.x, f_rect.end.y),
			])
			var cols := PackedColorArray([left_col, right_col, right_col.darkened(0.14), left_col.darkened(0.14)])
			draw_polygon(pts, cols)
			draw_rect(Rect2(f_rect.position, Vector2(fill_w, 3.0)), Color("fff8df", 0.45))
			var sweep := fposmod(_clock * 1.15, 1.45) - 0.2
			var sx := f_rect.position.x + sweep * inner.size.x
			var sw := 58.0
			var clip_l := maxf(f_rect.position.x, sx)
			var clip_r := minf(f_rect.end.x, sx + sw)
			if clip_r > clip_l:
				draw_rect(Rect2(clip_l, f_rect.position.y, clip_r - clip_l, f_rect.size.y), Color("fff9e8", 0.26))
			var tip := Vector2(f_rect.end.x, f_rect.position.y + f_rect.size.y * 0.5)
			draw_circle(tip, 9.0, Color("e3a545", 0.28 + 0.10 * pulse))
			draw_circle(tip, 4.2, Color("fff7db", 0.85))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Game.PlayClock.eligible(self):Game.play_clock=Game.PlayClock.new()
	get_tree().auto_accept_quit = false
	get_window().focus_entered.connect(_focus_returned)
	# Godot 4.7.2 Linux release fails to detach signals from embedded PopupPanels.
	if OS.has_feature("linux") and OS.has_feature("release") and DisplayServer.get_name() == "X11":
		get_window().gui_embed_subwindows = false
	theme = UI.make_theme()
	get_window().min_size = Vector2i(960,540)
	Engine.max_fps = 60
	Game.apply_levels()
	if not Game.test_mode and not "--resolution" in OS.get_cmdline_args():
		Game.apply_display()
		Game.call_deferred("apply_display")
	Game.phase_changed.connect(transition)
	Game.menu_requested.connect(show_menu)
	Game.toast.connect(_queue_toast)
	if Steam:
		Steam.overlay_toggled.connect(_steam_overlay_toggled)
		Steam.steam_shutdown.connect(quit_game.bind(true))
	curtain = UI.swatch(self,UI.RECT,Color("140d07"))
	curtain.z_index = 90
	curtain.visible = false
	add_child(pad)
	if _should_skip_splash():
		_mount("title")
	else:
		_mount("splash")
		if is_instance_valid(screen) and screen.has_signal("finished"):
			screen.finished.connect(_on_splash_finished, CONNECT_ONE_SHOT)
	running = true
	# DEV_REPLAY_BEGIN
	replay=preload("res://game/replay/deck.gd").new()
	add_child(replay)
	replay.setup(self)
	# DEV_REPLAY_END


func _should_skip_splash() -> bool:
	if Game.test_mode or DisplayServer.get_name() == "headless":
		return true
	var args: PackedStringArray = OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	for arg in args:
		# DEV_REPLAY_BEGIN
		if arg == "--skip-splash" or arg == "--verify-replay" or arg.begins_with("--replay="):
		# DEV_REPLAY_ELSE
		# if arg == "--skip-splash":
		# DEV_REPLAY_END
			return true
	return false


func _on_splash_finished() -> void:
	if phase != "splash" or changing:
		return
	_mount("title")
	curtain.visible = true
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.modulate.a = 1.0
	var fade := 0.24 if Game.settings.motion else 0.04
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(curtain, "modulate:a", 0.0, fade)
	tw.tween_callback(func() -> void:
		if not changing:
			curtain.visible = false
	)


func _mount(to: String, prebuilt_cave = null) -> void:
	if replay:replay.mounting(to) # DEV_REPLAY
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	phase = to
	if phase in ["ending", "credits", "splash"]:
		queue.clear()
		clear_active_toast()
	elif is_instance_valid(displayed_toast):
		displayed_toast.position.y = _toast_y()
	var source: Script = load(SCENES[phase])
	screen = source.new()
	if to == "dive" and prebuilt_cave != null and screen.has_method("attach_prebuilt_cave"):
		screen.attach_prebuilt_cave(prebuilt_cave)
	screen.process_mode = Node.PROCESS_MODE_PAUSABLE
	screen.name = "PlayScreen"
	if to in ["dive", "base"]: screen.pad = pad
	UI.place(self,screen,UI.RECT)
	move_child(screen,0)
	last_save = 0.0
	if replay:replay.mounted() # DEV_REPLAY
	var music_cue := "silence" if phase == "splash" else ("space" if phase in ["ending","landing"] else phase)
	Sound.music(music_cue)
	if Steam:
		Steam.update_presence("title" if phase == "splash" else phase, Game.s if Game.playing else {})

func clear_active_toast() -> void:
	if is_instance_valid(displayed_toast):
		displayed_toast.hide()
		displayed_toast.queue_free()
		displayed_toast = null

func transition(to: String) -> void:
	# DEV_REPLAY_BEGIN
	if Game.replay_playing or changing:
		return
	# DEV_REPLAY_ELSE
	# if changing:
	# 	return
	# DEV_REPLAY_END
	_focus_returned()
	changing = true
	if Game.play_clock:Game.play_clock.flush()
	pad.clear()
	if is_instance_valid(credits_view):
		close_credits()
	if is_instance_valid(menu):
		close_menu()
	if is_instance_valid(screen):
		screen.process_mode = Node.PROCESS_MODE_DISABLED
	if to == "dive":
		_transition_to_dive()
		return
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	curtain.visible = true
	curtain.modulate.a = 0.0
	var time := 0.18 if Game.settings.motion else 0.04
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(curtain,"modulate:a",1.0,time)
	tween.tween_callback(_mount.bind(to))
	tween.tween_property(curtain,"modulate:a",0.0,time+0.04)
	tween.tween_callback(_done)

func _transition_to_dive() -> void:
	if not is_instance_valid(dive_loader):
		dive_loader = DiveLoader.new()
		dive_loader.z_index = 95
		dive_loader.process_mode = Node.PROCESS_MODE_ALWAYS
		UI.place(self, dive_loader, UI.RECT, Control.MOUSE_FILTER_STOP)
	curtain.visible = false
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dive_loader.set_stage(0.05, "正在校准深渊坐标...")
	dive_loader.visible = true
	dive_loader.mouse_filter = Control.MOUSE_FILTER_STOP
	dive_loader.modulate.a = 0.0
	var fade_in := 0.14 if Game.settings.motion else 0.03
	var tw_in := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_in.tween_property(dive_loader, "modulate:a", 1.0, fade_in)
	await tw_in.finished
	if not is_inside_tree():
		return
	var tree := get_tree()
	await tree.process_frame
	if not is_inside_tree():
		return
	var prebuilt = null
	if Game.s.has("world"):
		var CavernsScript = preload("res://game/world/caverns.gd")
		prebuilt = CavernsScript.new()
		var on_progress := func(pct: float, caption: String) -> void:
			if is_instance_valid(dive_loader):
				dive_loader.set_stage(pct, caption)
		await prebuilt.setup_async(
			Game.cave_seed(),
			int(Game.s.get("biome", 0)),
			int(Game.s.get("day", 1)),
			Game.s.world,
			str(Game.s.get("warden", "")),
			tree,
			on_progress,
			false
		)
		if not is_inside_tree():
			return
	if is_instance_valid(dive_loader):
		dive_loader.set_stage(0.95, "视觉图集与视野初始化...")
	await tree.process_frame
	if not is_inside_tree():
		return
	_mount("dive", prebuilt)
	if is_instance_valid(dive_loader):
		dive_loader.set_stage(1.0, "准备就绪！")
	await tree.process_frame
	if not is_inside_tree():
		return
	var fade_out := 0.22 if Game.settings.motion else 0.04
	var tw_out := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_out.tween_property(dive_loader, "modulate:a", 0.0, fade_out)
	await tw_out.finished
	if not is_inside_tree():
		return
	if is_instance_valid(dive_loader):
		dive_loader.visible = false
		dive_loader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_done()

func _done() -> void:
	changing = false
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.visible = false
	if is_instance_valid(dive_loader):
		dive_loader.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dive_loader.visible = false
	if Game.playing and phase!=Game.s.phase:
		transition(Game.s.phase)

func _queue_toast(message: String) -> void:
	# DEV_REPLAY_BEGIN
	if message.is_empty() or Game.replay_playing or phase in ["ending", "credits", "splash"]:
		return
	# DEV_REPLAY_ELSE
	# if message.is_empty() or phase in ["ending", "credits", "splash"]:
	# 	return
	# DEV_REPLAY_END
	if queue.size()>3:
		queue.pop_front()
	queue.push_back(message)

func _toast_blocked() -> bool:
	if phase in ["ending", "credits", "splash"]:
		return true
	if phase == "base" and is_instance_valid(screen):
		if str(screen.get("modal_id")) in ["story_comic", "tutorial_mask"]:
			return true
	return false

func _toast_y() -> int:
	# Keep notices clear of the chalkboard and orbital radio, including
	# an achievement still fading out as the player switches scenes.
	if phase=="dinner":return 118
	return 84 if phase in ["base","dive","space"] else 28

func _show_toast() -> void:
	var message: String = queue.pop_front()
	var w := clampf(UI.FONT.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+70,218,1070)
	var y := _toast_y()
	displayed_toast = UI.panel(self,Rect2(720-w/2,y,w,44),Color("faf1dcfa"),Color("7d5830"),8)
	displayed_toast.z_index = 65
	UI.label(displayed_toast,message,Rect2(8,0,w-16,44),19,UI.MINT,UI.CENTER)
	var tw := create_tween()
	displayed_toast.modulate.a=0
	tw.tween_property(displayed_toast,"modulate:a",1,0.12)
	tw.tween_interval(1.68 if queue.is_empty() else 1.08)
	tw.tween_property(displayed_toast,"modulate:a",0,0.18)
	tw.tween_callback(displayed_toast.queue_free)

func checkpoint() -> bool:
	if Game.replay_playing:return true # DEV_REPLAY
	if Game.play_clock:Game.play_clock.flush()
	if not Game.playing:
		return true
	if is_instance_valid(screen) and not changing and screen.has_method("sync_save"):
		screen.sync_save()
	last_save = 0.0
	return Game.save_game()

# Captured chapters and normal play both advance in fixed steps. Sitting
# at a shaft is still planet time, pausing the game stops the sky.
func _sky_step() -> int:
	if phase == "base" and is_instance_valid(screen):
		if bool(screen.get("time_paused")):
			return 0
		if is_instance_valid(screen.get("overlay")):
			return 0
		return 2 if int(screen.get("time_speed")) >= 2 else 1
	return 1


func _physics_process(_dt:float)->void:
	# DEV_REPLAY_BEGIN
	if Game.playing and not Game.replay_playing and not get_tree().paused and phase==Game.s.phase:
		var step := _sky_step()
		if step > 0:
			Game.PlanetSky.advance(Game.s, step)
	# DEV_REPLAY_ELSE
	# if Game.playing and not get_tree().paused and phase==Game.s.phase:
	# 	var step := _sky_step()
	# 	if step > 0:
	# 		Game.PlanetSky.advance(Game.s, step)
	# DEV_REPLAY_END


func _process(delta: float) -> void:
	if focus_hold or save_on_suspend:
		_tick_focus(delta,get_window().has_focus())
	if Game.replay_playing:return # DEV_REPLAY
	if Game.play_clock:Game.play_clock.frame(self)
	# Ownerless pause watchdog: a pause left behind by a closed modal,
	# a phase change during a focus switch or a lost overlay callback
	# used to freeze the whole camp with no menu on screen.
	var deck_open:=false
	if replay and replay.opened:deck_open=true # DEV_REPLAY
	if get_tree().paused and not changing and not focus_hold and not steam_overlay_hold \
		and not is_instance_valid(menu) and not is_instance_valid(credits_view) \
		and not is_instance_valid(demo_finale_view) and not deck_open:
		_stale_pause += delta
		if _stale_pause >= .5:
			_stale_pause = 0.
			get_tree().paused = false
	else:
		_stale_pause = 0.
	if changing or get_tree().paused:
		return
	if Game.playing:
		Game.s.play_seconds += delta
		if phase in ["base","dive","dinner"] and Game.s.get("world",{}).has("atlas"):
			var atlas:Dictionary=Game.s.world.atlas
			atlas.played=float(atlas.get("played",0.0))+delta
			if phase=="dive":
				atlas.under=float(atlas.get("under",0.0))+delta
			elif phase=="dinner":
				atlas.service=float(atlas.get("service",0.0))+delta
		last_save+=delta
		if last_save>=12.0:
			checkpoint()
	if not queue.is_empty() and not is_instance_valid(displayed_toast) and not _toast_blocked():
		_show_toast()

func show_menu(id: String="pause") -> void:
	if Game.replay_playing:return # DEV_REPLAY
	if phase == "splash":
		return
	_focus_returned()
	# DEV_REPLAY_BEGIN
	if id=="replays" and replay:
		replay.open_library()
		return
	# DEV_REPLAY_END
	if id=="credits":
		open_credits()
		return
	if id=="demo_finale":
		open_demo_finale()
		return
	if changing or is_instance_valid(credits_view) or is_instance_valid(demo_finale_view):
		return
	if is_instance_valid(menu):
		menu.draw_page(id)
		return
	if Game.playing:
		checkpoint()
	get_tree().paused = true
	menu = Menu.new()
	menu.z_index = 70
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	UI.place(self,menu,UI.RECT,Control.MOUSE_FILTER_STOP)
	menu.draw_page(id)
	Sound.fx("open")

func open_demo_finale() -> void:
	# DEV_REPLAY_BEGIN
	if Game.replay_playing or changing or is_instance_valid(demo_finale_view):
		return
	# DEV_REPLAY_ELSE
	# if changing or is_instance_valid(demo_finale_view):
	# 	return
	# DEV_REPLAY_END
	if is_instance_valid(menu):
		close_menu()
	if not get_tree().paused:
		get_tree().paused = true
		demo_owns_pause = true
	var view := DemoFinale.new()
	view.setup(phase == "title")
	view.z_index = 85
	view.process_mode = Node.PROCESS_MODE_ALWAYS
	view.continue_requested.connect(close_demo_finale)
	view.title_requested.connect(func():
		close_demo_finale()
		return_title()
	)
	UI.place(self, view, UI.RECT, Control.MOUSE_FILTER_STOP)
	demo_finale_view = view
	Sound.fx("open")

func close_demo_finale() -> void:
	if is_instance_valid(demo_finale_view):
		remove_child(demo_finale_view)
		demo_finale_view.queue_free()
		demo_finale_view = null
	if demo_owns_pause:
		demo_owns_pause = false
		# DEV_REPLAY_BEGIN
		if not is_instance_valid(menu) and not is_instance_valid(credits_view) and not steam_overlay_hold and not (replay and replay.opened):
			get_tree().paused = false
		# DEV_REPLAY_ELSE
		# if not is_instance_valid(menu) and not is_instance_valid(credits_view) and not steam_overlay_hold:
		# 	get_tree().paused = false
		# DEV_REPLAY_END

func open_credits() -> void:
	# DEV_REPLAY_BEGIN
	if Game.replay_playing or changing or is_instance_valid(credits_view):
		return
	# DEV_REPLAY_ELSE
	# if changing or is_instance_valid(credits_view):
	# 	return
	# DEV_REPLAY_END
	if not get_tree().paused:
		get_tree().paused = true
		credits_owns_pause = true
	var view: Control = load(SCENES["credits"]).new()
	view.name = "StandaloneCredits"
	view.standalone = true
	view.z_index = 80
	view.process_mode = Node.PROCESS_MODE_ALWAYS
	view.closed.connect(close_credits)
	UI.place(self,view,UI.RECT,Control.MOUSE_FILTER_STOP)
	credits_view = view
	Sound.music("credits")
	Sound.fx("open")

func close_credits() -> void:
	if is_instance_valid(credits_view):
		remove_child(credits_view)
		credits_view.queue_free()
		credits_view = null
	if credits_owns_pause:
		credits_owns_pause = false
		# DEV_REPLAY_BEGIN
		if not is_instance_valid(menu) and not is_instance_valid(demo_finale_view) and not steam_overlay_hold and not (replay and replay.opened):
			get_tree().paused = false
		# DEV_REPLAY_ELSE
		# if not is_instance_valid(menu) and not is_instance_valid(demo_finale_view) and not steam_overlay_hold:
		# 	get_tree().paused = false
		# DEV_REPLAY_END
	# DEV_REPLAY_BEGIN
	if not Game.replay_playing:
		Sound.music("space" if phase in ["ending","landing"] else phase)
	# DEV_REPLAY_ELSE
	# Sound.music("space" if phase in ["ending","landing"] else phase)
	# DEV_REPLAY_END

func close_menu() -> void:
	if not steam_overlay_hold:
		get_tree().paused = false
	if is_instance_valid(menu):
		remove_child(menu)
		menu.queue_free()
		menu=null

func return_title() -> void:
	if not checkpoint():
		if is_instance_valid(menu):
			menu.draw_page("failed")
		else:
			show_menu("failed")
		return
	Game.playing = false
	queue.clear()
	if is_instance_valid(displayed_toast):
		displayed_toast.hide()
	transition("title")

func quit_game(force: bool=false) -> void:
	# DEV_REPLAY_BEGIN
	if replay:
		replay.stop_playback(false)
		replay.autosave()
	# DEV_REPLAY_END
	if not force and not checkpoint():
		show_menu("failed")
		return
	if Steam:
		Steam.shutdown()
	await Sound.shutdown()
	get_tree().quit()

func _input(event: InputEvent) -> void:
	# DEV_REPLAY_BEGIN
	if not running or Game.replay_playing or (replay and replay.opened):
		return
	# DEV_REPLAY_ELSE
	# if not running:
	# 	return
	# DEV_REPLAY_END
	if changing:
		get_viewport().set_input_as_handled()
		return
	if Game.play_clock and Game.playing and not get_tree().paused and get_window().has_focus():
		Game.play_clock.listen(event)
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode==KEY_F11:
		Game.set_fullscreen(not Game.settings.fullscreen)
		if is_instance_valid(menu) and menu.page=="settings":
			menu.draw_page("settings")
		get_viewport().set_input_as_handled()
	elif is_instance_valid(demo_finale_view):
		if event.keycode==KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close_demo_finale()
		elif event.keycode in [KEY_F1,KEY_F5]:
			get_viewport().set_input_as_handled()
	elif is_instance_valid(credits_view):
		if event.keycode==KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			credits_view.request_exit()
		elif event.keycode in [KEY_F1,KEY_F5]:
			get_viewport().set_input_as_handled()
	elif phase == "splash":
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if is_instance_valid(screen) and screen.has_method("request_skip"):
				screen.request_skip()
		elif event.keycode in [KEY_F1, KEY_F5]:
			get_viewport().set_input_as_handled()
	elif event.keycode==KEY_ESCAPE or event.keycode==KEY_F1:
		get_viewport().set_input_as_handled()
		if is_instance_valid(menu):
			if event.keycode==KEY_F1 and menu.page=="pause":
				menu.draw_page("help")
			else:
				menu.back()
		elif event.keycode==KEY_F1:
			show_menu("help")
		elif screen.has_method("handle_back") and screen.handle_back():
			if replay and replay.recording:replay.recorder.event("back",[]) # DEV_REPLAY
			Sound.fx("back")
		elif phase!="title":
			show_menu()
		elif not OS.has_feature("web"):
			show_menu("quit")
	elif event.keycode==KEY_F5 and Game.playing and not get_tree().paused:
		if checkpoint():
			Game.notice("已保存到航行存档 %02d" % Game.slot)
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if not running:
		return
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:
		_focus_returned()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		if not Game.test_mode:_focus_lost(what==NOTIFICATION_APPLICATION_PAUSED)


func _steam_overlay_toggled(active: bool) -> void:
	if not running:
		return
	if active:
		if Game.play_clock:
			Game.play_clock.suspend()
		if Game.playing and not changing:
			checkpoint()
		if Game.playing and phase in ["base", "dive", "dinner"] and not get_tree().paused:
			steam_overlay_hold = true
			get_tree().paused = true
	else:
		if steam_overlay_hold:
			steam_overlay_hold = false
			if not is_instance_valid(menu) and not is_instance_valid(credits_view) and not focus_hold:
				get_tree().paused = false


func _focus_lost(suspending:=false)->void:
	if Game.replay_playing or (replay and replay.opened):return # DEV_REPLAY
	if Game.play_clock:Game.play_clock.suspend()
	if not Game.playing or changing:return
	# Short-lived screenshot overlays used to synchronously serialize an
	# entire planet and open a manual pause menu inside the focus callback.
	if suspending:
		checkpoint()
		save_on_suspend=false
	elif not focus_hold and not get_tree().paused:
		save_on_suspend=true
	if not Game.settings.autopause or phase not in ["dive","dinner"] or get_tree().paused:return
	focus_hold=true
	away_seconds=0.
	get_tree().paused=true


func _tick_focus(delta:float,focused:bool)->void:
	# Some capture utilities return focus to the Window without a matching
	# application event. Poll only while we own a pending focus operation.
	if focused:
		_focus_returned()
		return
	away_seconds+=delta
	if focus_hold and away_seconds>=.45 and not is_instance_valid(focus_indicator):
		focus_indicator=UI.panel(self,Rect2(500,10,440,45),Color("faf1dcf6"),Color("7d5830"),8)
		focus_indicator.z_index=66
		focus_indicator.mouse_filter=Control.MOUSE_FILTER_IGNORE
		UI.label(focus_indicator,"已暂停 · 切回游戏自动继续",Rect2(10,0,420,45),20,UI.MINT,UI.CENTER)
	if save_on_suspend and away_seconds>=1.:
		save_on_suspend=false
		# DEV_REPLAY_BEGIN
		if Game.playing and not changing and not Game.replay_playing:checkpoint()
		# DEV_REPLAY_ELSE
		# if Game.playing and not changing:checkpoint()
		# DEV_REPLAY_END


func _focus_returned()->void:
	away_seconds=0.
	save_on_suspend=false
	if not focus_hold:return
	focus_hold=false
	if is_instance_valid(focus_indicator):
		focus_indicator.hide()
		focus_indicator.queue_free()
		focus_indicator=null
	# DEV_REPLAY_BEGIN
	if Game.replay_playing or (replay and replay.opened) or is_instance_valid(menu) or steam_overlay_hold:return
	# DEV_REPLAY_ELSE
	# if is_instance_valid(menu) or steam_overlay_hold:return
	# DEV_REPLAY_END
	get_tree().paused=false
