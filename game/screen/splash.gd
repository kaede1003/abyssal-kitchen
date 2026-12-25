extends Control
## Primora Studio (太初坊 · PRIMORA STUDIO) boot splash — v0.36.0 stylized redesign.
## Minimalist-editorial celestial astrolabe & antique gold-leaf choreography with
## live GLSL cosmic silk aurora shader, 3-layer counter-rotating RGBA emblem,
## synchronized metallic gold-leaf sheen, staggered Songti wordmark, vermilion seal,
## and stereo-synced audio (`game/audio/fx/primora_splash.wav`).
## Skippable cleanly after 0.45s; supports deterministic `set_preview_time(sec)` for QA.

signal finished

const UI = preload("res://game/ui/ui.gd")

const PATH_RING_OUTER := "res://game/art/v36/splash/ring_outer.png"
const PATH_RING_INNER := "res://game/art/v36/splash/ring_inner.png"
const PATH_EMBLEM_CORE := "res://game/art/v36/splash/emblem_core.png"
const PATH_CHAR_TAI := "res://game/art/v36/splash/wordmark_tai.png"
const PATH_CHAR_CHU := "res://game/art/v36/splash/wordmark_chu.png"
const PATH_CHAR_FANG := "res://game/art/v36/splash/wordmark_fang.png"
const PATH_SEAL := "res://game/art/v36/splash/seal_taichu.png"
const PATH_SPARK := "res://game/art/v36/splash/spark_star.png"
const PATH_GLOW := "res://game/art/v36/splash/soft_glow.png"
const PATH_AUDIO := "res://game/audio/fx/primora_splash.wav"

const DURATION := 4.25
const SKIP_UNLOCK := 0.45
const SKIP_FADE := 0.25

# Logical 1440 x 810 editorial layout with generous negative space.
const CANVAS_SIZE := Vector2(1440.0, 810.0)
const EMBLEM_CENTER := Vector2(720.0, 294.0)
const RING_OUTER_SIZE := Vector2(364.0, 364.0)
const RING_INNER_SIZE := Vector2(278.0, 278.0)
const EMBLEM_CORE_SIZE := Vector2(236.0, 236.0)

const WORDMARK_CENTER := Vector2(714.0, 548.0)
const CHAR_SIZE := Vector2(96.0, 96.0)
const CHAR_STEP := 110.0
const SEAL_CENTER := Vector2(906.0, 550.0)
const SEAL_SIZE := Vector2(54.0, 54.0)

const DIVIDER_Y := 618.0
const DIVIDER_HALF_W := 228.0
const SUBTITLE_Y := 656.0
const SUBTITLE_TEXT := "PRIMORA STUDIO"

const STAR_FAR_COUNT := 28
const MOTE_MID_COUNT := 20
const MOTE_NEAR_COUNT := 10

const COSMIC_SILK_SHADER := """
shader_type canvas_item;
uniform float u_time = 0.0;
uniform float u_open : hint_range(0.0, 1.0) = 0.0;
uniform float u_bloom : hint_range(0.0, 1.0) = 0.0;
uniform float u_convergence : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 center = vec2(0.50, 0.363);
	vec2 aspect = vec2(16.0 / 9.0, 1.0);
	vec2 d = (uv - center) * aspect;
	float dist = length(d);

	// Velvety midnight-obsidian to deep abyssal-indigo sanctuary gradient.
	vec3 col_edge = vec3(0.024, 0.036, 0.076);
	vec3 col_mid = vec3(0.043, 0.072, 0.148);
	vec3 col_core = vec3(0.068, 0.118, 0.228);
	vec3 col = mix(col_core, col_mid, smoothstep(0.04, 0.56, dist));
	col = mix(col, col_edge, smoothstep(0.42, 1.12, dist));

	// Softly flowing silk-like abyssal aurora ribbons (3 painterly flowing veil layers).
	float t = u_time;
	float diag_u = uv.x * 1.15 - uv.y * 0.35;
	float w1 = sin(diag_u * 3.4 + t * 0.52 + sin(uv.y * 2.9 - t * 0.34) * 1.05);
	float rib1 = exp(-pow((uv.y - (0.30 + w1 * 0.105)) * 5.4, 2.0));
	float fold1 = 0.55 + 0.45 * vnoise(vec2(uv.x * 3.8 - t * 0.24, uv.y * 4.5 + t * 0.14));
	vec3 teal_silk = vec3(0.095, 0.395, 0.445);
	col += teal_silk * rib1 * fold1 * (0.28 + 0.14 * u_bloom) * smoothstep(0.0, 0.20, uv.x) * smoothstep(1.0, 0.75, uv.x);

	float w2 = cos(uv.x * 2.7 - t * 0.40 + cos(uv.y * 2.5 + t * 0.28) * 0.95);
	float rib2 = exp(-pow((uv.y - (0.48 + w2 * 0.115)) * 4.8, 2.0));
	float fold2 = 0.52 + 0.48 * vnoise(vec2(uv.x * 3.0 + t * 0.18, uv.y * 3.4 - t * 0.15));
	vec3 indigo_silk = vec3(0.135, 0.255, 0.485);
	col += indigo_silk * rib2 * fold2 * (0.22 + 0.10 * u_bloom);

	// Subtle warm starlight-amber silk breath rising near the horizon behind the wordmark.
	float w3 = sin(uv.x * 2.4 + t * 0.32 + 1.4);
	float rib3 = exp(-pow((uv.y - (0.60 + w3 * 0.065)) * 5.2, 2.0));
	vec3 amber_silk = vec3(0.40, 0.28, 0.13);
	col += amber_silk * rib3 * (0.08 + 0.13 * u_bloom) * (1.0 - smoothstep(0.16, 0.84, abs(uv.x - 0.5)));

	// Subtle rotating volumetric golden starlight beams radiating behind the emblem.
	float ang = atan(d.y, d.x);
	float rays_a = pow(0.5 + 0.5 * cos(ang * 7.0 + t * 0.22), 4.0);
	float rays_b = pow(0.5 + 0.5 * cos(ang * 11.0 - t * 0.16 + 0.9), 5.0);
	float rays = rays_a * 0.62 + rays_b * 0.38;
	float ray_falloff = exp(-dist * 2.75) * smoothstep(0.02, 0.14, dist);
	vec3 gold_beam = vec3(0.96, 0.80, 0.47);
	col += gold_beam * rays * ray_falloff * (0.21 * u_bloom + 0.24 * u_convergence);

	// Soft golden sanctuary halo right behind the emblem core.
	float core_glow = exp(-dist * dist * 16.0);
	col += vec3(0.88, 0.68, 0.34) * core_glow * (0.14 * u_bloom + 0.30 * u_convergence);
	float teal_halo = exp(-pow(dist - 0.20, 2.0) * 32.0);
	col += vec3(0.24, 0.72, 0.68) * teal_halo * 0.085 * u_bloom;

	// Soft editorial edge vignette.
	float vig = 1.0 - smoothstep(0.54, 1.18, length((uv - vec2(0.5, 0.48)) * vec2(1.32, 1.05)));
	col *= mix(0.60, 1.0, vig);

	// Gentle tactile film-grain warmth (eliminates dark gradient banding).
	float grain = (hash21(floor(FRAGCOORD.xy) + vec2(fract(t * 7.3) * 19.0, 3.7)) - 0.5) * 0.015;
	col += vec3(grain * 1.08, grain * 1.0, grain * 0.90);

	col = mix(vec3(0.039, 0.059, 0.118), max(col, vec3(0.0)), u_open);
	COLOR = vec4(col, 1.0);
}
"""

