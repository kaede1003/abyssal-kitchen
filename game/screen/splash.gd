extends Control
## Primora Studio (太初坊 · PRIMORA STUDIO) boot splash for Abyssal Kitchen.
## Five-stage ink-wash & seal choreography (~4.5s), skippable cleanly after 0.45s,
## with deterministic preview support via `set_preview_time(sec)` for visual QA.

signal finished

const UI = preload("res://game/ui/ui.gd")
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")

const PATH_BG := "res://game/art/v34/splash/primora_bg_parchment.png"
const PATH_EMBLEM := "res://game/art/v34/splash/primora_emblem.png"
const PATH_CALLIGRAPHY := "res://game/art/v34/splash/primora_calligraphy.png"
const PATH_SEAL := "res://game/art/v34/splash/primora_seal.png"
const PATH_MOTE := "res://game/art/v34/splash/primora_spark_mote.png"
const PATH_AUDIO := "res://game/audio/fx/primora_splash.wav"

const DURATION := 4.50
const SKIP_UNLOCK := 0.45
const SKIP_FADE := 0.25

const EMBLEM_CENTER := Vector2(720.0, 278.0)
const EMBLEM_SIZE := Vector2(540.0, 360.0)
const CRYSTAL_CENTER := Vector2(708.0, 282.0)
const CALLIGRAPHY_CENTER := Vector2(720.0, 504.0)
const CALLIGRAPHY_SIZE := Vector2(276.0, 86.0)
const DIVIDER_Y := 562.0
const DIVIDER_HALF_W := 180.0
const WORDMARK_RECT := Rect2(360.0, 578.0, 720.0, 36.0)
const SEAL_CENTER := Vector2(932.0, 524.0)
const SEAL_SIZE := Vector2(54.0, 54.0)
const MOTE_COUNT := 24

const EMBLEM_SWEEP_SHADER := """
shader_type canvas_item;
uniform float u_progress : hint_range(0.0, 1.0) = 0.0;
uniform float u_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float sweep = UV.x * 0.80 + (1.0 - UV.y) * 0.20;
	float organic = 0.032 * sin(UV.y * 17.0 + UV.x * 6.5) + 0.016 * cos(UV.y * 34.0 - UV.x * 11.0);
	float feather = 0.22;
	float head = mix(-feather - 0.06, 1.0 + feather + 0.06, clamp(u_progress, 0.0, 1.0));
	float pos = sweep + organic;
	float mask = 1.0 - smoothstep(head - feather, head + 0.02, pos);
	float edge_band = smoothstep(head - feather * 1.10, head - feather * 0.28, pos)
		* (1.0 - smoothstep(head - feather * 0.28, head + 0.04, pos));
	float edge_strength = edge_band * (1.0 - smoothstep(0.86, 1.0, u_progress)) * 0.42;
	vec3 gilded = mix(tex.rgb, vec3(0.84, 0.64, 0.34), edge_strength);
	COLOR = vec4(gilded, tex.a * mask * u_alpha);
}
"""

