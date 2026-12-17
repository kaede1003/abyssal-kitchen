extends RefCounted
## Visibility belongs to the active expedition. Only the established one-bit
## survey persists. A wall is visible from its near side and stops the ray.
const SMOKE = preload("res://game/art/strata/fog.png")
const CELLS := Vector2i(97, 81)
const WIDTH := 97
const HALF := 48
const TILE := 20
const SCREEN := Vector2(480, 270)
const EFFECT := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D chart : repeat_disable, filter_linear;
uniform sampler2D smoke : repeat_disable, filter_nearest;
uniform vec2 camera;
void fragment() {
	vec2 world = camera + (floor(UV * vec2(960.0, 540.0)) + vec2(0.5)) * 0.5;
	vec2 cell = world / 20.0 + vec2(48.0, 0.0);
	vec2 bounds = vec2(97.0, 81.0);
	bool inside = cell.x >= 0.0 && cell.x < 97.0 && cell.y >= 0.0 && cell.y < 81.0;
	vec2 flags = inside ? texelFetch(chart, ivec2(floor(cell)), 0).rg : vec2(0.0);
	float row = mod(floor(cell.x), 4.0) + 4.0 * mod(floor(cell.y), 4.0);
	vec2 texel = vec2(0.0, row * 40.0) + floor(fract(cell) * 40.0) + vec2(0.5);
	vec3 dark = textureLod(smoke, texel / 640.0, 0.0).rgb;
	vec3 result;
	if (world.y < 0.0) {
		result = textureLod(scene, SCREEN_UV, 0.0).rgb;
	} else if (flags.g < 0.5) {
		// Unmapped pixels never sample the scene. The same pixel must
		// result whether a wall, a flare, or a monster is hidden behind it.
		result = dark;
	} else {
		vec3 source = textureLod(scene, SCREEN_UV, 0.0).rgb;
		vec2 transition = textureLod(chart, cell / bounds, 0.0).rg;
		float contour = smoothstep(0.5, 0.98, transition.g);
		float luminance = dot(source, vec3(0.2126, 0.7152, 0.0722));
		vec3 memory = vec3(luminance * 0.58);
		if (flags.r < 0.5) {
			result = mix(vec3(0.027), memory, contour);
		} else {
			float rim = smoothstep(0.5, 0.98, transition.r);
			result = mix(dark, mix(memory, source, rim), contour);
		}
	}
	COLOR = vec4(result, 1.0);
}
"""
var visible := PackedByteArray()
var _live := PackedInt32Array()
var _chart: Image
var _atlas: ImageTexture
var _filter: ShaderMaterial
var _capture: BackBufferCopy
var _layer: ColorRect
var _revision := -1
var _battle := false
var _poll := 0.0


func _init() -> void:
	visible.resize(CELLS.x * CELLS.y)


func install(view: CanvasItem) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Children are painted after every draw operation of their parent,
	# including impact sparks and the pointer. The HUD is the next sibling.
	var capture := BackBufferCopy.new()
	capture.name = "UndergroundFrame"
	capture.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	view.add_child(capture)
	_capture = capture
	var layer := ColorRect.new()
	layer.name = "SurveyFilter"
	layer.size = SCREEN
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_filter = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = EFFECT
	_filter.shader = shader
	if _chart == null:
		_chart = Image.create(CELLS.x, CELLS.y, false, Image.FORMAT_RGB8)
	_atlas = ImageTexture.create_from_image(_chart)
	_filter.set_shader_parameter("chart", _atlas)
	_filter.set_shader_parameter("smoke", SMOKE)
	layer.material = _filter
	view.add_child(layer)
	_layer = layer


func project(camera: Vector2) -> bool:
	if not _filter:
		return false
	# Ruin lights are attached lazily during _draw. Copy their complete
	# output before the final filter, without changing the HUD's z-index.
	var stage := _layer.get_parent()
	var last := stage.get_child_count() - 1
	if _layer.get_index() != last:
		stage.move_child(_capture, last)
		stage.move_child(_layer, last)
	_filter.set_shader_parameter("camera", camera.round())
	return true


func needs_refresh(mine, t: float, battle: bool) -> bool:
	if battle != _battle:
		return true
	if mine._art != null:
		return _revision != mine._art.revision
	return t >= _poll


static func opaque(mine, x: int, y: int) -> bool:
	# A waist-high pot or a supply box cannot blot out a whole chamber.
	return mine.tile(x, y) not in ["air", "water", "swamp", "lava", "site_pot", "site_crate", "site_chest"]


static func ray(mine, a: Vector2i, b: Vector2i) -> bool:
	# Integer supercover. At a diagonal corner both adjoining opaque cells
	# block the ray. A single wall does not hide an open passage alongside it.
	var dx := absi(b.x - a.x)
	var dy := absi(b.y - a.y)
	var sx := signi(b.x - a.x)
	var sy := signi(b.y - a.y)
	var error := dy - dx
	var x := a.x
	var y := a.y
	while x != b.x or y != b.y:
		if error == 0:
			if opaque(mine, x + sx, y) and opaque(mine, x, y + sy):
				return false
			x += sx
			y += sy
			error += 2 * (dy - dx)
		elif error < 0:
			x += sx
			error += 2 * dy
		else:
			y += sy
			error -= 2 * dx
		if x == b.x and y == b.y:
			return true
		if opaque(mine, x, y):
			return false
	return true


func _mark(seen: PackedByteArray, x: int, y: int) -> void:
	var i := y * WIDTH + x + HALF
	if visible[i]:
		return
	visible[i] = 1
	seen[i] = 1
	_live.append(i)
	if _chart:
		_chart.set_pixel(x + HALF, y, Color(1, 1, 0))


func scan(mine, focus: Vector2i, seen: PackedByteArray, battle: bool, t: float) -> void:
	if seen.size() != CELLS.x * CELLS.y:
		return
	if not _chart and DisplayServer.get_name() != "headless":
		_chart = Image.create(CELLS.x, CELLS.y, false, Image.FORMAT_RGB8)
		for i in seen.size():
			if seen[i]:
				_chart.set_pixel(i % WIDTH, i / WIDTH, Color(0, 1, 0))
	for i in _live:
		visible[i] = 0
		if _chart:
			_chart.set_pixel(i % WIDTH, i / WIDTH, Color(0, 1, 0))
	_live.clear()
	_poll = t + 0.12
	_revision = mine._art.revision if mine._art != null else -1
	_battle = battle
	var vertical := lerpf(8.0, 6.5, smoothstep(5, 79, focus.y))
	var horizontal := lerpf(11.5, 9.0, smoothstep(5, 79, focus.y))
	var eye := focus + Vector2i.UP
	var upper := focus.y > 0 and not opaque(mine, eye.x, eye.y)
	for y in range(maxi(0, focus.y - 8), mini(mine.DEPTH, focus.y + 8) + 1):
		for x in range(maxi(-HALF, focus.x - 13), mini(HALF, focus.x + 13) + 1):
			if focus.y < 0 and y == 0:
				_mark(seen, x, y)
				continue
			var u := (x - focus.x) / horizontal
			var v := (y - focus.y) / vertical
			if u * u + v * v > 1.0:
				continue
			var end := Vector2i(x, y)
			if ray(mine, focus, end) or (upper and ray(mine, eye, end)):
				_mark(seen, x, y)
	# Exposed wall faces belong to the same line of sight as the open
	# air touching them. Stop at that first face, even inside a rich seam.
	var open_count := _live.size()
	for i in open_count:
		var p := Vector2i(_live[i] % WIDTH - HALF, _live[i] / WIDTH)
		if opaque(mine, p.x, p.y):
			continue
		for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q := p + direction
			if q.y >= 0 and q.y <= mine.DEPTH and absi(q.x) <= HALF and opaque(mine, q.x, q.y):
				_mark(seen, q.x, q.y)
	# The open ancient chamber lights its full width for boss tells. Its
	# outside walls still stop exploration into the galleries behind them.
	var gate: Vector2i = mine.gate
	if battle or (absi(focus.x - gate.x) <= 8 and focus.y > gate.y and focus.y <= gate.y + 8):
		for y in range(gate.y, gate.y + 10):
			for x in range(gate.x - 9, gate.x + 10):
				_mark(seen, x, y)
	if _atlas:
		_atlas.update(_chart)