const GOLD_LEAF_SHEEN_SHADER := """
shader_type canvas_item;
uniform float u_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float u_reveal : hint_range(0.0, 1.0) = 1.0;
uniform float u_sheen_pos = -0.6;
uniform float u_sheen_strength : hint_range(0.0, 1.5) = 0.0;
uniform float u_breathe : hint_range(0.0, 1.0) = 0.0;
uniform float u_is_core : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float dist = length(UV - vec2(0.5, 0.49));

	// Radial starlight materialization mask (feather outward smoothly from core).
	float rad = mix(-0.10, 0.85, u_reveal);
	float rev_mask = 1.0 - smoothstep(rad - 0.18, rad + 0.06, dist);
	float rev_rim = smoothstep(rad - 0.22, rad - 0.04, dist)
		* (1.0 - smoothstep(rad - 0.04, rad + 0.08, dist))
		* (1.0 - smoothstep(0.86, 1.0, u_reveal));

	// Diagonal brushed gold-leaf specular light sheen.
	float diag = UV.x * 0.72 + UV.y * 0.50;
	float band = exp(-pow((diag - u_sheen_pos) * 7.2, 2.0));
	float lum = dot(tex.rgb, vec3(0.30, 0.56, 0.14));
	vec3 sheen_col = vec3(1.0, 0.97, 0.84);

	vec3 col = tex.rgb;
	col += sheen_col * band * u_sheen_strength * (0.42 + 0.58 * lum);
	col = mix(col, vec3(1.0, 0.92, 0.68), rev_rim * 0.58);

	// Rhythmic inner breathing luminescence around the star-flame core.
	if (u_is_core > 0.5) {
		float core_d = length(UV - vec2(0.50, 0.47));
		float core_boost = exp(-core_d * core_d * 24.0) * u_breathe * 0.36;
		col += vec3(1.0, 0.94, 0.76) * core_boost;
	}

	COLOR = vec4(col, tex.a * rev_mask * u_alpha);
}
"""

