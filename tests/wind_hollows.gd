extends Node
## Offline geometry checks. No generation state or route information is
## exposed to the blind controller.
const Wind = preload("res://game/world/wind_hollows.gd")
const Cave = preload("res://game/world/caverns.gd")
const Tether = preload("res://game/world/dive_tether.gd")
const Districts = preload("res://game/core/districts.gd")
const RELIEF := [107,923,3793,7617]
const PORTS := {13:40,15:-60,18:60,23:-60}
var failed := 0
var checks := 0


func _check(ok:bool, reason:String) -> void:
	checks += 1
	if ok: return
	failed += 1
	if failed < 10: push_error(reason)


func _route(c, path:Dictionary, before:PackedStringArray) -> void:
	var cells:Array[Vector2i] = path.cells
	var drop:int = path.exit.y - path.mouth.y
	var extent := 0
	var unique := {}
	var tether := Tether.new()
	var previous := (Vector2(cells[0])+Vector2(0.5,0.5))*Cave.TILE
	tether.setup(c,previous,100,[])
	_check(path.well in c.stops and path.side in [-1,1], "Invalid winch")
	_check(drop >= 18 and drop <= 32, "Invalid drop")
	_check(path.mouth == cells[0] and path.exit == cells[-1], "Mouth/exit mismatch")
	for i in cells.size():
		var p := cells[i]
		var center := (Vector2(p)+Vector2(0.5,0.5))*Cave.TILE
		_check(tether.fits(center) and tether.clear(previous,center), "Diver collides with wall")
		previous = center
		_check(c.tile(p.x,p.y)=="air" and not unique.has(p), "Obstructed or folded route")
		unique[p] = true
		if i>0:
			_check((p-cells[i-1]).length_squared()==1, "Diagonal or teleport")
		if i==0 or i==cells.size()-1:
			_check(p.x==path.well and before[p.y*c.width+c.half_width+p.x]=="air", "Cut shaft")
		else:
			_check((p.x-path.well)*path.side>0 and p.x not in c.stops, "Crossed another shaft")
			extent = maxi(extent,absi(p.x-path.well))
		_check(p.y>=path.mouth.y and p.y<=path.exit.y, "Out-of-band path")
	_check(extent>=8 and extent<=15, "Out-of-range side drift")


func _field(port:int, relief:int, story:bool=true) -> void:
	var state := {"continent":Districts.Route.chart(port==0 and story), "district":port,
			"journey":true,"atlas":{"required":story, "crosscut":true}}
	state.continent.relief = relief
	if not story: state.law_seed = 42
	var key := Districts.seed_for({"seed_id":42},port)
	var warden := "B%03d"%Districts.THEMES[port]
	var field := Cave.new()
	field.setup(key,0,1,state,warden)
	_check(field.hollows.is_empty(),"Old map changed")
	var before := field._grid.duplicate()
	state.atlas.gulf = true
	var paths := Wind.generate(field,state)
	var openings := []
	var min_y := 0
	for path in paths:
		_route(field,path,before)
		if story and path.well==PORTS.get(port,-1000):
			var limit := mini(field.depth-6,Wind.SURVEY_DEPTHS[port][path.well])
			_check(path.exit.y<limit and path.mouth.y>min_y,"Crosses worksite or overlaps previous exit")
			openings.append([path.mouth.y,path.exit.y])
			min_y = path.exit.y
	if story and PORTS.has(port):
		_check(openings.size()>=3, "Too few side descents in deep district "+str(port))
	_check(not paths.is_empty(), "No wind hollows")
	var protected := Wind._protected(field)
	var eroded := 0
	for i in before.size():
		if before[i]==field._grid[i]: continue
		eroded += 1
		var p := Vector2i(i%field.width-field.half_width,i/field.width)
		_check(p.x not in field.stops and not protected.has(p), "Protected landmark or shaft cut")
		_check(before[i] in ["rock","dense"] and field._grid[i]=="air", "Overwrote a deposit")
		_check(before[i-field.width] not in Wind.UNSTABLE and before[i-1] not in Wind.WET and before[i+1] not in Wind.WET, "Exposed pool or loose roof")
	_check(eroded>0,"No connection between natural galleries")
	print("Port ",port," / ",relief," primary ",openings," total ",paths.size()," cells cut ",eroded)
	if relief==107:
		field._grid = before.duplicate()
		field.day = 11
		state.site_x = -20
		state.atlas.done = {str(port):2}
		_check(Wind.generate(field,state)==paths,"Routes changed with progress")
		var loaded := Cave.new()
		loaded.setup(key,0,11,state,warden)
		_check(loaded.hollows==paths,"Routes changed after reloading")


func _ready() -> void:
	Game.test_mode = true
	for relief in RELIEF:
		for port in PORTS:
			_field(port,relief)
	_field(0,107,false)
	_field(8,107)
	print("Wind hollows ",checks," checks, ",failed," failed")
	get_tree().quit(int(failed>0))
