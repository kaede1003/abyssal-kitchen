extends SubViewport
## Optional contact sheet for warden_gallery.tscn -- --plates. Mount the
## same live rigs against their own landscapes, with no combat overlay.
const Stage = preload("res://game/world/warden_stage.gd")
const Rig = preload("res://game/world/warden_rig.gd")
const Landscape = preload("res://game/world/gate_landscape.gd")
const UI = preload("res://game/ui/ui.gd")
const CRISP = preload("res://game/art/pixel_crisp.gdshader")
const SIZE := Vector2i(672, 528)
var paper := Node2D.new()
var body := Node2D.new()
var label := Node2D.new()
var no := 0
var beat := 0
var squad
var habitat: Texture2D
var stage = Stage.new()


func _ready() -> void:
	size = SIZE
	disable_3d = true
	render_target_update_mode = UPDATE_DISABLED
	canvas_item_default_texture_filter = DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var crisp := ShaderMaterial.new()
	crisp.shader = CRISP
	body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	body.material = crisp
	for layer in [paper, body, label]: add_child(layer)
	paper.draw.connect(_background)
	body.draw.connect(_figure)
	label.draw.connect(_caption)


func mount(f, index: int) -> void:
	no = index
	squad = f
	habitat = Landscape.new().bake(no).art
	body.position = Vector2(SIZE.x*.5, 235.)
	body.scale = Vector2.ONE*2.12
	if no != 14:
		var s := _pose()
		var bounds := Rect2(Vector2.ZERO, Vector2.ZERO)
		for id in Rig.group(no):
			var r := Rig.rig(id)
			var pose := Rig.sample(id, _time(), s.q, s.hit, s.open, s.walk)
			var root := Transform2D(s.spin, Vector2(-f.wyrm.face, 1.), 0., Vector2.ZERO)
			var joints := Rig.transforms(r, pose, root)
			for skin in r.skins:
				var image := skin.texture.get_image()
				var points := Rig.deform(skin,joints)
				var extent := image.get_size()
				for j in skin.rest.size():
					var pixel := Vector2i(skin.uv[j]*Vector2(extent-Vector2i.ONE))
					if image.get_pixelv(pixel).a > .1: bounds = bounds.expand(points[j])
		bounds = bounds.grow(4.2)
		body.scale = Vector2.ONE*minf(579./bounds.size.x,414./bounds.size.y)
		body.position -= bounds.get_center()*body.scale
	for layer in [paper, body, label]: layer.queue_redraw()
	render_target_update_mode = UPDATE_ONCE


func _background() -> void:
	var area := Rect2(Vector2.ZERO, Vector2(SIZE))
	paper.draw_texture_rect(habitat, Rect2(-243, 0, 1122, 528), false)
	paper.draw_rect(area, Color("0d102237"))
	Stage.halo(paper, body.position, 363, Stage.tint(no), .22)
	for j in 16:
		var k := j/16.
		paper.draw_rect(Rect2(0, 400+j*8, SIZE.x, 8), Color("07091a", smoothstep(0., .8, k)*.86))


func _time() -> float:
	return 4.07 + .27*no + [0., .92, 1.08][beat]


func _pose() -> Dictionary:
	var s := Rig.cues(squad.wyrm,squad.guardian)
	s.walk = .46
	if beat != 0:
		s.walk = 0. if beat == 1 else 1.
		s.q = 1. if beat == 1 or no == 2 else 0.
		s.hit = 1. if beat == 2 else 0.
	return s


func _figure() -> void:
	var m: Dictionary = squad.guardian
	var b = squad.wyrm
	var t := _time()
	if no == 14:
		var camera := Transform2D(0., Vector2(0, 79) - b.origin)
		b._plates(body, camera, t)
		if beat == 0: b._skull(body, camera, t)
		else:
			var gap := .27 if beat==1 else .1
			squad.Wyrm.draw_cranium(body,camera*b.head,t,gap,1.,t*31.,Color.WHITE)
		return
	var p := Vector2.ZERO
	var ground := (435. - body.position.y) / body.scale.y
	var s := _pose()
	stage._haze(body, p, ground, t, Stage.tint(no), s.q, no)
	var bones := Rig.paint(body,b,p,t,s,Color.WHITE)
	stage._detail(body,b,m,p,t,ground,s,bones)
	var detail := Rig.rig(111 if no == 11 else no)
	preload("res://game/world/warden_element.gd").draw(stage,body,no,detail,bones,t,s)


func _caption() -> void:
	var title: String = squad.boss_name()
	var gold := Stage.tint(no).lerp(UI.GOLD, .24)
	var width := UI.FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	for side: float in [-1., 1.]:
		var p := Vector2(SIZE.x*.5 + side*(width*.5 + 25), 484)
		Stage.gem(label, p, 4., gold)
		label.draw_line(p + Vector2(10*side, 0), p + Vector2(48*side, 0), Color(gold,.6), 2.)
	label.draw_string_outline(UI.FONT, Vector2(0, 497), title, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 32, 6, Color("0b0b1a"))
	label.draw_string(UI.FONT, Vector2(0, 497), title, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 32, UI.CREAM)
	label.draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), Color("080919"), false, 6.)