const WORDMARK_SHEEN_SHADER := """
shader_type canvas_item;
uniform float u_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float u_char_offset = 0.0;
uniform float u_sheen_pos = -0.4;
uniform float u_sheen_strength : hint_range(0.0, 1.5) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// Unified global diagonal coordinate across all 3 characters (太 -> 初 -> 坊).
	float gx = u_char_offset + UV.x * 0.3333;
	float diag = gx + (UV.y - 0.5) * 0.26;
	float band = exp(-pow((diag - u_sheen_pos) * 6.5, 2.0));
	float lum = dot(tex.rgb, vec3(0.30, 0.56, 0.14));
	vec3 lit = tex.rgb + vec3(1.0, 0.98, 0.86) * band * u_sheen_strength * (0.48 + 0.52 * lum);
	COLOR = vec4(lit, tex.a * u_alpha);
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
			owner_splash._draw_fg_fx(self)


var elapsed := 0.0
var _clock := 0.0
var _preview_mode := false
var _skipping := false
var _skip_elapsed := 0.0
var _skip_base_curtain := 0.0
var _done := false
var _audio_started := false
var _built := false

var _tex_ring_outer: Texture2D
var _tex_ring_inner: Texture2D
var _tex_emblem_core: Texture2D
var _tex_chars: Array[Texture2D] = []
var _tex_seal: Texture2D
var _tex_spark: Texture2D
var _tex_glow: Texture2D
var _audio_player: AudioStreamPlayer

var _bg_shader_rect: ColorRect
var _bg_mat: ShaderMaterial
var _back_fx: CanvasBackdrop
var _ring_outer_rect: TextureRect
var _ring_outer_mat: ShaderMaterial
var _ring_inner_rect: TextureRect
var _ring_inner_mat: ShaderMaterial
var _core_rect: TextureRect
var _core_mat: ShaderMaterial
var _char_rects: Array[TextureRect] = []
var _char_mats: Array[ShaderMaterial] = []
var _char_fallbacks: Array[Label] = []
var _seal_rect: TextureRect
var _seal_fallback: Control
var _fg_fx: CanvasForeground
var _curtain: ColorRect

var _open_p := 0.0
var _bloom_p := 0.0
var _conv_t := 0.0
var _conv_flash := 0.0
var _divider_p := 0.0
var _subtitle_p := 0.0
var _seal_p := 0.0
var _seal_ring_t := 0.0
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


static func _ease_out_quint(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 5.0)


static func _ease_out_back(x: float, overshoot: float = 1.35) -> float:
	var t := clampf(x, 0.0, 1.0)
	var c3 := overshoot + 1.0
	return 1.0 + c3 * pow(t - 1.0, 3.0) + overshoot * pow(t - 1.0, 2.0)


static func _ease_in_out_cubic(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	return 4.0 * t * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 3.0) * 0.5


static func _stage(t: float, start_s: float, end_s: float) -> float:
	if end_s <= start_s:
		return 1.0 if t >= end_s else 0.0
	return clampf((t - start_s) / (end_s - start_s), 0.0, 1.0)


func _motion_enabled() -> bool:
	if _preview_mode:
		return true
	if Game != null and Game.settings != null:
		return bool(Game.settings.motion)
	return true


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tex_ring_outer = _load_tex(PATH_RING_OUTER)
	_tex_ring_inner = _load_tex(PATH_RING_INNER)
	_tex_emblem_core = _load_tex(PATH_EMBLEM_CORE)
	_tex_chars = [
		_load_tex(PATH_CHAR_TAI),
		_load_tex(PATH_CHAR_CHU),
		_load_tex(PATH_CHAR_FANG),
	]
	_tex_seal = _load_tex(PATH_SEAL)
	_tex_spark = _load_tex(PATH_SPARK)
	_tex_glow = _load_tex(PATH_GLOW)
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


func _make_emblem_layer(tex: Texture2D, sz: Vector2, is_core: bool) -> Array:
	var sh := Shader.new()
	sh.code = GOLD_LEAF_SHEEN_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("u_is_core", 1.0 if is_core else 0.0)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.material = mat
	rect.pivot_offset = sz * 0.5
	UI.place(self, rect, Rect2(EMBLEM_CENTER - sz * 0.5, sz))
	return [rect, mat]


func _build_layers() -> void:
	# Layer 0: Live GLSL cosmic silk aurora, volumetric starlight beams & editorial vignette.
	var bg_shader := Shader.new()
	bg_shader.code = COSMIC_SILK_SHADER
	_bg_mat = ShaderMaterial.new()
	_bg_mat.shader = bg_shader
	_bg_shader_rect = UI.swatch(self, UI.RECT, Color("0a0f1e"))
	_bg_shader_rect.material = _bg_mat

	# Layer 1: 3-depth parallax stars, twin comet orbits, convergence ring pulse & sanctuary aura.
	_back_fx = CanvasBackdrop.new()
	_back_fx.owner_splash = self
	_back_fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.place(self, _back_fx, UI.RECT)

	# Layer 2a: Outer golden celestial astrolabe ring (rotates smoothly clockwise).
	if _tex_ring_outer != null:
		var outer_pair := _make_emblem_layer(_tex_ring_outer, RING_OUTER_SIZE, false)
		_ring_outer_rect = outer_pair[0]
		_ring_outer_mat = outer_pair[1]

	# Layer 2b: Inner turquoise-gold lunar compass ring (counter-rotates smoothly counterclockwise).
	if _tex_ring_inner != null:
		var inner_pair := _make_emblem_layer(_tex_ring_inner, RING_INNER_SIZE, false)
		_ring_inner_rect = inner_pair[0]
		_ring_inner_mat = inner_pair[1]

	# Layer 2c: Central Primora crescent moon + luminous star-flame + rising turquoise-gold curl.
	if _tex_emblem_core != null:
		var core_pair := _make_emblem_layer(_tex_emblem_core, EMBLEM_CORE_SIZE, true)
		_core_rect = core_pair[0]
		_core_mat = core_pair[1]

	# Layer 3: Staggered editorial champagne-to-gold-leaf Songti wordmark 太 初 坊.
	var glyph_names := ["太", "初", "坊"]
	var wm_shader := Shader.new()
	wm_shader.code = WORDMARK_SHEEN_SHADER
	for i in 3:
		var cx: float = WORDMARK_CENTER.x + (float(i) - 1.0) * CHAR_STEP
		var crect := Rect2(Vector2(cx, WORDMARK_CENTER.y) - CHAR_SIZE * 0.5, CHAR_SIZE)
		var tex: Texture2D = _tex_chars[i] if i < _tex_chars.size() else null
		if tex != null:
			var cmat := ShaderMaterial.new()
			cmat.shader = wm_shader
			cmat.set_shader_parameter("u_char_offset", float(i) / 3.0)
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			tr.material = cmat
			tr.pivot_offset = CHAR_SIZE * 0.5
			UI.place(self, tr, crect)
			_char_rects.append(tr)
			_char_mats.append(cmat)
		else:
			var fb := UI.label(self, glyph_names[i], crect, 62, Color("f6dfaa"), UI.CENTER)
			fb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			_char_fallbacks.append(fb)

	# Layer 4: Minimalist crimson-gold vermilion studio chop seal 太初.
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
		UI.panel(_seal_fallback, Rect2(Vector2.ZERO, SEAL_SIZE), Color("9e2420"), Color("e6c278"), 4)
		var sl := UI.label(_seal_fallback, "太\n初", Rect2(Vector2.ZERO, SEAL_SIZE), 16, Color("fff0c8"), UI.CENTER)
		sl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED

	# Layer 5: Foreground orbital sparkles, star-flame glint, golden horizon divider, seal ink-halo, tracked subtitle.
	_fg_fx = CanvasForeground.new()
	_fg_fx.owner_splash = self
	_fg_fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.place(self, _fg_fx, UI.RECT)

	# Layer 6: Deep velvety midnight-indigo transition curtain (seamless into Title screen #0a0f1e).
	_curtain = UI.swatch(self, UI.RECT, Color("0a0f1e"))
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


func _compute_sheen(t: float, s1_a: float, s1_b: float, s2_a: float, s2_b: float) -> Vector2:
	# Returns Vector2(sheen_pos, sheen_strength) across first reveal sheen & second living-hold sheen.
	var p1 := _stage(t, s1_a, s1_b)
	if p1 > 0.001 and p1 < 0.999:
		var pos := lerpf(-0.35, 1.48, _ease_in_out_cubic(p1))
		var strength := sin(p1 * PI) * 1.05
		return Vector2(pos, strength)
	var p2 := _stage(t, s2_a, s2_b)
	if p2 > 0.001 and p2 < 0.999:
		var pos2 := lerpf(-0.35, 1.48, _ease_in_out_cubic(p2))
		var strength2 := sin(p2 * PI) * 0.82
		return Vector2(pos2, strength2)
	return Vector2(-0.6, 0.0)


func _apply_stage() -> void:
	var t := _clock
	var motion := _motion_enabled()

	# Beat 1 (0.00 - 0.55s): Velvety cosmic silk curtain awakening.
	_open_p = _ease_out_cubic(_stage(t, 0.0, 0.40))

	# Beat 5 (3.32 - 4.25s): Serene velvet curtain exit into Title screen (full glory preserved through t = 3.25s!).
	var exit_raw := _stage(t, 3.32, DURATION)
	var exit_p := pow(exit_raw, 1.35)
	_content_alpha = lerpf(1.0, 0.08, pow(exit_raw, 1.25))
	if not _skipping:
		_curtain_alpha = clampf((1.0 - _open_p) * 0.92 + exit_p * 0.98, 0.0, 1.0)

	# Beat 2 (0.55 - 1.35s): Twin comet convergence pulse & volumetric starlight bloom.
	_conv_t = _stage(t, 0.58, 1.48)
	_conv_flash = exp(-pow((t - 0.62) / 0.15, 2.0)) * _stage(t, 0.46, 0.60)
	_bloom_p = _ease_out_cubic(_stage(t, 0.56, 1.38)) * _content_alpha

	if _bg_mat != null:
		_bg_mat.set_shader_parameter("u_time", t if motion else t * 0.25)
		_bg_mat.set_shader_parameter("u_open", _open_p)
		_bg_mat.set_shader_parameter("u_bloom", _bloom_p)
		_bg_mat.set_shader_parameter("u_convergence", _conv_flash * _content_alpha)

	# Synchronized metallic gold-leaf sheen passes (emblem + wordmark).
	var emb_sheen := _compute_sheen(t, 1.24, 2.04, 2.40, 3.12)
	var wm_sheen := _compute_sheen(t, 1.34, 2.18, 2.44, 3.14)
	var breathe := 0.5 + 0.5 * sin(t * 2.9 - 1.1)
	var exit_drift_sc := lerpf(1.0, 1.036, exit_p)

	# Layer 2a: Outer golden astrolabe ring — crisp spring unfurl + continuous clockwise glide.
	var ro_raw := _stage(t, 0.60, 1.28)
	var ro_alpha := _ease_out_cubic(_stage(t, 0.60, 0.92)) * _content_alpha
	if is_instance_valid(_ring_outer_rect) and _ring_outer_mat != null:
		var ro_sc := lerpf(0.46, 1.0, _ease_out_back(ro_raw, 1.18)) * exit_drift_sc
		var spin_in := lerpf(-0.42, 0.0, _ease_out_quint(ro_raw))
		var spin_cont := maxf(0.0, t - 0.60) * (0.165 if motion else 0.02)
		_ring_outer_rect.scale = Vector2(ro_sc, ro_sc)
		_ring_outer_rect.rotation = spin_in + spin_cont
		_ring_outer_mat.set_shader_parameter("u_alpha", ro_alpha)
		_ring_outer_mat.set_shader_parameter("u_reveal", _ease_out_cubic(_stage(t, 0.60, 1.05)))
		_ring_outer_mat.set_shader_parameter("u_sheen_pos", emb_sheen.x)
		_ring_outer_mat.set_shader_parameter("u_sheen_strength", emb_sheen.y * 0.78)

	# Layer 2b: Inner turquoise-gold lunar ring — counter-rotates smoothly counterclockwise!
	var ri_raw := _stage(t, 0.66, 1.34)
	var ri_alpha := _ease_out_cubic(_stage(t, 0.66, 0.98)) * _content_alpha
	if is_instance_valid(_ring_inner_rect) and _ring_inner_mat != null:
		var ri_sc := lerpf(0.38, 1.0, _ease_out_back(ri_raw, 1.28)) * exit_drift_sc
		var spin_in_i := lerpf(0.56, 0.0, _ease_out_quint(ri_raw))
		var spin_cont_i := -maxf(0.0, t - 0.66) * (0.245 if motion else 0.03)
		_ring_inner_rect.scale = Vector2(ri_sc, ri_sc)
		_ring_inner_rect.rotation = spin_in_i + spin_cont_i
		_ring_inner_mat.set_shader_parameter("u_alpha", ri_alpha)
		_ring_inner_mat.set_shader_parameter("u_reveal", _ease_out_cubic(_stage(t, 0.66, 1.10)))
		_ring_inner_mat.set_shader_parameter("u_sheen_pos", emb_sheen.x)
		_ring_inner_mat.set_shader_parameter("u_sheen_strength", emb_sheen.y * 0.70)

	# Layer 2c: Central Primora emblem core — anticipation + overshoot + organic breathing hover + gold sheen!
	var co_raw := _stage(t, 0.70, 1.34)
	var co_alpha := _ease_out_cubic(_stage(t, 0.70, 1.02)) * _content_alpha
	if is_instance_valid(_core_rect) and _core_mat != null:
		var co_sc := lerpf(0.66, 1.0, _ease_out_back(co_raw, 1.45)) * (1.0 + 0.011 * breathe * _bloom_p) * exit_drift_sc
		var hover_y := sin(t * 2.15) * (2.8 if motion else 0.0) * _bloom_p
		_core_rect.position = EMBLEM_CENTER - EMBLEM_CORE_SIZE * 0.5 + Vector2(0.0, -4.0 + hover_y)
		_core_rect.scale = Vector2(co_sc, co_sc)
		_core_mat.set_shader_parameter("u_alpha", co_alpha)
		_core_mat.set_shader_parameter("u_reveal", _ease_out_cubic(_stage(t, 0.70, 1.24)))
		_core_mat.set_shader_parameter("u_sheen_pos", emb_sheen.x)
		_core_mat.set_shader_parameter("u_sheen_strength", emb_sheen.y)
		_core_mat.set_shader_parameter("u_breathe", breathe * _bloom_p)

	# Beat 3 (1.25 - 2.05s): Editorial Songti wordmark 太 -> 初 -> 坊 staggered upward reveal + gold sheen.
	for i in 3:
		var c_start := 1.25 + float(i) * 0.13
		var c_end := c_start + 0.44
		var cp := _ease_out_cubic(_stage(t, c_start, c_end))
		var lift := lerpf(22.0, 0.0, cp)
		var csc := lerpf(0.93, 1.0, cp)
		var cx: float = WORDMARK_CENTER.x + (float(i) - 1.0) * CHAR_STEP
		var base_pos := Vector2(cx, WORDMARK_CENTER.y + lift) - CHAR_SIZE * 0.5
		if i < _char_rects.size():
			_char_rects[i].position = base_pos
			_char_rects[i].scale = Vector2(csc, csc)
			_char_mats[i].set_shader_parameter("u_alpha", cp * _content_alpha)
			_char_mats[i].set_shader_parameter("u_sheen_pos", wm_sheen.x)
			_char_mats[i].set_shader_parameter("u_sheen_strength", wm_sheen.y)
		elif i < _char_fallbacks.size():
			_char_fallbacks[i].position = base_pos
			_char_fallbacks[i].modulate.a = cp * _content_alpha

	# Hairline golden horizon rule & rotating central 4-point celestial star.
	_divider_p = _ease_out_cubic(_stage(t, 1.50, 2.08))

	# Minimalist vermilion seal 太初 — delicate elastic stamp + expanding ink-gold halo ring!
	var seal_raw := _stage(t, 1.78, 2.18)
	_seal_p = _ease_out_cubic(seal_raw)
	_seal_ring_t = _stage(t, 1.80, 2.52)
	var seal_alpha := _ease_out_cubic(_stage(t, 1.78, 1.94)) * _content_alpha
	var seal_sc := lerpf(1.42, 1.0, _ease_out_back(seal_raw, 1.55)) if seal_raw > 0.0 else 1.42
	var seal_rot := lerpf(-0.11, 0.0, _ease_out_cubic(seal_raw))
	if is_instance_valid(_seal_rect):
		_seal_rect.scale = Vector2(seal_sc, seal_sc)
		_seal_rect.rotation = seal_rot
		_seal_rect.modulate.a = seal_alpha
	elif is_instance_valid(_seal_fallback):
		_seal_fallback.scale = Vector2(seal_sc, seal_sc)
		_seal_fallback.rotation = seal_rot
		_seal_fallback.modulate.a = seal_alpha

	# Subtitle PRIMORA STUDIO — smooth opacity + tracking expansion.
	_subtitle_p = _ease_out_cubic(_stage(t, 1.70, 2.26))

	if is_instance_valid(_curtain):
		_curtain.modulate.a = _curtain_alpha
		_curtain.visible = _curtain_alpha > 0.004

	if is_instance_valid(_back_fx):
		_back_fx.queue_redraw()
	if is_instance_valid(_fg_fx):
		_fg_fx.queue_redraw()


func _comet_pos(which: int, u: float) -> Vector2:
	# Opposing graceful logarithmic-elliptical spiral orbits converging at EMBLEM_CENTER.
	# which == 0: Antique Gold comet (upper-left arc -> center).
	# which == 1: Abyssal Turquoise comet (lower-right arc -> center).
	var t := clampf(u, 0.0, 1.0)
	var ease_r := pow(1.0 - t, 1.38)
	var base_ang := -2.62 if which == 0 else 0.52
	var sweep := 2.48 * _ease_in_out_cubic(t)
	var ang := base_ang + sweep
	var rx := 680.0 * ease_r
	var ry := 305.0 * ease_r
	return EMBLEM_CENTER + Vector2(cos(ang) * rx, sin(ang) * ry)


func _draw_ring_stroke(c: Control, center: Vector2, radius: float, col: Color, width: float) -> void:
	if radius <= 1.0 or col.a <= 0.003:
		return
	# Soft optical glow aura behind crisp razor hairline ring
	c.draw_arc(center, radius, 0.0, TAU, 88, Color(col.r, col.g, col.b, col.a * 0.22), width * 4.2, true)
	c.draw_arc(center, radius, 0.0, TAU, 88, Color(col.r, col.g, col.b, col.a * 0.45), width * 2.0, true)
	c.draw_arc(center, radius, 0.0, TAU, 88, col, width, true)


func _draw_back_fx(c: Control) -> void:
	var t := _clock
	var mscale := 1.0 if _motion_enabled() else 0.18
	var star_vis := _ease_out_cubic(_stage(t, 0.04, 0.55)) * _content_alpha

	# 1. Three parallax depths of twinkling constellations & drifting bioluminescent dust motes.
	if star_vis > 0.005:
		# Depth 0 (Far): Delicate pinpoint starfield twinkling calmly.
		for i in STAR_FAR_COUNT:
			var fi := float(i + 1)
			var sx := fposmod(fi * 0.7548776662 + 0.07, 1.0) * 1380.0 + 30.0
			var sy := fposmod(fi * 0.5698402910 + 0.13, 1.0) * 750.0 + 30.0
			var drift_x := sin(t * 0.25 * mscale + fi) * 3.5
			var drift_y := -t * 3.2 * mscale
			var py := fposmod(sy + drift_y - 30.0, 750.0) + 30.0
			var tw := 0.5 + 0.5 * sin(t * (1.8 + float(i % 5) * 0.45) + fi * 2.71)
			var sa := (0.16 + 0.54 * tw * tw) * star_vis
			var scol := Color("fff2cc", sa) if (i % 4 != 0) else Color("8bf4e6", sa * 0.92)
			var ssz := 7.0 + float(i % 3) * 3.2 + tw * 3.5
			if _tex_spark != null:
				c.draw_texture_rect(_tex_spark, Rect2(Vector2(sx + drift_x - ssz * 0.5, py - ssz * 0.5), Vector2(ssz, ssz)), false, scol)

		# Depth 1 (Mid): Drifting warm antique-gold & turquoise starlight motes.
		for j in MOTE_MID_COUNT:
			var fj := float(j + 31)
			var bx := fposmod(fj * 0.6180339887 + 0.19, 1.0) * 1320.0 + 60.0
			var by := fposmod(fj * 0.4142135624 + 0.27, 1.0) * 730.0 + 40.0
			var speed := 11.0 + float(j % 4) * 3.8
			var sway := sin(t * (0.72 + float(j % 3) * 0.22) * mscale + fj * 1.37) * 18.0
			var mx := bx + sway
			var my := fposmod(by - t * speed * mscale - 40.0, 730.0) + 40.0
			var tw := 0.5 + 0.5 * sin(t * (2.4 + float(j % 4) * 0.55) + fj * 1.91)
			var ma := (0.20 + 0.52 * tw) * star_vis
			var mcol := Color("f8d482", ma) if (j % 3 != 0) else Color("66edd9", ma * 0.88)
			var msz := (11.0 + float(j % 4) * 4.5) * (0.78 + 0.30 * tw)
			if _tex_spark != null:
				c.draw_texture_rect(_tex_spark, Rect2(Vector2(mx - msz * 0.5, my - msz * 0.5), Vector2(msz, msz)), false, mcol)

	# 2. Subtle ambient warm sanctuary glow behind the emblem + subtle cyan upper curl mist glow.
	if _bloom_p > 0.005 and _tex_glow != null:
		var pulse := 0.5 + 0.5 * sin(t * 2.6)
		var gr := 230.0 + 18.0 * pulse
		c.draw_texture_rect(
			_tex_glow,
			Rect2(EMBLEM_CENTER - Vector2(gr, gr), Vector2(gr * 2.0, gr * 2.0)),
			false,
			Color("f0bd5e", (0.20 + 0.06 * pulse) * _bloom_p)
		)
		var cr := 124.0 + 10.0 * sin(t * 2.2 + 1.1)
		c.draw_texture_rect(
			_tex_glow,
			Rect2(EMBLEM_CENTER + Vector2(0.0, -56.0) - Vector2(cr, cr), Vector2(cr * 2.0, cr * 2.0)),
			false,
			Color("5be6d4", (0.14 + 0.04 * pulse) * _bloom_p)
		)

	# 3. Beat 1 (0.04 - 0.72s): Two glowing opposing celestial comets with luminous stardust trails!
	var comet_u := _stage(t, 0.04, 0.62)
	var comet_fade := 1.0 - _ease_out_cubic(_stage(t, 0.60, 0.82))
	if comet_u > 0.002 and comet_fade > 0.005:
		var colors := [Color("ffdc82"), Color("64f0dc")]
		var trail_span := 0.42
		var segs := 32
		for which in 2:
			var base_col: Color = colors[which]
			var prev_pt := Vector2.ZERO
			for s in segs + 1:
				var f := float(s) / float(segs)  # 0 = tail tip, 1 = comet head
				var su := clampf(comet_u - (1.0 - f) * trail_span, 0.0, 1.0)
				var pt := _comet_pos(which, su)
				if s > 0 and su > 0.001:
					var seg_a := pow(f, 1.75) * 0.84 * comet_fade * _open_p
					var w := lerpf(1.0, 6.0, pow(f, 1.5))
					# Soft luminous ribbon bloom + crisp core filament
					c.draw_line(prev_pt, pt, Color(base_col, seg_a * 0.28), w * 3.0, true)
					c.draw_line(prev_pt, pt, Color(base_col, seg_a), w, true)
					c.draw_line(prev_pt, pt, Color(Color("fffaf0"), seg_a * 0.72), w * 0.40, true)
					# Sparkling stardust beads drifting delicately along the wake
					if s % 2 == 0 and f > 0.14 and _tex_spark != null:
						var jitter := Vector2(sin(float(s) * 4.7 + float(which) * 2.1), cos(float(s) * 3.9 + float(which) * 1.7)) * (1.0 - f * 0.75) * 16.0
						var bsz := lerpf(7.0, 18.0, f)
						c.draw_texture_rect(
							_tex_spark,
							Rect2(pt + jitter - Vector2(bsz, bsz) * 0.5, Vector2(bsz, bsz)),
							false,
							Color(base_col, seg_a * 0.90)
						)
				prev_pt = pt

			# Radiant comet head
			var head := _comet_pos(which, comet_u)
			var head_a := _ease_out_cubic(_stage(comet_u, 0.0, 0.16)) * comet_fade
			if _tex_glow != null:
				var hr := 46.0
				c.draw_texture_rect(_tex_glow, Rect2(head - Vector2(hr, hr), Vector2(hr * 2.0, hr * 2.0)), false, Color(base_col, 0.62 * head_a))
			if _tex_spark != null:
				var hsz := 52.0
				c.draw_texture_rect(_tex_spark, Rect2(head - Vector2(hsz, hsz) * 0.5, Vector2(hsz, hsz)), false, Color("fffaf0", 0.98 * head_a))

		# Anticipatory central ember awakening right before the comets meet.
		var pre_ember := _ease_in_out_cubic(_stage(t, 0.22, 0.60)) * comet_fade
		if pre_ember > 0.005 and _tex_glow != null:
			var pr := lerpf(28.0, 106.0, pre_ember)
			c.draw_texture_rect(_tex_glow, Rect2(EMBLEM_CENTER - Vector2(pr, pr), Vector2(pr * 2.0, pr * 2.0)), false, Color("ffe29c", 0.36 * pre_ember))

	# 4. Beat 2 (0.58 - 1.48s): Crisp concentric convergence star-burst bloom (`ring_pulse`) & 8-spark scatter!
	if _conv_t > 0.001 and _conv_t < 0.999:
		var r1 := lerpf(16.0, 268.0, _ease_out_quint(_conv_t))
		var a1 := pow(1.0 - _conv_t, 1.50) * 0.84 * _content_alpha
		_draw_ring_stroke(c, EMBLEM_CENTER, r1, Color("f6d588", a1), lerpf(2.8, 0.9, _conv_t))

		var t2 := clampf((_conv_t - 0.08) / 0.92, 0.0, 1.0)
		if t2 > 0.001:
			var r2 := lerpf(12.0, 206.0, _ease_out_cubic(t2))
			var a2 := pow(1.0 - t2, 1.60) * 0.72 * _content_alpha
			_draw_ring_stroke(c, EMBLEM_CENTER, r2, Color("66eedb", a2), lerpf(2.0, 0.7, t2))

		# Radial starburst flash at convergence moment
		if _conv_flash > 0.01:
			if _tex_glow != null:
				var fr := lerpf(90.0, 210.0, _conv_t)
				c.draw_texture_rect(_tex_glow, Rect2(EMBLEM_CENTER - Vector2(fr, fr), Vector2(fr * 2.0, fr * 2.0)), false, Color("fff0c4", 0.62 * _conv_flash * _content_alpha))
			if _tex_spark != null:
				var ssz := lerpf(64.0, 220.0, _ease_out_cubic(minf(_conv_t * 2.2, 1.0)))
				c.draw_texture_rect(_tex_spark, Rect2(EMBLEM_CENTER - Vector2(ssz, ssz) * 0.5, Vector2(ssz, ssz)), false, Color("fffbe8", 0.92 * _conv_flash * _content_alpha))

		# 8 delicate stardust sparks scattering outward from the convergence lock
		if _tex_spark != null:
			for k in 8:
				var ang := float(k) * (TAU / 8.0) + 0.39
				var sp_r := lerpf(24.0, 215.0 + float(k % 2) * 34.0, _ease_out_cubic(_conv_t))
				var sp_pos := EMBLEM_CENTER + Vector2(cos(ang), sin(ang)) * sp_r
				var sp_a := sin(_conv_t * PI) * (1.0 - _conv_t * 0.55) * 0.85 * _content_alpha
				var sp_sz := lerpf(20.0, 7.0, _conv_t)
				var sp_col := Color("ffe294", sp_a) if (k % 2 == 0) else Color("7af4e4", sp_a)
				c.draw_texture_rect(_tex_spark, Rect2(sp_pos - Vector2(sp_sz, sp_sz) * 0.5, Vector2(sp_sz, sp_sz)), false, sp_col)


func _draw_fg_fx(c: Control) -> void:
	var t := _clock
	var motion := _motion_enabled()
	var mscale := 1.0 if motion else 0.18

	# 1. Foreground soft-bokeh parallax dust motes (Depth 2 — subtle editorial atmospheric depth).
	var near_vis := _ease_out_cubic(_stage(t, 0.25, 0.95)) * _content_alpha
	if near_vis > 0.005 and _tex_glow != null:
		for n in MOTE_NEAR_COUNT:
			var fn := float(n + 71)
			var bx := fposmod(fn * 0.7236067977 + 0.05, 1.0) * 1360.0 + 40.0
			var by := fposmod(fn * 0.3819660113 + 0.31, 1.0) * 760.0 + 25.0
			var sway := sin(t * 0.55 * mscale + fn * 1.7) * 24.0
			var py := fposmod(by - t * (19.0 + float(n % 3) * 5.0) * mscale - 25.0, 760.0) + 25.0
			var tw := 0.5 + 0.5 * sin(t * 1.9 + fn * 2.3)
			var sz := 16.0 + float(n % 3) * 7.0
			var col := Color("f8d688", (0.08 + 0.12 * tw) * near_vis) if (n % 2 == 0) else Color("66e8d8", (0.07 + 0.10 * tw) * near_vis)
			c.draw_texture_rect(_tex_glow, Rect2(Vector2(bx + sway - sz * 0.5, py - sz * 0.5), Vector2(sz, sz)), false, col)

	# 2. Living Hold orbiting celestial sparkles & rhythmic star-flame glint over emblem.
	if _bloom_p > 0.01 and _tex_spark != null:
		var pulse := 0.5 + 0.5 * sin(t * 3.1 - 0.8)
		# Delicate rhythmic glint centered on the crescent's luminous star-flame
		var flame_pos := EMBLEM_CENTER + Vector2(1.0, -7.0)
		var fsz := 38.0 + 10.0 * pulse
		c.draw_texture_rect(
			_tex_spark,
			Rect2(flame_pos - Vector2(fsz, fsz) * 0.5, Vector2(fsz, fsz)),
			false,
			Color("fff8dc", (0.34 + 0.24 * pulse) * _bloom_p)
		)

		# 4 gracefully orbiting celestial starlight sparkles gliding around the astrolabe!
		var orb_vis := _ease_out_cubic(_stage(t, 1.10, 1.75)) * _content_alpha
		if orb_vis > 0.01:
			for o in 4:
				var fo := float(o)
				var speed := (0.68 if o % 2 == 0 else -0.52) * (1.0 if motion else 0.15)
				var ang := t * speed + fo * 1.57 + 0.45
				var tilt := 0.22 if o % 2 == 0 else -0.28
				var rx := 196.0 + float(o % 2) * 28.0
				var ry := 168.0 - float(o % 2) * 18.0
				var lx := cos(ang) * rx
				var ly := sin(ang) * ry
				var rot_p := Vector2(lx * cos(tilt) - ly * sin(tilt), lx * sin(tilt) + ly * cos(tilt))
				var pos := EMBLEM_CENTER + rot_p
				var tw := 0.35 + 0.65 * pow(0.5 + 0.5 * sin(t * (3.2 + fo * 0.7) + fo * 2.1), 2.0)
				var ssz := (15.0 + 11.0 * tw)
				var ocol := Color("ffe9a6", 0.88 * tw * orb_vis) if (o % 2 == 0) else Color("82f6e6", 0.82 * tw * orb_vis)
				c.draw_texture_rect(_tex_spark, Rect2(pos - Vector2(ssz, ssz) * 0.5, Vector2(ssz, ssz)), false, ocol)

	# 3. Beat 3: Hairline golden horizon rule drawing symmetrically outward from a rotating 4-point star diamond!
	if _divider_p > 0.005:
		var half_w := DIVIDER_HALF_W * _divider_p
		var da := _divider_p * _content_alpha
		if half_w > 18.0:
			var segs := 28
			for side: float in [-1.0, 1.0]:
				for s in segs:
					var f0 := float(s) / float(segs)
					var f1 := float(s + 1) / float(segs)
					var x0: float = 720.0 + side * (18.0 + (half_w - 18.0) * f0)
					var x1: float = 720.0 + side * (18.0 + (half_w - 18.0) * f1)
					var fade := pow(1.0 - (f0 + f1) * 0.5, 1.45)
					c.draw_line(
						Vector2(x0, DIVIDER_Y),
						Vector2(x1, DIVIDER_Y),
						Color("ebd088", 0.90 * fade * da),
						1.4,
						true
					)

		# Slender rotating central 4-point celestial star diamond!
		var star_ang := t * (0.78 if motion else 0.0)
		var r_out := 8.8 * _divider_p
		var r_in := 2.0 * _divider_p
		var pts := PackedVector2Array()
		for k in 8:
			var a := star_ang + float(k) * (PI * 0.25)
			var rr := r_out if (k % 2 == 0) else r_in
			pts.append(Vector2(720.0 + cos(a) * rr, DIVIDER_Y + sin(a) * rr))
		c.draw_colored_polygon(pts, Color("f8de9a", 0.98 * da))
		if r_in > 0.8:
			c.draw_circle(Vector2(720.0, DIVIDER_Y), 1.5 * _divider_p, Color("7af6e6", 0.95 * da))
		if _tex_spark != null:
			var dsz := 30.0 * _divider_p
			c.draw_texture_rect(_tex_spark, Rect2(Vector2(720.0 - dsz * 0.5, DIVIDER_Y - dsz * 0.5), Vector2(dsz, dsz)), false, Color("fff6dc", 0.52 * da))

	# 4. Beat 3: Vermilion seal landing — luminous expanding ink-gold halo ring + starlight glint!
	if _seal_p > 0.005:
		if _tex_glow != null:
			var sgr := 44.0
			c.draw_texture_rect(
				_tex_glow,
				Rect2(SEAL_CENTER - Vector2(sgr, sgr), Vector2(sgr * 2.0, sgr * 2.0)),
				false,
				Color("d44a3a", 0.22 * _seal_p * _content_alpha)
			)
		if _seal_ring_t > 0.001 and _seal_ring_t < 0.999:
			var rt := _ease_out_cubic(_seal_ring_t)
			var rr := lerpf(26.0, 62.0, rt)
			var ra := pow(1.0 - _seal_ring_t, 1.55) * 0.72 * _content_alpha
			_draw_ring_stroke(c, SEAL_CENTER, rr, Color("f4cc7c", ra), lerpf(1.8, 0.6, rt))
			_draw_ring_stroke(c, SEAL_CENTER, rr * 0.80, Color("d8423a", ra * 0.78), lerpf(1.4, 0.5, rt))
			if _tex_spark != null:
				var bsz := lerpf(20.0, 56.0, rt)
				c.draw_texture_rect(
					_tex_spark,
					Rect2(SEAL_CENTER + Vector2(18.0, -18.0) - Vector2(bsz, bsz) * 0.5, Vector2(bsz, bsz)),
					false,
					Color("fff0c2", pow(1.0 - _seal_ring_t, 1.3) * 0.88 * _content_alpha)
				)

	# 5. Beat 3: Editorial subtitle `PRIMORA STUDIO` with smooth letter-tracking expansion!
	if _subtitle_p > 0.005:
		var font: Font = UI.FONT
		var fsize := 17
		var tracking := lerpf(3.2, 11.4, _subtitle_p)
		var sub_y := SUBTITLE_Y + lerpf(8.0, 0.0, _subtitle_p)
		var sa := _subtitle_p * _content_alpha

		var widths: Array[float] = []
		var total_w := 0.0
		var n_chars := SUBTITLE_TEXT.length()
		for i in n_chars:
			var ch := SUBTITLE_TEXT.substr(i, 1)
			var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
			if ch == " ":
				w = 14.0
			widths.append(w)
			total_w += w
			if i < n_chars - 1:
				total_w += tracking

		var cursor_x := 720.0 - total_w * 0.5
		var col_main := Color("e8d8b5", 0.90 * sa)
		var col_soft := Color("f5d284", 0.22 * sa)
		for i in n_chars:
			var ch := SUBTITLE_TEXT.substr(i, 1)
			if ch != " ":
				# Delicate luminous warm breath behind each letter (no muddy black shadow!)
				c.draw_string(font, Vector2(cursor_x, sub_y + 0.5), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col_soft)
				c.draw_string(font, Vector2(cursor_x, sub_y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col_main)
			cursor_x += widths[i] + tracking
