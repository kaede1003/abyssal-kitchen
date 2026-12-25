extends Control
## Primora Studio (太初坊 · PRIMORA STUDIO) boot splash redesigned natively in
## Abyssal Kitchen's cozy retro sci-fi subterranean-culinary art style, paired
## with a custom multi-layered stereo soundscape (`game/audio/fx/primora_splash.wav`).
## Skippable cleanly after 0.45s; supports deterministic `set_preview_time(sec)` for QA.

signal finished

const UI = preload("res://game/ui/ui.gd")
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
const SMOKE_0: Texture2D = preload("res://game/art/v23/vfx/vfx_smoke_cloud_0.png")
const SMOKE_1: Texture2D = preload("res://game/art/v23/vfx/vfx_smoke_cloud_1.png")
const STARBURST: Texture2D = preload("res://game/art/v23/vfx/vfx_impact_starburst.png")

const PATH_BG := "res://game/art/v34/splash/primora_bg_abyssal.png"
const PATH_EMBLEM := "res://game/art/v34/splash/primora_emblem.png"
const PATH_WORDMARK := "res://game/art/v34/splash/primora_wordmark.png"
const PATH_SEAL := "res://game/art/v34/splash/primora_seal.png"
const PATH_MOTE := "res://game/art/v34/splash/primora_spark_mote.png"
const PATH_AUDIO := "res://game/audio/fx/primora_splash.wav"

const DURATION := 4.60
const SKIP_UNLOCK := 0.45
const SKIP_FADE := 0.25

const EMBLEM_CENTER := Vector2(720.0, 266.0)
const EMBLEM_SIZE := Vector2(540.0, 360.0)
const HEARTH_CENTER := Vector2(720.0, 286.0)
const CRYSTAL_CENTER := Vector2(720.0, 390.0)
const LANTERN_L := Vector2(582.0, 344.0)
const LANTERN_R := Vector2(858.0, 344.0)
const WORDMARK_CENTER := Vector2(710.0, 512.0)
const WORDMARK_SIZE := Vector2(360.0, 96.0)
const SEAL_CENTER := Vector2(898.0, 514.0)
const SEAL_SIZE := Vector2(58.0, 58.0)
const DIVIDER_Y := 574.0
const DIVIDER_HALF_W := 196.0
const SUBTITLE_RECT := Rect2(360.0, 592.0, 720.0, 36.0)
const MOTE_COUNT := 28

const EMBLEM_IGNITE_SHADER := """
shader_type canvas_item;
uniform float u_progress : hint_range(0.0, 1.0) = 0.0;
uniform float u_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 d = (UV - vec2(0.50, 0.54)) * vec2(1.18, 1.0);
	float dist = length(d);
	float radius = mix(-0.14, 0.92, clamp(u_progress, 0.0, 1.0));
	float feather = 0.20;
	float mask = 1.0 - smoothstep(radius - feather, radius + 0.04, dist);
	float rim = smoothstep(radius - feather * 1.15, radius - feather * 0.22, dist)
		* (1.0 - smoothstep(radius - feather * 0.22, radius + 0.05, dist));
	float glow = rim * (1.0 - smoothstep(0.84, 1.0, u_progress)) * 0.62;
	vec3 warm = mix(tex.rgb, vec3(1.0, 0.84, 0.44), glow);
	COLOR = vec4(warm, tex.a * mask * u_alpha);
}
"""

const WORDMARK_SWEEP_SHADER := """
shader_type canvas_item;
uniform float u_progress : hint_range(0.0, 1.0) = 0.0;
uniform float u_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float feather = 0.18;
	float head = mix(-feather - 0.04, 1.0 + feather + 0.04, clamp(u_progress, 0.0, 1.0));
	float mask = 1.0 - smoothstep(head - feather, head + 0.02, UV.x);
	float glint = smoothstep(head - feather * 1.1, head - feather * 0.25, UV.x)
		* (1.0 - smoothstep(head - feather * 0.25, head + 0.03, UV.x))
		* (1.0 - smoothstep(0.88, 1.0, u_progress)) * 0.50;
	vec3 lit = mix(tex.rgb, vec3(1.0, 0.95, 0.72), glint);
	COLOR = vec4(lit, tex.a * mask * u_alpha);
}
"""


class CanvasBackdrop extends Control:
	var owner_splash
	func _draw() -> void:
		if owner_splash != null:
			owner_splash._draw_back_fx(self)


