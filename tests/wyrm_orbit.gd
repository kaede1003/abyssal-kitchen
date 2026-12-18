extends "res://tests/wyrm_test.gd"
## Geometry fixture. Sweep an intact tail through the complete turn on
## both mirrored vaults. The regular pilots cover win conditions separately.
const Bore=preload("res://game/world/dive_borer.gd")

func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for planet in ["story","endless"]:
		_trace_bends(planet)
	d.free()
	await Sound.shutdown()
	print("WORM ORBIT · %d checks | %d failed"%[checks,failures])
	get_tree().quit(1 if failures else 0)

func _trace_bends(mode:String)->void:
	if is_instance_valid(d):d.free()
	Game.new_game(mode,44)
	Game.s.warden="B014"
	Game.go("base")
	Game.s.clues=3
	Game.s.gear.rope=4
	Game.start_dive()
	_mount()
	var f=d.fauna
	var g:Dictionary=f.guardian
	var origin:Vector2=d.center_of(d.cave.vault)+Vector2(0,10)
	d.rope.center=origin+Vector2(0,-40)
	f.boss_active=true
	Bore.start(f,g)
	var worst:=999.0
	var tight:=999.0
	var rotation:=0.0
	var swept:=0.0
	var current:=0
	var switches:=0
	var parity:int=g.heading
	var trips:=0
	var from_y:float=g.turn_y
	for frame in 1050:
		if g.state=="turn":from_y=g.turn_y
		var old:Vector2=g.p
		var tilt:float=g.tilt
		d.elapsed+=DT
		Bore.tick(f,g,DT)
		d.view.tick(DT)
		if frame==30:
			var before:Vector2=g.p
			var radius:float=g.bend_y
			_reload()
			f=d.fauna
			g=f.guardian
			check(before.is_equal_approx(g.p) and is_equal_approx(g.bend_y,radius),"Restoring a semicircle preserves the lane")
		var diff:=absf(angle_difference(tilt,g.tilt))
		rotation=maxf(rotation,diff)
		swept=maxf(swept,old.distance_to(g.p))
		if parity!=g.heading:
			switches+=1
			parity=g.heading
			check(absf(g.p.y-from_y)>50,"Opposite heading only after changing altitude")
		if g.round>current:
			current=g.round
			var spots:=[Vector2(0,-121),Vector2(88,-22),Vector2(-72,-72),Vector2(40,-112)]
			d.rope.center=origin+spots[current%spots.size()]
		if g.state=="strike" and g.pattern=="bore":trips+=1
		var bones:Array=f.wyrm.spine
		for j in bones.size():
			var q:Vector2=bones[j].origin
			if j>2:worst=minf(worst,g.p.distance_to(q))
			for k in range(j+5,bones.size()):tight=minf(tight,q.distance_to(bones[k].origin))
		if "--trace" in OS.get_cmdline_user_args() and frame%30==0:
			print(frame," ",g.state," ",g.pattern," ",(g.p-origin).round()," ",worst," ",tight," ",rotation," ",swept)
	print(mode," turns ",switches," head ",worst," body ",tight," turn ",rotation," travel ",swept)
	check(switches>=4 and trips>90,"Alternating, repeated moving attacks")
	check(worst>30 and tight>30,"No return through a distant segment")
	check(rotation<.24 and swept<14,"No reversed pose or snapping body")
