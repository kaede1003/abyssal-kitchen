extends Control
## A cloth and 96 individually lit enamel pins. Each icon keeps its native
## silhouette. The short caption is woven into the free space below the
## pins only while one is pointed at, so it never covers another medal.
signal closed

const UI = preload("res://game/ui/ui.gd")
const Instruments = preload("res://game/ui/instruments.gd")
const Artwork = preload("res://game/field/artwork.gd")
const CLOTH = preload("res://game/field/images/badge-cloth.png")
const FABRIC := Rect2(144, 21, 1152, 768)
const COLUMNS := 16
const ROWS := 6
const GRID := Rect2(301.5, 216, 836.25, 375)
const STEP := Vector2(GRID.size.x / COLUMNS, GRID.size.y / ROWS)
const GOLD := Color("ffcd69")
const LIGHT := Color("fff1c7")
const EMBROIDERY := Color("ad632d")
const INDIGO := Color("081425")
const STEEL := Color("a3c0df")
const SHADER_SOURCE := """
shader_type canvas_item;
render_mode unshaded;
varying vec3 flags;
void vertex() {
	flags = COLOR.rgb;
}
void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	float raised = flags.g;
	float density = flags.b > 0.5 ? 2.0 : 1.5;
	vec2 x = vec2(TEXTURE_PIXEL_SIZE.x * density, 0.0);
	vec2 y = vec2(0.0, TEXTURE_PIXEL_SIZE.y * density);
	float hi = max(texture(TEXTURE, UV - x).a, texture(TEXTURE, UV - y).a);
	hi = max(hi, texture(TEXTURE, UV - 0.71 * (x + y)).a);
	hi = max(hi, texture(TEXTURE, UV + 0.71 * (x - y)).a);
	float lo = max(texture(TEXTURE, UV + x).a, texture(TEXTURE, UV + y).a);
	lo = max(lo, texture(TEXTURE, UV + 0.71 * (x + y)).a);
	lo = max(lo, texture(TEXTURE, UV - 0.71 * (x - y)).a);
	float edge = smoothstep(0.22, 0.78, max(hi, lo));
	vec3 enamel = paint.rgb;
	vec3 seam;
	if (flags.r > 0.5) {
		seam = mix(vec3(0.75, 0.42, 0.13), vec3(1.0, 0.90, 0.52), hi);
		seam = mix(seam, vec3(1.0, 0.97, 0.82), raised * 0.62);
		enamel = clamp(enamel * (1.03 + raised * 0.14), 0.0, 1.0);
	} else {
		float luma = pow(clamp(dot(enamel, vec3(0.29, 0.59, 0.12)), 0.0, 1.0), 0.86);
		seam = mix(vec3(0.11, 0.18, 0.29), vec3(0.48, 0.60, 0.76), hi);
		enamel = mix(vec3(0.13, 0.20, 0.32), vec3(0.58, 0.69, 0.82), luma);
		enamel += vec3(0.06, 0.09, 0.14) * clamp(hi - lo, -1.0, 1.0) * 0.6;
		enamel *= 1.0 + 0.38 * raised;
		seam += raised * vec3(0.24, 0.30, 0.36);
	}
	COLOR = vec4(mix(seam, enamel, paint.a), max(paint.a, edge));
}
"""

var medals: Array
var progress: Dictionary
var complete := PackedByteArray()
var total := 0
var hovered := -1
var pin_layer: Control
var star_layer: Control
var close_button: Button
var closing := false
var elapsed := 0.0
var last_spark := 0.0
static var _metal: ShaderMaterial


func setup(entries: Array, counts: Dictionary) -> void:
	medals = entries
	progress = counts
	complete.resize(medals.size())
	total = 0
	for i in medals.size():
		var medal: Dictionary = medals[i]
		complete[i] = 1 if int(progress.get(medal.id, 0)) >= int(medal.count) else 0
		total += complete[i]
	hovered = -1
	closing = false
	if is_node_ready():
		_refresh()


static func _finish() -> ShaderMaterial:
	if _metal == null:
		var program := Shader.new()
		program.code = SHADER_SOURCE
		_metal = ShaderMaterial.new()
		_metal.shader = program
	return _metal


func _ready() -> void:
	size = UI.RECT.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pin_layer = UI.layer(self)
	pin_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pin_layer.material = _finish()
	pin_layer.draw.connect(_pins)
	star_layer = UI.layer(self)
	star_layer.draw.connect(_stars)
	close_button = Instruments.key(self, "close", Rect2(1315, 23, 72, 72), _close, "关闭    Esc", "", "plain", 1.55)
	mouse_exited.connect(_focus.bind(-1))
	visibility_changed.connect(_focus.bind(-1))