class CanvasForeground extends Control:
	var owner_splash
	func _draw() -> void:
		if owner_splash != null:
			owner_splash._draw_mid_fx(self)


var _clock := 0.0
var _preview_mode := false
var _skipping := false
var _skip_elapsed := 0.0
var _skip_base_curtain := 0.0
var _done := false
var _audio_started := false
var _built := false

var _tex_bg: Texture2D
var _tex_emblem: Texture2D
var _tex_wordmark: Texture2D
var _tex_seal: Texture2D
var _tex_mote: Texture2D
var _audio_player: AudioStreamPlayer

var _bg_rect: TextureRect
var _back_fx: CanvasBackdrop
var _emblem_rect: TextureRect
var _emblem_mat: ShaderMaterial
var _wordmark_rect: TextureRect
var _wordmark_mat: ShaderMaterial
var _wordmark_fallback: Label
var _mid_fx: CanvasForeground
var _seal_rect: TextureRect
var _seal_fallback: Control
var _subtitle: Label
var _curtain: ColorRect

var _bg_alpha := 0.0
var _emblem_progress := 0.0
var _hearth_alpha := 0.0
var _wordmark_progress := 0.0
var _divider_progress := 0.0
var _seal_progress := 0.0
var _seal_burst_t := 0.0
var _content_alpha := 1.0
var _curtain_alpha := 1.0


static func _load_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded: Resource = load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


static func _ease_out_cubic(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)