const CALLIGRAPHY_SWEEP_SHADER := """
shader_type canvas_item;
uniform float u_progress : hint_range(0.0, 1.0) = 0.0;
uniform float u_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float sweep = UV.x * 0.90 + UV.y * 0.10;
	float organic = 0.016 * sin(UV.y * 26.0 + UV.x * 8.0);
	float feather = 0.15;
	float head = mix(-feather - 0.04, 1.0 + feather + 0.04, clamp(u_progress, 0.0, 1.0));
	float mask = 1.0 - smoothstep(head - feather, head + 0.015, sweep + organic);
	COLOR = vec4(tex.rgb, tex.a * mask * u_alpha);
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


var elapsed := 0.0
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
var _tex_calligraphy: Texture2D
var _tex_seal: Texture2D
var _tex_mote: Texture2D
var _audio_player: AudioStreamPlayer

var _bg_rect: TextureRect
var _back_fx: CanvasBackdrop
var _emblem_rect: TextureRect
var _emblem_mat: ShaderMaterial
var _calligraphy_rect: TextureRect
var _calligraphy_mat: ShaderMaterial
var _calligraphy_clip: Control
var _calligraphy_fallback: Label
var _mid_fx: CanvasForeground
var _seal_rect: TextureRect
var _seal_fallback: Control
var _wordmark: Label
var _curtain: ColorRect

# Cached animation state for custom canvas draws.
var _parchment_alpha := 0.0
var _emblem_progress := 0.0
var _crystal_alpha := 0.0
var _calligraphy_progress := 0.0
var _divider_progress := 0.0
var _seal_progress := 0.0
var _seal_ripple_t := 0.0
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
	_tex_calligraphy = _load_tex(PATH_CALLIGRAPHY)
	_tex_seal = _load_tex(PATH_SEAL)
	_tex_mote = _load_tex(PATH_MOTE)
	_build_layers()
	_setup_audio()
	_built = true
	_apply_stage()


func _setup_audio() -> void:
	if _preview_mode or (Game != null and Game.test_mode) or DisplayServer.get_name() == "headless":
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
	if _audio_started or _preview_mode or (Game != null and Game.test_mode):
		return
	_audio_started = true
	if is_instance_valid(_audio_player) and Game != null and Game.settings.master > 0.0 and Game.settings.fx > 0.0:
		_audio_player.play()


func _build_layers() -> void:
	# Base lantern-umber canvas behind parchment.
	UI.swatch(self, UI.RECT, Color("140d07"))

	# Layer 0: Archival warm cream parchment texture (if available).
	if _tex_bg != null:
		_bg_rect = TextureRect.new()
		_bg_rect.texture = _tex_bg
		_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
		_bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		UI.place(self, _bg_rect, UI.RECT)

	# Layer 1: Procedural parchment fallback, gentle vignette, crystal aura, dust motes.
	_back_fx = CanvasBackdrop.new()
	_back_fx.owner_splash = self
	_back_fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.place(self, _back_fx, UI.RECT)

	# Layer 2: Primora x Abyssal Kitchen emblem with directional ink-wash brush sweep.
	if _tex_emblem != null:
		var emblem_shader := Shader.new()
		emblem_shader.code = EMBLEM_SWEEP_SHADER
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

	# Layer 3: Calligraphic 太初坊 left-to-right brush reveal (or crisp fallback).
	var cal_rect := Rect2(CALLIGRAPHY_CENTER - CALLIGRAPHY_SIZE * 0.5, CALLIGRAPHY_SIZE)
	if _tex_calligraphy != null:
		var cal_shader := Shader.new()
		cal_shader.code = CALLIGRAPHY_SWEEP_SHADER
		_calligraphy_mat = ShaderMaterial.new()
		_calligraphy_mat.shader = cal_shader
		_calligraphy_rect = TextureRect.new()
		_calligraphy_rect.texture = _tex_calligraphy
		_calligraphy_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_calligraphy_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_calligraphy_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_calligraphy_rect.material = _calligraphy_mat
		UI.place(self, _calligraphy_rect, cal_rect)
	else:
		_calligraphy_clip = Control.new()
		_calligraphy_clip.clip_contents = true
		UI.place(self, _calligraphy_clip, cal_rect)
		_calligraphy_fallback = UI.label(
			_calligraphy_clip,
			"太初坊",
			Rect2(Vector2.ZERO, CALLIGRAPHY_SIZE),
			60,
			Color("1f2228"),
			UI.CENTER
		)
		_calligraphy_fallback.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED

	# Layer 4: Burnished-gold hairline divider, seal ripple rings, fallback emblem art.
	_mid_fx = CanvasForeground.new()
	_mid_fx.owner_splash = self
	_mid_fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.place(self, _mid_fx, UI.RECT)

	# Layer 5: Crimson square seal 太初 (stamp punch 1.28 -> 1.00).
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
		var seal_box := UI.panel(_seal_fallback, Rect2(Vector2.ZERO, SEAL_SIZE), Color("f7efe0", 0.72), Color("b83a2d"), 4)
		var st := UI.box(Color("f7efe0", 0.55), Color("b83a2d"), 3, 2)
		seal_box.add_theme_stylebox_override("panel", st)
		var seal_lbl := UI.label(_seal_fallback, "太\n初", Rect2(Vector2.ZERO, SEAL_SIZE), 17, Color("b83a2d"), UI.CENTER)
		seal_lbl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		seal_lbl.add_theme_constant_override("line_spacing", -3)

	# Layer 6: Tracked studio wordmark (brand string locked across all 10 locales).
	_wordmark = UI.label(
		self,
		"P R I M O R A   S T U D I O",
		WORDMARK_RECT,
		18,
		Color("2b211a"),
		UI.CENTER
	)
	_wordmark.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_wordmark.add_theme_color_override("font_shadow_color", Color("fffaf0", 0.55))
	_wordmark.add_theme_constant_override("shadow_offset_x", 0)
	_wordmark.add_theme_constant_override("shadow_offset_y", 1)

	# Layer 7: Soft velvet umber transition curtain (opening & closing).
	_curtain = UI.swatch(self, UI.RECT, Color("140d07"))
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_preview_time(sec: float) -> void:
	_preview_mode = true
	_skipping = false
	_done = false
	_clock = clampf(sec, 0.0, DURATION)
	elapsed = _clock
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
		# Swallow early ESC so main.gd never opens a menu over the opening fade.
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
	elapsed = _clock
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

	# Stage 1 (0.00s - 0.35s): Warm parchment settles cleanly from deep umber.
	var open_p := _ease_out_cubic(_stage(t, 0.0, 0.35))
	_parchment_alpha = open_p

	# Stage 7 (3.95s - 4.50s): Gentle dissolve & velvet curtain close.
	var exit_p := _ease_in_out_cubic(_stage(t, 3.95, DURATION))
	_content_alpha = lerpf(1.0, 0.45, _ease_out_cubic(_stage(t, 3.95, 4.30)))
	if not _skipping:
		_curtain_alpha = clampf((1.0 - open_p) + exit_p, 0.0, 1.0)

	if is_instance_valid(_bg_rect):
		_bg_rect.modulate.a = _parchment_alpha

	# Stage 2 (0.35s - 1.55s): Directional ink-wash brush-sweep unfolding emblem.
	var emb_raw := _stage(t, 0.35, 1.55)
	_emblem_progress = lerpf(emb_raw, _ease_out_cubic(emb_raw), 0.42)
	_crystal_alpha = _ease_out_cubic(_stage(t, 0.72, 1.55)) * _content_alpha
	if is_instance_valid(_emblem_rect) and _emblem_mat != null:
		_emblem_mat.set_shader_parameter("u_progress", _emblem_progress)
		_emblem_mat.set_shader_parameter("u_alpha", _content_alpha)
		var lift := lerpf(10.0, 0.0, _ease_out_cubic(emb_raw))
		var sc := lerpf(0.96, 1.0, _ease_out_cubic(emb_raw))
		_emblem_rect.position = EMBLEM_CENTER - EMBLEM_SIZE * 0.5 + Vector2(0.0, lift)
		_emblem_rect.scale = Vector2(sc, sc)

	# Stage 3 (1.65s - 2.30s): Calligraphic 太初坊 left-to-right brush reveal.
	_calligraphy_progress = _ease_in_out_cubic(_stage(t, 1.65, 2.30))
	var cal_lift := lerpf(4.0, 0.0, _calligraphy_progress)
	var cal_pos := CALLIGRAPHY_CENTER - CALLIGRAPHY_SIZE * 0.5 + Vector2(0.0, cal_lift)
	if is_instance_valid(_calligraphy_rect) and _calligraphy_mat != null:
		_calligraphy_mat.set_shader_parameter("u_progress", _calligraphy_progress)
		_calligraphy_mat.set_shader_parameter("u_alpha", _content_alpha)
		_calligraphy_rect.position = cal_pos
	elif is_instance_valid(_calligraphy_clip):
		_calligraphy_clip.position = cal_pos
		_calligraphy_clip.size = Vector2(CALLIGRAPHY_SIZE.x * _calligraphy_progress, CALLIGRAPHY_SIZE.y)
		_calligraphy_clip.modulate.a = _calligraphy_progress * _content_alpha

	# Stage 4 (2.25s - 2.75s): Burnished-gold hairline divider & PRIMORA STUDIO.
	_divider_progress = _ease_out_cubic(_stage(t, 2.25, 2.75))
	var wm_p := _ease_out_cubic(_stage(t, 2.30, 2.78))
	if is_instance_valid(_wordmark):
		_wordmark.position = WORDMARK_RECT.position + Vector2(0.0, lerpf(5.0, 0.0, wm_p))
		_wordmark.modulate.a = wm_p * _content_alpha

	# Stage 5 (2.60s - 3.00s): Vermilion square seal 太初 stamp punch & ripple ring.
	var seal_raw := _stage(t, 2.60, 3.00)
	_seal_progress = _ease_out_cubic(seal_raw)
	_seal_ripple_t = _stage(t, 2.62, 3.30)
	var seal_alpha := _ease_out_cubic(_stage(t, 2.60, 2.76)) * _content_alpha
	var seal_scale := lerpf(1.28, 1.0, _seal_progress)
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
	# Procedural archival cream parchment fallback when primora_bg_parchment.png is absent.
	if _tex_bg == null:
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(1440, 0), Vector2(1440, 810), Vector2(0, 810)])
		var cols := PackedColorArray([
			Color("ece3d1", _parchment_alpha),
			Color("efe7d6", _parchment_alpha),
			Color("e6dbc6", _parchment_alpha),
			Color("e8dec9", _parchment_alpha),
		])
		c.draw_polygon(pts, cols)
		c.draw_texture_rect(
			SOFT_GLOW,
			Rect2(Vector2(720.0 - 620.0, 405.0 - 440.0), Vector2(1240.0, 880.0)),
			false,
			Color("fffbf0", 0.55 * _parchment_alpha)
		)

	# Subtle warm center radiance bloom on parchment.
	var pulse := 0.5 + 0.5 * sin(_clock * 2.35)
	var bloom_r := 410.0 + 18.0 * pulse
	c.draw_texture_rect(
		SOFT_GLOW,
		Rect2(EMBLEM_CENTER - Vector2(bloom_r, bloom_r), Vector2(bloom_r * 2.0, bloom_r * 2.0)),
		false,
		Color("f4d48e", (0.10 + 0.03 * pulse) * _parchment_alpha * _content_alpha)
	)

	# Living abyssal crystal aura inside the crescent (warm amber hearth + abyssal teal shimmer).
	if _crystal_alpha > 0.005:
		var amber_r := 112.0 + 10.0 * pulse
		c.draw_texture_rect(
			SOFT_GLOW,
			Rect2(CRYSTAL_CENTER - Vector2(amber_r, amber_r), Vector2(amber_r * 2.0, amber_r * 2.0)),
			false,
			Color("f0b752", (0.20 + 0.06 * pulse) * _crystal_alpha)
		)
		var teal_pulse := 0.5 + 0.5 * sin(_clock * 3.1 + 1.1)
		var teal_r := 64.0 + 8.0 * teal_pulse
		c.draw_texture_rect(
			SOFT_GLOW,
			Rect2(CRYSTAL_CENTER - Vector2(teal_r, teal_r), Vector2(teal_r * 2.0, teal_r * 2.0)),
			false,
			Color("42c9b8", (0.13 + 0.05 * teal_pulse) * _crystal_alpha)
		)

	# 24 gentle rising hearth-gold & abyssal-teal dust motes (deterministic seed for QA).
	var mote_vis := _ease_out_cubic(_stage(_clock, 0.25, 1.05)) * _content_alpha
	if mote_vis > 0.005:
		var motion_scale := 1.0 if (_preview_mode or Game.settings.motion) else 0.25
		for i in MOTE_COUNT:
			var fi := float(i + 1)
			var base_x := fposmod(fi * 0.7548776662 + 0.13, 1.0) * 1280.0 + 80.0
			var base_y := fposmod(fi * 0.5698402910 + 0.29, 1.0) * 720.0 + 45.0
			var speed := 10.0 + float(i % 5) * 3.4
			var sway := sin(_clock * (0.75 + float(i % 4) * 0.22) * motion_scale + fi * 1.37) * (14.0 + float(i % 3) * 6.0)
			var mx := base_x + sway
			var my := fposmod(base_y - _clock * speed * motion_scale - 45.0, 720.0) + 45.0
			var twinkle := 0.5 + 0.5 * sin(_clock * (1.8 + float(i % 3) * 0.55) + fi * 2.13)
			var alpha := (0.14 + 0.24 * twinkle) * mote_vis
			var col := Color("d69d42", alpha) if (i % 3 != 0) else Color("3da89c", alpha * 0.88)
			var radius := 3.2 + float(i % 4) * 1.45
			if _tex_mote != null:
				var sz := radius * 3.2
				c.draw_texture_rect(
					_tex_mote,
					Rect2(Vector2(mx - sz * 0.5, my - sz * 0.5), Vector2(sz, sz)),
					false,
					col
				)
			else:
				c.draw_circle(Vector2(mx, my), radius * 0.52, col)


func _draw_mid_fx(c: Control) -> void:
	# Fallback minimalist ink-wash emblem when primora_emblem.png has not been generated yet.
	if _tex_emblem == null and _emblem_progress > 0.005:
		var a := _emblem_progress * _content_alpha
		var center := EMBLEM_CENTER + Vector2(0.0, lerpf(10.0, 0.0, _emblem_progress))
		var arc_span := TAU * 0.72 * _emblem_progress
		c.draw_arc(center + Vector2(-28.0, -4.0), 108.0, 0.72, 0.72 + arc_span, 48, Color("252b33", 0.82 * a), 8.0, true)
		c.draw_arc(center + Vector2(-18.0, 62.0), 76.0, PI * 0.9, PI * 0.9 + PI * 1.15 * _emblem_progress, 32, Color("3b444f", 0.65 * a), 4.0, true)
		# Central faceted abyssal crystal diamond.
		if _crystal_alpha > 0.01:
			var cp := CRYSTAL_CENTER + Vector2(0.0, lerpf(10.0, 0.0, _emblem_progress))
			var gem := PackedVector2Array([
				cp + Vector2(0.0, -28.0),
				cp + Vector2(14.0, 0.0),
				cp + Vector2(0.0, 28.0),
				cp + Vector2(-14.0, 0.0),
			])
			c.draw_colored_polygon(gem, Color("d8a048", 0.85 * _crystal_alpha))
			c.draw_polyline(PackedVector2Array([gem[0], gem[1], gem[2], gem[3], gem[0]]), Color("1f262e", 0.75 * _crystal_alpha), 1.6, true)

	# Stage 4: Tapered burnished-gold hairline divider with central diamond pip at y = 562.
	if _divider_progress > 0.005:
		var half_w := DIVIDER_HALF_W * _divider_progress
		var alpha := _divider_progress * _content_alpha
		if half_w > 17.0:
			var segments := 20
			for side: float in [-1.0, 1.0]:
				for s in segments:
					var f0 := float(s) / float(segments)
					var f1 := float(s + 1) / float(segments)
					var x0: float = 720.0 + side * (16.0 + (half_w - 16.0) * f0)
					var x1: float = 720.0 + side * (16.0 + (half_w - 16.0) * f1)
					var fade := pow(1.0 - (f0 + f1) * 0.5, 1.35)
					c.draw_line(
						Vector2(x0, DIVIDER_Y),
						Vector2(x1, DIVIDER_Y),
						Color("ae884b", 0.82 * fade * alpha),
						1.4,
						true
					)
		# Crisp central burnished-gold diamond pip + miniature flanking accents.
		var r := 5.0 * _divider_progress
		var pip := PackedVector2Array([
			Vector2(720.0, DIVIDER_Y - r),
			Vector2(720.0 + r, DIVIDER_Y),
			Vector2(720.0, DIVIDER_Y + r),
			Vector2(720.0 - r, DIVIDER_Y),
		])
		c.draw_colored_polygon(pip, Color("a67e3e", 0.92 * alpha))
		if r > 2.0:
			var inner_r := r * 0.42
			var inner := PackedVector2Array([
				Vector2(720.0, DIVIDER_Y - inner_r),
				Vector2(720.0 + inner_r, DIVIDER_Y),
				Vector2(720.0, DIVIDER_Y + inner_r),
				Vector2(720.0 - inner_r, DIVIDER_Y),
			])
			c.draw_colored_polygon(inner, Color("f6e7c2", 0.78 * alpha))
		for side: float in [-1.0, 1.0]:
			c.draw_circle(Vector2(720.0 + side * 11.5, DIVIDER_Y), 1.4 * _divider_progress, Color("b59054", 0.72 * alpha))

	# Stage 5: Crimson seal resting circular aura + expanding red-gold ink ripple ring.
	if _seal_progress > 0.005:
		# Delicate resting circular vermilion halo around the square 太初 chop (matching reference).
		var halo_a := _seal_progress * 0.22 * _content_alpha
		c.draw_arc(SEAL_CENTER, 44.0, 0.0, TAU, 56, Color("b84434", halo_a), 1.2, true)
		c.draw_arc(SEAL_CENTER, 46.0, 0.0, TAU, 56, Color("c8964e", halo_a * 0.45), 0.9, true)

	if _seal_ripple_t > 0.005 and _seal_ripple_t < 0.999:
		var rp := _ease_out_cubic(_seal_ripple_t)
		var ring_r := lerpf(24.0, 68.0, rp)
		var ring_a := (1.0 - rp) * 0.48 * _content_alpha
		c.draw_arc(SEAL_CENTER, ring_r, 0.0, TAU, 56, Color("c44232", ring_a), lerpf(2.4, 0.8, rp), true)
		var inner_ring_r := lerpf(20.0, 56.0, rp)
		c.draw_arc(SEAL_CENTER, inner_ring_r, 0.0, TAU, 48, Color("d49c48", ring_a * 0.55), 1.0, true)
