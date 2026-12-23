extends Control

const UI = preload("res://game/ui/ui.gd")
const Menu = preload("res://game/ui/menu.gd")
const SCENES := {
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
var curtain: ColorRect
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
	Game.phase_changed.connect(transition)
	Game.menu_requested.connect(show_menu)
	Game.toast.connect(_queue_toast)
	if Steam:
		Steam.overlay_toggled.connect(_steam_overlay_toggled)
		Steam.steam_shutdown.connect(quit_game.bind(true))
	curtain = UI.swatch(self,UI.RECT,Color("0b1121"))
	curtain.z_index = 90
	curtain.visible = false
	add_child(pad)
	_mount("title")
	running = true
	# DEV_REPLAY_BEGIN
	replay=preload("res://game/replay/deck.gd").new()
	add_child(replay)
	replay.setup(self)
	# DEV_REPLAY_END

func _mount(to: String) -> void:
	if replay:replay.mounting(to) # DEV_REPLAY
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	phase = to
	if is_instance_valid(displayed_toast):
		displayed_toast.position.y = _toast_y()
	var source: Script = load(SCENES[phase])
	screen = source.new()
	screen.process_mode = Node.PROCESS_MODE_PAUSABLE
	screen.name = "PlayScreen"
	if to in ["dive", "base"]: screen.pad = pad
	UI.place(self,screen,UI.RECT)
	move_child(screen,0)
	last_save = 0.0
	if replay:replay.mounted() # DEV_REPLAY
	Sound.music("space" if phase in ["ending","landing"] else phase)
	if Steam:
		Steam.update_presence(phase, Game.s if Game.playing else {})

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
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	curtain.visible = true
	curtain.modulate.a = 0.0
	var time := 0.18 if Game.settings.motion else 0.04
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(curtain,"modulate:a",1.0,time)
	tween.tween_callback(_mount.bind(to))
	tween.tween_property(curtain,"modulate:a",0.0,time+0.04)
	tween.tween_callback(_done)

func _done() -> void:
	changing = false
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.visible = false
	if Game.playing and phase!=Game.s.phase:
		transition(Game.s.phase)

func _queue_toast(message: String) -> void:
	# DEV_REPLAY_BEGIN
	if message.is_empty() or Game.replay_playing:
		return
	# DEV_REPLAY_ELSE
	# if message.is_empty():
	# 	return
	# DEV_REPLAY_END
	if queue.size()>3:
		queue.pop_front()
	queue.push_back(message)

func _toast_y() -> int:
	# Keep notices clear of the chalkboard and orbital radio, including
	# an achievement still fading out as the player switches scenes.
	if phase=="dinner":return 118
	return 84 if phase in ["base","dive","space"] else 28

func _show_toast() -> void:
	var message: String = queue.pop_front()
	var w := clampf(UI.FONT.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+70,218,1070)
	var y := _toast_y()
	displayed_toast = UI.panel(self,Rect2(720-w/2,y,w,44),Color("122a38fb"),Color("508c90"),6)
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
		and not deck_open:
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
	if not queue.is_empty() and not is_instance_valid(displayed_toast):
		_show_toast()

func show_menu(id: String="pause") -> void:
	if Game.replay_playing:return # DEV_REPLAY
	_focus_returned()
	# DEV_REPLAY_BEGIN
	if id=="replays" and replay:
		replay.open_library()
		return
	# DEV_REPLAY_END
	if id=="credits":
		open_credits()
		return
	if changing or is_instance_valid(credits_view):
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
		if not is_instance_valid(menu) and not steam_overlay_hold and not (replay and replay.opened):
			get_tree().paused = false
		# DEV_REPLAY_ELSE
		# if not is_instance_valid(menu) and not steam_overlay_hold:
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
		menu.draw_page("failed")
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
	elif is_instance_valid(credits_view):
		if event.keycode==KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			credits_view.request_exit()
		elif event.keycode in [KEY_F1,KEY_F5]:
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
		focus_indicator=UI.panel(self,Rect2(500,10,440,45),Color("122a38f2"),Color("508c90"),7)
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
