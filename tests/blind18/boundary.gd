extends Node
## A deliberately tiny client with no objects, drops, mission coordinates,
## terrain memory or loot. Only current, lit solid/open readings are possible.
const Runner:=preload("res://tests/blind18/runner.gd")
const Fixtures:=preload("res://tests/blind17/boundary.gd")
var errors:=0


class Wind:
	var side:=0
	var active:=false
	func flow(_d)->int:return side
	func riding()->bool:return active


class Client extends Fixtures.Diver:
	var current:=Wind.new()


func _check(ok:bool,reason:String)->void:
	if not ok:
		push_error(reason)
		errors+=1


func _ready()->void:
	Game.test_mode=true
	var d:=Client.new()
	d.sight.visible.resize(19*19)
	var lit:=[Vector2i(0,9),Vector2i(1,9),Vector2i(2,9),Vector2i(-1,9)]
	for cell in lit:
		d.sight.visible[cell.y*19+cell.x+9]=1
		d.cave.tiles[cell]="air"
	d.sight.visible[9*19+9+7]=1
	d.cave.tiles[Vector2i(-1,9)]="relic"
	d.cave.tiles[Vector2i(-2,9)]="chest"
	var a:=Runner.screen(d,181,181)
	_check(d.cave.reads.size()==lit.size(),"Scanned beyond lit 7x7 square")
	for cell in d.cave.reads:_check(cell in lit,"Unlit or distant rock lookup")
	_check(a.solid.size()==lit.size() and a.solid.get(Vector2i.LEFT)==true,"Unidentified obstacle")
	d.cave.tiles[Vector2i(-1,9)]="rock"
	d.cave.tiles[Vector2i(-2,9)]="air"
	var b:=Runner.screen(d,181,181)
	_check(a==b,"Changing a hidden tile or replacing a deposit with rock changed the reading")
	_check(Runner.Navigator.new().step(a)==Runner.Navigator.new().step(b),"Hidden contents changed the decision")
	var plain:=Runner.Observe.screen(d,181,0,181,{})
	plain.flow=0
	plain.riding=false
	_check(a==plain,"Unexpected reading beyond old instruments and local wind")
	_check(Runner.Direct.new().step(a).get("down",false),"Direct control turned into a gallery")
	var new_driver:=Runner.Navigator.new()
	var old_driver:=Runner.Approach.new()
	for t in 600:
		b.elapsed=t/60.
		b.depth=mini(180,5+t/3)
		b.y=(b.depth+.5)*20.
		b.hp=120. if t<340 else 96.
		b.vx=30. if t%120<100 else 0.
		_check(new_driver.step(b)==old_driver.step(b),"No-wind behavior changed on tick "+str(t))
	for side:int in [-1,1]:
		d.current.side=side
		var entry:=Runner.screen(d,181,181)
		plain.flow=side
		_check(entry==plain,"Unexpected data in a visible wind cue")
		var pilot:=Runner.Navigator.new()
		_check(pilot.step(entry).get("steer")==side,"Failed to use a local wind cue")
		d.current.active=true
		plain.riding=true
		var ride:=Runner.screen(d,181,181)
		_check(ride==plain and pilot.step(ride).get("steer")==side,"In-flight instrument did not round-trip")
		# Reproduce an overhang that cannot be drilled through from
		# this posture. A stationary pilot must use the cable to escape.
		var pinned:=ride.duplicate(true)
		pinned.flow=0
		pinned.riding=false
		pinned.x+=140.*side
		pinned.solid={Vector2i.ZERO:false}
		var reeled:=false
		var cut_up:=false
		for t in 90:
			pinned.elapsed+=1./60.
			var action:Dictionary=pilot.step(pinned)
			if action.get("reel",false):
				reeled=true
				if action.get("mine")==Vector2.UP:cut_up=true
		_check(reeled and cut_up,"Pinned pilot must try the cable, then drill upward if still stationary")
		plain.riding=false
		d.current.active=false
	var forbidden:=RegEx.new()
	forbidden.compile("\\b(Game|OS|Node|Engine|FileAccess|ResourceLoader|load|preload|get_tree|get_node|seed_id|relief|fauna|cave|loot|drops|marker|caches|hollows|atlas|GameState)\\b")
	for script in [Runner.Navigator,Runner.Approach]:
		for line in FileAccess.get_file_as_string(script.resource_path).split("\n"):
			_check(forbidden.search(line.get_slice("#",0))==null,"Unapproved policy dependency in "+script.resource_path)
	print("BLIND APPROACH BOUNDARY · ",errors," failed")
	await Sound.shutdown()
	get_tree().quit(int(errors>0))