static func _ease_out_back(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	var c1 := 1.55
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(t - 1.0, 3.0) + c1 * pow(t - 1.0, 2.0)


static func _ease_in_out_cubic(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	return 4.0 * t * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 3.0) * 0.5


static func _stage(t: float, start_s: float, end_s: float) -> float:
	if end_s <= start_s:
		return 1.0 if t >= end_s else 0.0
	return clampf((t - start_s) / (end_s - start_s), 0.0, 1.0)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tex_bg = _load_tex(PATH_BG)
	_tex_emblem = _load_tex(PATH_EMBLEM)
	_tex_wordmark = _load_tex(PATH_WORDMARK)
	_tex_seal = _load_tex(PATH_SEAL)
	_tex_mote = _load_tex(PATH_MOTE)
	_build_layers()
	_setup_audio()
	_built = true
	_apply_stage()


func _setup_audio() -> void:
	if _preview_mode or Game.test_mode or DisplayServer.get_name() == "headless":
		return
	if not ResourceLoader.exists(PATH_AUDIO):
		return
	var stream := load(PATH_AUDIO) as AudioStream
	if stream == null:
		return
	_audio_player = AudioStreamPlayer.new()
	_audio_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	_audio_player.bus = Sound.FX_BUS if Sound != null else &"Master"
	_audio_player.stream = stream
	_audio_player.volume_db = -1.0
	add_child(_audio_player)


func _start_audio() -> void:
	if _audio_started or _preview_mode or Game.test_mode:
		return
	_audio_started = true
	if is_instance_valid(_audio_player) and Game.settings.master > 0.0 and Game.settings.fx > 0.0:
		_audio_player.play()


func _build_layers() -> void:
	# Deep starlit indigo base matching Title Screen (01_title.png) seamlessly.
	UI.swatch(self, UI.RECT, Color("0a0f1e"))

	# Layer 0: Abyssal Kitchen starry cavern archway backdrop.
	if _tex_bg != null:
		_bg_rect = TextureRect.new()
		_bg_rect.texture = _tex_bg
		_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
		_bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		UI.place(self, _bg_rect, UI.RECT)

	# Layer 1: Hearth aura, rotating astrolabe halo, rising formal steam puffs, starlight motes.
	_back_fx = CanvasBackdrop.new()
	_back_fx.owner_splash = self
	_back_fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.place(self, _back_fx, UI.RECT)

	# Layer 2: Riveted brass porthole + steaming copper hearth + crimson rockets + cyan crystals.
	if _tex_emblem != null:
		var emblem_shader := Shader.new()
		emblem_shader.code = EMBLEM_IGNITE_SHADER
		_emblem_mat = ShaderMaterial.new()
		_emblem_mat.shader = emblem_shader
		_emblem_rect = TextureRect.new()
		_emblem_rect.texture = _tex_emblem
		_emblem_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_emblem_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_emblem_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_emblem_rect.material = _emblem_mat
		_emblem_rect.pivot_offset = EMBLEM_SIZE * 0.5
		UI.place(self, _emblem_rect, Rect2(EMBLEM_CENTER - EMBLEM_SIZE * 0.5, EMBLEM_SIZE))

	# Layer 3: Warm gilded storybook wordmark 太初坊 with left-to-right hearth-gold light sweep.
	var wm_rect := Rect2(WORDMARK_CENTER - WORDMARK_SIZE * 0.5, WORDMARK_SIZE)
	if _tex_wordmark != null:
		var wm_shader := Shader.new()
		wm_shader.code = WORDMARK_SWEEP_SHADER
		_wordmark_mat = ShaderMaterial.new()
		_wordmark_mat.shader = wm_shader
		_wordmark_rect = TextureRect.new()
		_wordmark_rect.texture = _tex_wordmark
		_wordmark_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_wordmark_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_wordmark_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_wordmark_rect.material = _wordmark_mat
		UI.place(self, _wordmark_rect, wm_rect)
	else:
		_wordmark_fallback = UI.label(self, "太初坊", wm_rect, 56, Color("ffe29c"), UI.CENTER)
		_wordmark_fallback.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED

	# Layer 4: Foreground lantern glints, brass star-compass divider, seal starburst ripple.
	_mid_fx = CanvasForeground.new()
	_mid_fx.owner_splash = self
	_mid_fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.place(self, _mid_fx, UI.RECT)

	# Layer 5: Riveted crimson-and-brass enamel studio badge 太初.
	var seal_rect := Rect2(SEAL_CENTER - SEAL_SIZE * 0.5, SEAL_SIZE)
	if _tex_seal != null:
		_seal_rect = TextureRect.new()
		_seal_rect.texture = _tex_seal
		_seal_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_seal_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_seal_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_seal_rect.pivot_offset = SEAL_SIZE * 0.5
		UI.place(self, _seal_rect, seal_rect)
	else:
		_seal_fallback = Control.new()
		_seal_fallback.pivot_offset = SEAL_SIZE * 0.5
		UI.place(self, _seal_fallback, seal_rect)
		var seal_box := UI.panel(_seal_fallback, Rect2(Vector2.ZERO, SEAL_SIZE), Color("9a2620"), Color("d9a34c"), 5)
		var st := UI.box(Color("9a2620"), Color("d9a34c"), 5, 2)
		seal_box.add_theme_stylebox_override("panel", st)
		var seal_lbl := UI.label(_seal_fallback, "太\n初", Rect2(Vector2.ZERO, SEAL_SIZE), 17, Color("ffe6a8"), UI.CENTER)
		seal_lbl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED

	# Layer 6: Tracked warm-ivory studio subtitle (brand string locked across all 10 locales).
	_subtitle = UI.label(
		self,
		"P R I M O R A   S T U D I O",
		SUBTITLE_RECT,
		18,
		Color("f5e5c2"),
		UI.CENTER
	)
	_subtitle.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_subtitle.add_theme_color_override("font_shadow_color", Color("120b1c", 0.92))
	_subtitle.add_theme_constant_override("shadow_offset_x", 0)
	_subtitle.add_theme_constant_override("shadow_offset_y", 2)

	# Layer 7: Deep starlit velvet transition curtain (seamless into Title screen #0a0f1e).
	_curtain = UI.swatch(self, UI.RECT, Color("0a0f1e"))
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_preview_time(sec: float) -> void:
	_preview_mode = true
	_skipping = false
	_done = false
	_clock = clampf(sec, 0.0, DURATION)
	if is_instance_valid(_audio_player) and _audio_player.playing:
		_audio_player.stop()
	if _built:
		_apply_stage()


func request_skip() -> bool:
	if _preview_mode or _done:
		return false
	if _skipping:
		return true
	if _clock < SKIP_UNLOCK:
		return true
	_skipping = true
	_skip_elapsed = 0.0
	_skip_base_curtain = _curtain_alpha
	return true


func handle_back() -> bool:
	return request_skip()


func _input(event: InputEvent) -> void:
	if _preview_mode or _done or not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if _clock >= SKIP_UNLOCK:
				var vp := get_viewport()
				if vp:
					vp.set_input_as_handled()
				request_skip()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			var vp := get_viewport()
			if vp:
				vp.set_input_as_handled()
			request_skip()


func _process(delta: float) -> void:
	if _preview_mode or _done:
		return
	if _skipping:
		_skip_elapsed += delta
		var p := clampf(_skip_elapsed / SKIP_FADE, 0.0, 1.0)
		_curtain_alpha = lerpf(_skip_base_curtain, 1.0, _ease_out_cubic(p))
		_curtain.modulate.a = _curtain_alpha
		_curtain.visible = _curtain_alpha > 0.004
		if is_instance_valid(_audio_player) and _audio_player.playing:
			_audio_player.volume_db = lerpf(-1.0, -40.0, p)
		if p >= 1.0:
			_emit_finished()
		return

	if not _audio_started:
		_start_audio()

	_clock += delta
	_apply_stage()

	if _clock >= DURATION:
		_emit_finished()


func _emit_finished() -> void:
	if _done:
		return
	_done = true
	if is_instance_valid(_audio_player) and _audio_player.playing:
		_audio_player.stop()
	finished.emit()


func _apply_stage() -> void:
	var t := _clock

	# Stage 1 (0.00s - 0.45s): Starry subterranean cavern illuminates from twilight velvet.
	var open_p := _ease_out_cubic(_stage(t, 0.0, 0.45))
	_bg_alpha = open_p

	# Stage 6 (4.00s - 4.60s): Cozy fade directly into Title Screen's starry indigo night sky.
	var exit_p := _ease_in_out_cubic(_stage(t, 4.00, DURATION))
	_content_alpha = lerpf(1.0, 0.35, _ease_out_cubic(_stage(t, 4.00, 4.42)))
	if not _skipping:
		_curtain_alpha = clampf((1.0 - open_p) + exit_p, 0.0, 1.0)

	if is_instance_valid(_bg_rect):
		_bg_rect.modulate.a = _bg_alpha

	# Stage 2 (0.38s - 1.55s): Brass hearth crest ignites radially outward from the copper pot.
	var emb_raw := _stage(t, 0.38, 1.55)
	_emblem_progress = lerpf(emb_raw, _ease_out_cubic(emb_raw), 0.45)
	_hearth_alpha = _ease_out_cubic(_stage(t, 0.45, 1.35)) * _content_alpha
	if is_instance_valid(_emblem_rect) and _emblem_mat != null:
		_emblem_mat.set_shader_parameter("u_progress", _emblem_progress)
		_emblem_mat.set_shader_parameter("u_alpha", _content_alpha)
		var hover := sin(t * 2.1) * 2.5 if (_preview_mode or Game.settings.motion) else 0.0
		var lift := lerpf(14.0, 0.0, _ease_out_cubic(emb_raw)) + hover * _hearth_alpha
		var sc := lerpf(0.93, 1.0, _ease_out_cubic(emb_raw))
		_emblem_rect.position = EMBLEM_CENTER - EMBLEM_SIZE * 0.5 + Vector2(0.0, lift)
		_emblem_rect.scale = Vector2(sc, sc)

	# Stage 3 (1.50s - 2.25s): Warm cream-gold 太初坊 wordmark illuminates left-to-right.
	_wordmark_progress = _ease_in_out_cubic(_stage(t, 1.50, 2.25))
	var wm_lift := lerpf(6.0, 0.0, _wordmark_progress)
	var wm_pos := WORDMARK_CENTER - WORDMARK_SIZE * 0.5 + Vector2(0.0, wm_lift)
	if is_instance_valid(_wordmark_rect) and _wordmark_mat != null:
		_wordmark_mat.set_shader_parameter("u_progress", _wordmark_progress)
		_wordmark_mat.set_shader_parameter("u_alpha", _content_alpha)
		_wordmark_rect.position = wm_pos
	elif is_instance_valid(_wordmark_fallback):
		_wordmark_fallback.position = wm_pos
		_wordmark_fallback.modulate.a = _wordmark_progress * _content_alpha

	# Stage 4 (2.05s - 2.60s): Antique-brass star divider & PRIMORA STUDIO subtitle.
	_divider_progress = _ease_out_cubic(_stage(t, 2.05, 2.60))
	var sub_p := _ease_out_cubic(_stage(t, 2.12, 2.65))
	if is_instance_valid(_subtitle):
		_subtitle.position = SUBTITLE_RECT.position + Vector2(0.0, lerpf(6.0, 0.0, sub_p))
		_subtitle.modulate.a = sub_p * _content_alpha

	# Stage 5 (2.42s - 2.85s): Riveted brass-crimson enamel badge 太初 stamps with golden spark burst.
	var seal_raw := _stage(t, 2.42, 2.85)
	_seal_progress = _ease_out_cubic(seal_raw)
	_seal_burst_t = _stage(t, 2.44, 3.15)
	var seal_alpha := _ease_out_cubic(_stage(t, 2.42, 2.58)) * _content_alpha
	var seal_scale := lerpf(1.32, 1.0, _ease_out_back(seal_raw)) if seal_raw > 0.0 else 1.32
	if is_instance_valid(_seal_rect):
		_seal_rect.scale = Vector2(seal_scale, seal_scale)
		_seal_rect.modulate.a = seal_alpha
	elif is_instance_valid(_seal_fallback):
		_seal_fallback.scale = Vector2(seal_scale, seal_scale)
		_seal_fallback.modulate.a = seal_alpha

	if is_instance_valid(_curtain):
		_curtain.modulate.a = _curtain_alpha
		_curtain.visible = _curtain_alpha > 0.004

	if is_instance_valid(_back_fx):
		_back_fx.queue_redraw()
	if is_instance_valid(_mid_fx):
		_mid_fx.queue_redraw()


func _draw_back_fx(c: Control) -> void:
	# Fallback night gradient when texture is absent.
	if _tex_bg == null:
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(1440, 0), Vector2(1440, 810), Vector2(0, 810)])
		var cols := PackedColorArray([
			Color("0c1224", _bg_alpha),
			Color("11152c", _bg_alpha),
			Color("281a24", _bg_alpha),
			Color("221722", _bg_alpha),
		])
		c.draw_polygon(pts, cols)

	var pulse := 0.5 + 0.5 * sin(_clock * 3.1)
	var flicker := 0.5 + 0.5 * sin(_clock * 6.8 + 0.7)

	# Warm cozy hearth aura blooming behind the brass porthole crest.
	if _hearth_alpha > 0.005:
		var hearth_r := 320.0 + 22.0 * pulse
		c.draw_texture_rect(
			SOFT_GLOW,
			Rect2(HEARTH_CENTER - Vector2(hearth_r, hearth_r), Vector2(hearth_r * 2.0, hearth_r * 2.0)),
			false,
			Color("ff9f38", (0.28 + 0.08 * flicker) * _hearth_alpha)
		)
		# Bioluminescent cyan-teal shimmer radiating from the lower abyssal crystal cluster.
		var crys_r := 132.0 + 12.0 * sin(_clock * 2.6 + 1.2)
		c.draw_texture_rect(
			SOFT_GLOW,
			Rect2(CRYSTAL_CENTER - Vector2(crys_r, crys_r), Vector2(crys_r * 2.0, crys_r * 2.0)),
			false,
			Color("3de0cc", (0.26 + 0.07 * pulse) * _hearth_alpha)
		)

		# Rising cozy aromatic steam puffs (formal hand-painted smoke sprites, zero procedural circles).
		var motion_on: bool = _preview_mode or bool(Game.settings.motion)
		for s_i in 5:
			var f := fposmod(_clock * (0.28 if motion_on else 0.0) + float(s_i) * 0.20, 1.0)
			var sx := EMBLEM_CENTER.x + sin(f * 5.2 + float(s_i) * 1.9) * 28.0 + (float(s_i % 3) - 1.0) * 26.0
			var sy := 196.0 - f * 124.0
			var sz := lerpf(38.0, 96.0, f)
			var sa := sin(f * PI) * 0.22 * _hearth_alpha
			var tex_s: Texture2D = SMOKE_0 if (s_i % 2 == 0) else SMOKE_1
			c.draw_texture_rect(
				tex_s,
				Rect2(Vector2(sx - sz * 0.5, sy - sz * 0.5), Vector2(sz, sz)),
				false,
				Color("ffefd0", sa)
			)

	# 28 drifting warm hearth embers & bioluminescent teal starlight sparkles.
	var mote_vis := _ease_out_cubic(_stage(_clock, 0.20, 0.95)) * _content_alpha
	if mote_vis > 0.005:
		var mscale := 1.0 if (_preview_mode or Game.settings.motion) else 0.20
		for i in MOTE_COUNT:
			var fi := float(i + 1)
			var base_x := fposmod(fi * 0.7548776662 + 0.11, 1.0) * 1320.0 + 60.0
			var base_y := fposmod(fi * 0.5698402910 + 0.23, 1.0) * 730.0 + 40.0
			var speed := 14.0 + float(i % 5) * 4.5
			var sway := sin(_clock * (0.85 + float(i % 4) * 0.24) * mscale + fi * 1.41) * (16.0 + float(i % 3) * 6.0)
			var mx := base_x + sway
			var my := fposmod(base_y - _clock * speed * mscale - 40.0, 730.0) + 40.0
			var twinkle := 0.5 + 0.5 * sin(_clock * (2.2 + float(i % 4) * 0.65) + fi * 2.17)
			var alpha := (0.22 + 0.55 * twinkle) * mote_vis
			var col := Color("ffd678", alpha) if (i % 3 != 0) else Color("66f2dc", alpha * 0.92)
			var sz := (10.0 + float(i % 4) * 4.5) * (0.75 + 0.35 * twinkle)
			if _tex_mote != null:
				c.draw_texture_rect(_tex_mote, Rect2(Vector2(mx - sz * 0.5, my - sz * 0.5), Vector2(sz, sz)), false, col)


