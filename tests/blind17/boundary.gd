extends Node
## Regression check using a deliberately incomplete fake scene. An
## accidental call to tile(), map memory or fauna would fail here.
const Observe=preload("res://tests/blind17/observe.gd")
const Approach=preload("res://tests/blind17/approach.gd")
const POLICIES:=["blind17/approach","blind17/legacy","routes_pilot","terminal_pilot"]
var errors:=0


class Rock:
	var width:=19
	var depth:=18
	var half_width:=9
	var reads:=[]
	var tiles:={}
	func solid(x:int,y:int)->bool:
		var cell:=Vector2i(x,y)
		reads.append(cell)
		return tiles.get(cell,"rock")!="air"


class Diver:
	var cave:=Rock.new()
	var actor:=Vector2(10,190)
	var sight:={"visible":PackedByteArray()}
	var hp:=120.
	var hp_max:=150.
	var oxygen:=250.
	var jet_fuel:=1.5
	var grounded:=true
	var climbing:=false
	var suspended:=false
	var vel:=Vector2.ZERO
	var elapsed:=10.
	var depth:=10
	var facing:=1
	func tile_at(p:Vector2)->Vector2i:
		return Vector2i((p/20.).floor())
	func wet()->bool:
		return false


func _check(ok:bool,msg:String)->void:
	if not ok:
		errors+=1
		push_error(msg)


func _ready()->void:
	Game.test_mode=true
	var d:=Diver.new()
	d.sight.visible.resize(19*19)
	var lit:=[Vector2i(0,9),Vector2i(1,9),Vector2i(2,9),Vector2i(-1,9)]
	for cell in lit:d.sight.visible[cell.y*19+cell.x+9]=1
	for cell in lit:d.cave.tiles[cell]="air"
	d.cave.tiles[Vector2i(-1,9)]="relic"
	d.cave.tiles[Vector2i(-2,9)]="chest"
	d.sight.visible[9*19+9+7]=1
	var a:=Observe.screen(d,181,0,181,{})
	_check(d.cave.reads.size()==4,"Only lit cells inside the local square may be queried")
	for cell in d.cave.reads:_check(cell in lit,"Hidden rock lookup")
	_check(a.solid.size()==4 and a.solid.get(Vector2i.LEFT)==true,"All obstacles have the same reading")
	d.cave.tiles[Vector2i(-1,9)]="rock"
	d.cave.tiles[Vector2i(-2,9)]="air"
	var b:=Observe.screen(d,181,0,181,{})
	_check(a==b,"A deposit replacing ordinary rock and hidden passage must be indistinguishable")
	var first:=Approach.new().step(a)
	_check(first==Approach.new().step(b) and first.get("steer")==1,"A visible opening, not its contents, prompts a visit")
	# Audit pure policies for accidental engine/world globals too. Observation
	# adapters and post-run metrics are intentionally outside this list.
	var forbidden:=RegEx.new()
	forbidden.compile("\\b(Game|OS|Engine|Node|FileAccess|ResourceLoader|load|preload|get_tree|get_node|fauna|cave|seed_id|relief|marker|drops|caches)\\b")
	for source:String in POLICIES:
		var file:="res://tests/"+source+".gd"
		_check(FileAccess.file_exists(file),"Missing driver "+source)
		for line in FileAccess.get_file_as_string(file).split("\n"):
			_check(forbidden.search(line.get_slice("#",0))==null,"Driver touched an unapproved dependency in "+source)
	print("BLIND BOUNDARY · ",errors," failed")
	await Sound.shutdown()
	get_tree().quit(int(errors>0))