func _close() -> void:
	if closing:
		return
	closing = true
	closed.emit()


func handle_back() -> bool:
	_close()
	return true


func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


static func center(index: int) -> Vector2:
	var cell := Vector2(index % COLUMNS, index / COLUMNS)
	return (GRID.position + (cell + Vector2(.5,.5)) * STEP).round()


func index_at(pointer: Vector2) -> int:
	if not GRID.has_point(pointer):
		return -1
	var cell := ((pointer - GRID.position) / STEP).floor()
	var index := int(cell.y) * COLUMNS + int(cell.x)
	if index >= medals.size():
		return -1
	var relative := (pointer - center(index)) / Vector2(25,26)
	return index if relative.length_squared() <= 1.0 else -1


func _focus(index: int) -> void:
	if hovered == index:
		return
	hovered = index
	mouse_default_cursor_shape = Control.CURSOR_HELP if index >= 0 else Control.CURSOR_ARROW
	_refresh()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		_focus(index_at(event.position))


func _refresh() -> void:
	queue_redraw()
	pin_layer.queue_redraw()
	star_layer.queue_redraw()


func _process(dt: float) -> void:
	if not is_visible_in_tree() or not Game.settings.motion or total == 0:
		return
	elapsed += dt
	if elapsed - last_spark > .08:
		last_spark = elapsed
		star_layer.queue_redraw()


func _pins() -> void:
	for i in medals.size():
		var stamp := Artwork.medal_texture(medals[i].icon, medals[i].id)
		if stamp == null:
			continue
		var hi_res := stamp.get_width() >= 96
		var hot := i == hovered
		var span := Vector2(50, 50) if hi_res else Vector2(48, 48)
		if hot:
			span += Vector2(5, 5)
		var origin := center(i) - span * .5 - Vector2(0, 3 if hot else 0)
		# Three binary channels select gold, focus and 128px commercial rim density.
		var mode := Color(float(complete[i]), 1.0 if hot else 0.0, 1.0 if hi_res else 0.0)
		pin_layer.draw_texture_rect(stamp, Rect2(origin, span), false, mode)


func _stars() -> void:
	for i in medals.size():
		if not complete[i]:
			continue
		var point := center(i) + Vector2(15, -16)
		var wave := maxf(0, sin(elapsed * 2.6 + i * 2.399))
		var size_px := 1 + roundi(3 * pow(wave, 8.0))
		if i == hovered:
			point += Vector2(1,-5)
			size_px = 5
		var tint := Color(GOLD, .62 + wave * .38)
		star_layer.draw_rect(Rect2(point - Vector2(size_px,0), Vector2(2 * size_px + 2,2)), tint)
		star_layer.draw_rect(Rect2(point - Vector2(0,size_px), Vector2(2,2 * size_px + 2)), tint)
		star_layer.draw_rect(Rect2(point, Vector2(2,2)), LIGHT)


func _heading(x: float, words: String) -> void:
	var at := Vector2(x - 145, 161)
	Instruments.print_at(self, at + Vector2(0, 3), words, 36, EMBROIDERY, 290, UI.CENTER, 4)
	Instruments.print_at(self, at, words, 36, LIGHT, 290, UI.CENTER, 0)


func _caption() -> void:
	var medal: Dictionary = medals[hovered]
	var target := int(medal.count)
	var value := clampi(int(progress.get(medal.id, 0)), 0, target)
	var note := "%d / %d" % [value, target]
	var copy := [L10n.t(medal.name), L10n.t(medal.description), note]
	var colors := [GOLD, LIGHT, GOLD if complete[hovered] else STEEL]
	var widths := PackedFloat32Array()
	var width := 0.0
	for text in copy:
		var w := UI.FONT.get_string_size(str(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		widths.append(w)
		width += w
	var x := roundf((size.x - width - 54) * .5)
	for i in copy.size():
		var at := Vector2(x,620)
		draw_string_outline(UI.FONT, at, copy[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 4, INDIGO)
		draw_string(UI.FONT, at, copy[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, colors[i])
		x += widths[i] + 27


func _draw() -> void:
	draw_rect(UI.RECT, Color("140d07ec"))
	draw_texture_rect(CLOTH, FABRIC, false)
	_heading(512, "星港勋章")
	_heading(928, "%d / %d" % [total, medals.size()])
	if hovered >= 0:
		_caption()
