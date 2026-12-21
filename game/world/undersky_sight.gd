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
uniform sampler2D slate : repeat_enable, filter_nearest;
uniform vec2 camera;
// A striking guard lights known rock only. This cannot mark a cell,
// enable targeting through a wall, or sample unexplored pixels.
uniform vec3 strike_light = vec3(0.0);
uniform vec3 velvet=vec3(.025,.064,.104);
"""+preload("res://game/world/survey_light.gd").BEAM+"""
void fragment() {
	vec2 world = camera + UV * vec2(480.0, 270.0);
	vec2 bounds = vec2(textureSize(chart, 0));
	vec2 cell = world / 20.0 + vec2(floor(bounds.x * 0.5), 0.0);
	bool inside = cell.x >= 0.0 && cell.x < bounds.x && cell.y >= 0.0 && cell.y < bounds.y;
	vec2 flags = inside ? texelFetch(chart, ivec2(floor(cell)), 0).rg : vec2(0.0);
	float row = mod(floor(cell.x), 4.0) + 4.0 * mod(floor(cell.y), 4.0);
	vec2 texel = vec2(0.0, row * 40.0) + floor(fract(cell) * 40.0) + vec2(0.5);
	vec3 dark = textureLod(smoke, texel / 640.0, 0.0).rgb;
	// An independent, opaque charcoal print for uncharted paper. Its
	// coordinates do not depend on a seed, the current cut or scene light.
	vec2 fold = vec2(world.x*.00114+world.y*.00017,world.y*.00147);
	vec3 rock = textureLod(slate,fold+vec2(.154,.649),0.0).rgb;
	float wash = smoothstep(.05,.55,dot(rock,vec3(.3,.55,.15)));
	dark = min(vec3(.108),dark*.66+velvet*(.19+.42*wash));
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
			float glow = strike_light.z * (1.0 - smoothstep(24.0, 117.0, distance(world, strike_light.xy)));
			result = mix(vec3(0.027), mix(memory, source, glow), contour);
		} else {
			float rim = smoothstep(0.5, 0.98, transition.r);
			if (survey_focus.x>0.0) { source=survey(source,world); }
			result = mix(dark, mix(memory, source, rim), contour);
		}
	}
	COLOR = vec4(result, 1.0);
}
"""
var visible := PackedByteArray()
var cells := CELLS
var half := HALF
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
	visible.resize(cells.x * cells.y)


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
		_chart = Image.create(cells.x, cells.y, false, Image.FORMAT_RGB8)
	_atlas = ImageTexture.create_from_image(_chart)
	_filter.set_shader_parameter("chart", _atlas)
	_filter.set_shader_parameter("smoke", SMOKE)
	_filter.set_shader_parameter("slate", preload("res://game/art/strata/matrix.png"))
	if view.is_inside_tree():
		var game:=view.get_node_or_null("/root/Game")
		if game and "s" in game:
			var theme:int=clampi(int(game.s.get("world",{}).get("theme",0)),0,16)
			var tint:Color=preload("res://game/world/cavern_sculpt.gd").TINT[theme]
			var shade:=Vector3(.021,.047,.093)+Vector3(tint.r,tint.g,tint.b)*.026
			_filter.set_shader_parameter("velvet",shade)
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
	var light:Vector3=stage.guardian_light() if stage.has_method("guardian_light") else Vector3.ZERO
	_filter.set_shader_parameter("strike_light",light)
	if stage.has_method("survey_light"):stage.survey_light(_filter)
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
	var i := y * cells.x + x + half
	if visible[i]:
		return
	visible[i] = 1
	seen[i] = 1
	_live.append(i)
	if _chart:
		_chart.set_pixel(x + half, y, Color(1, 1, 0))


func scan(mine, focus: Vector2i, seen: PackedByteArray, battle: bool, t: float, lamp := 0, prism:=0) -> void:
	if cells.x!=mine.width or cells.y!=mine.depth+1:
		cells=Vector2i(mine.width,mine.depth+1)
		half=mine.half_width
		visible.resize(cells.x*cells.y)
		visible.fill(0)
		_live.clear()
		_chart=null
	if seen.size() != cells.x * cells.y:
		return
	if not _chart and DisplayServer.get_name() != "headless":
		_chart = Image.create(cells.x, cells.y, false, Image.FORMAT_RGB8)
		for i in seen.size():
			if seen[i]:
				_chart.set_pixel(i % cells.x, i / cells.x, Color(0, 1, 0))
	for i in _live:
		visible[i] = 0
		if _chart:
			_chart.set_pixel(i % cells.x, i / cells.x, Color(0, 1, 0))
	_live.clear()
	_poll = t + 0.12
	_revision = mine._art.revision if mine._art != null else -1
	_battle = battle
	var extra := clampi(lamp,0,3)
	var vertical := lerpf(8.0, 6.5, smoothstep(5, 79, focus.y)) + extra
	var horizontal := lerpf(11.5, 9.0, smoothstep(5, 79, focus.y)) + extra
	if prism and lamp>0:
		vertical*=1.+.15*prism
		horizontal*=1.+.15*prism
		extra+=2*prism
	var eye := focus + Vector2i.UP
	var upper := focus.y > 0 and not opaque(mine, eye.x, eye.y)
	for y in range(maxi(0, focus.y - 8 - extra), mini(mine.depth, focus.y + 8 + extra) + 1):
		for x in range(maxi(-half, focus.x - 13 - extra), mini(half, focus.x + 13 + extra) + 1):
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
		var p := Vector2i(_live[i] % cells.x - half, _live[i] / cells.x)
		if opaque(mine, p.x, p.y):
			continue
		for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q := p + direction
			if q.y >= 0 and q.y <= mine.depth and absi(q.x) <= half and opaque(mine, q.x, q.y):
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
