extends Control
## New stories play the animated comic, whose last shot is the live landing.
## Later orbital arrivals and departures keep the standalone flight sequence.
const UI = preload("res://game/ui/ui.gd")
const Flight = preload("res://game/art/flight.gd")
const Opening = preload("res://game/art/opening.gd")

var page: Control
var flight
var status: Label
var stage: String
var stage_time := 0.0
var skip: Button
var veil: ColorRect


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if Game.s.phase=="intro" and Game.s.intro_page==0:
		_comic()
	elif Game.s.phase=="ending":
		_flight("exit")
	else:
		_flight("entry")

func _comic() -> void:
	stage = "page"
	page = Opening.new()
	UI.place(self,page,UI.RECT)
	flight = page.pictures[5].flight
	skip = UI.button(self,"跳过",Rect2(1295,42,102,49),_next,"quiet",22)
	skip.focus_mode = Control.FOCUS_NONE
	skip.add_theme_stylebox_override("normal",UI.box(Color("faf1dcf2"),Color("6e4e2d"),6,2))
	skip.add_theme_stylebox_override("hover",UI.box(Color("e3a545"),Color("6e4214"),6,2))
	UI.tip(skip,"跳过漫画  ·  Esc / 空格 / Enter")


func _flight(kind: String) -> void:
	if is_instance_valid(page):
		page.queue_free()
	stage=kind
	stage_time=0
	page=UI.layer(self)
	flight=Flight.new()
	flight.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var flight_mat := ShaderMaterial.new()
	flight_mat.shader = preload("res://game/art/pixel_crisp.gdshader")
	flight.material = flight_mat
	var site:Dictionary=Game.launch_site()
	flight.setup(site,kind!="entry",Game.s.phase=="intro")
	page.add_child(flight)
	if Game.s.phase!="intro":
		var ui:Array=preload("res://game/ui/chart_light.gd").flight(page,kind=="entry",flight.caption(),_next)
		status=ui[0]
		skip=ui[1]
		# Darken the flight labels and skip button along with the ship.
		flight.embedded=true
		veil=UI.swatch(page,UI.RECT,Color("140d07"))
		veil.modulate.a=flight.cover()
		if not Game.settings.motion:
			call_deferred("_next")
		return
	var p:=UI.panel(page,Rect2(25,23,398,61),UI.VELLUM,UI.BORDER,10)
	UI.icon(p,"ship",Vector2(34,31),3)
	var label:String = Game.s.planet
	UI.label(p,("着陆   ·   " if kind=="entry" else "离港   ·   ")+label,Rect2(66,0,320,61),22)
	status=UI.outline(UI.label(page,flight.caption(),Rect2(201,697,1038,61),26,UI.IVORY,UI.CENTER),7)
	skip=UI.button(page,"跳过",Rect2(1183,703,215,57),_next,"quiet",19)
	if not Game.settings.motion:
		call_deferred("_next")

func _summary() -> void:
	stage="summary"
	if veil:veil.hide()
	status.hide()
	skip.hide()
	preload("res://game/ui/chart_light.gd").summary(page,_next)

func _process(dt: float) -> void:
	if stage == "page":
		if page.advance(dt):
			_next()
		return
	if stage not in ["entry","exit"]:
		return
	stage_time += dt
	flight.advance(dt)
	status.text = flight.caption()
	if veil:veil.modulate.a=flight.cover()
	if stage_time >= Flight.DURATION:
		_next()


func _next() -> void:
	match stage:
		"page":
			stage = "done"
			page.stop()
			skip.disabled = true
			Game.s.intro_page = 1
			Game.go("base")
		"entry":
			if Game.s.phase=="intro":
				Game.go("base")
			else:
				flight.at=Flight.DURATION
				flight.queue_redraw()
				_summary()
		"exit":
			Game.finish_takeoff()
		"summary":
			Game.s.landing={}
			Game.go("base")


func handle_back() -> bool:
	if stage != "page":
		return false
	_next()
	return true


func _unhandled_input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	if e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] or (stage=="page" and e.keycode==KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		_next()