func _draw_mid_fx(c: Control) -> void:
	var pulse := 0.5 + 0.5 * sin(_clock * 3.6)

	# Warm lantern glow overlays on the crest's two hanging brass lanterns + top compass star.
	if _hearth_alpha > 0.01:
		for lp: Vector2 in [LANTERN_L, LANTERN_R]:
			var lr := 34.0 + 5.0 * pulse
			c.draw_texture_rect(
				SOFT_GLOW,
				Rect2(lp - Vector2(lr, lr), Vector2(lr * 2.0, lr * 2.0)),
				false,
				Color("ffbe4f", (0.34 + 0.10 * pulse) * _hearth_alpha)
			)
		if _tex_mote != null:
			var star_pos := Vector2(720.0, 126.0)
			var ssz := 42.0 + 8.0 * pulse
			c.draw_texture_rect(
				_tex_mote,
				Rect2(star_pos - Vector2(ssz * 0.5, ssz * 0.5), Vector2(ssz, ssz)),
				false,
				Color("fff4c2", (0.50 + 0.25 * pulse) * _hearth_alpha)
			)

	# Stage 4: Antique-brass star-compass hairline divider with turquoise-gold gem pip.
	if _divider_progress > 0.005:
		var half_w := DIVIDER_HALF_W * _divider_progress
		var alpha := _divider_progress * _content_alpha
		if half_w > 18.0:
			var segments := 20
			for side: float in [-1.0, 1.0]:
				for s in segments:
					var f0 := float(s) / float(segments)
					var f1 := float(s + 1) / float(segments)
					var x0: float = 720.0 + side * (16.0 + (half_w - 16.0) * f0)
					var x1: float = 720.0 + side * (16.0 + (half_w - 16.0) * f1)
					var fade := pow(1.0 - (f0 + f1) * 0.5, 1.25)
					c.draw_line(
						Vector2(x0, DIVIDER_Y),
						Vector2(x1, DIVIDER_Y),
						Color("e8b962", 0.90 * fade * alpha),
						1.6,
						true
					)
		var r := 5.5 * _divider_progress
		var pip := PackedVector2Array([
			Vector2(720.0, DIVIDER_Y - r),
			Vector2(720.0 + r, DIVIDER_Y),
			Vector2(720.0, DIVIDER_Y + r),
			Vector2(720.0 - r, DIVIDER_Y),
		])
		c.draw_colored_polygon(pip, Color("e8b962", 0.95 * alpha))
		if r > 2.0:
			var ir := r * 0.52
			var inner := PackedVector2Array([
				Vector2(720.0, DIVIDER_Y - ir),
				Vector2(720.0 + ir, DIVIDER_Y),
				Vector2(720.0, DIVIDER_Y + ir),
				Vector2(720.0 - ir, DIVIDER_Y),
			])
			c.draw_colored_polygon(inner, Color("72f2de", 0.92 * alpha))

	# Stage 5: Warm golden starburst & subtle brass ring on enamel badge stamp.
	if _seal_progress > 0.005:
		var a := _seal_progress * _content_alpha
		c.draw_texture_rect(
			SOFT_GLOW,
			Rect2(SEAL_CENTER - Vector2(54.0, 54.0), Vector2(108.0, 108.0)),
			false,
			Color("ff9d42", 0.26 * a)
		)
		if _seal_burst_t > 0.001 and _seal_burst_t < 1.0:
			var rt := _ease_out_cubic(_seal_burst_t)
			var bsz := lerpf(56.0, 148.0, rt)
			var ba := (1.0 - _seal_burst_t) * 0.72 * _content_alpha
			c.draw_texture_rect(
				STARBURST,
				Rect2(SEAL_CENTER - Vector2(bsz * 0.5, bsz * 0.5), Vector2(bsz, bsz)),
				false,
				Color("ffdc88", ba)
			)
