extends Control
## One continuous timeline drives layout, acting and the local sound players.
## seek() is silent and deterministic for the native gallery and QA harness.
const Art = preload("res://game/art/opening_art.gd")
const Ink = preload("res://game/art/opening_ink.gd")
const DURATION := 16.0
const TURN_START := 7.24
const TURN_END := 8.17
const VOICE_TIMES := [1.0,4.24,10.06,13.17]
const FX := [
	[.06,"thruster",0.0], [.53,"whoosh",-4.0], [2.73,"servo",-7.0],
	[3.30,"whoosh",1.0], [3.70,"charge",-3.0], [4.12,"blast",1.0],
	[4.17,"break",1.5], [4.36,"alarm",-6.0], [6.57,"hiss",0.0],
	[7.24,"whoosh",2.0], [7.76,"launch",1.0], [8.11,"thruster",2.0],
	[9.42,"seal",-2.0], [9.85,"bubble",4.0], [10.68,"hiss",1.0],
	[11.83,"whoosh",-2.0], [12.18,"thruster",2.0], [13.01,"landing",0.0],
	[13.12,"splash",-3.0], [13.65,"servo",-3.0], [14.81,"open",1.5],
	[15.16,"bell",1.0]
]
const LEFT := 24.0
const RIGHT := 1416.0
const TOP := 24.0
const BOTTOM := 786.0


class Strokes extends Node2D:
	var frames: Array[PackedVector2Array] = []
	var fold := -500.0

	func _draw() -> void:
		for frame in frames:
			var line := frame.duplicate()
			line.append(line[0])
			draw_polyline(line,Ink.PAPER,20,true)
		for frame in frames:
			var line := frame.duplicate()
			line.append(line[0])
			draw_polyline(line,Ink.KEY,6,true)
		# A sheet curls across the page. The shadow and orange crease travel
		# together while the two pages continue moving behind them.
		if fold < -300.0:
			return
		var p := Vector2(fold+180,0)
		var travel := Vector2(-360,810)
		var axis := Vector2.RIGHT
		for band in [[-184,-154,"100b2226"],[-154,-126,"100b2244"],[-126,-116,"100b22a9"],[-116,-111,"170f29"],[-111,-88,"bd7b5f"],[-88,-68,"efb979"],[-68,-34,"ffe5ae"],[-34,-14,"fff9e4"],[-14,0,"fff4d0"],[0,5,"29142a"],[5,20,"0d0d294a"]]:
			var a: Vector2 = p+axis*band[0]
			var b: Vector2 = p+axis*band[1]
			draw_colored_polygon(PackedVector2Array([a,b,b+travel,a+travel]),Color(band[2]))
		for j in 3:
			var v := p+travel*(.19+.32*j)
			draw_line(v-Vector2(111,23),v-Vector2(15,3),Color("b9573d81"),5,true)


var at := 0.0
var frames: Array[Polygon2D] = []
var pictures: Array[Art] = []
var voice: AudioStreamPlayer
var vocals: Array[AudioStream] = []
var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _cursor := 0
var _strokes: Strokes
var _calm := false
var _fold := 0.0


func _ready() -> void:
	size = Vector2(1440,810)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp_mat := ShaderMaterial.new()
	crisp_mat.shader = preload("res://game/art/pixel_crisp.gdshader")
	for i in 6:
		var frame := Polygon2D.new()
		frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		var art := Art.new()
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		art.material = crisp_mat
		art.setup(i)
		frame.add_child(art)
		add_child(frame)
		frames.append(frame)
		pictures.append(art)
	_strokes = Strokes.new()
	add_child(_strokes)
	voice = _player()
	for i in 5:
		_players.append(_player())
	for i in VOICE_TIMES.size():
		var resource := "res://game/audio/vocals/%d.wav" % (i+1)
		vocals.append(load(resource) if ResourceLoader.exists(resource) else null)
	for cue in FX:
		if not _sounds.has(cue[1]):
			_sounds[cue[1]] = load("res://game/audio/fx/%s.wav" % cue[1])
	seek(0)


func _player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.bus = Sound.FX_BUS
	add_child(player)
	return player


func stop() -> void:
	voice.stop()
	for player in _players:
		player.stop()


func _exit_tree() -> void:
	stop()


func advance(delta: float) -> bool:
	var next := minf(DURATION,at+delta)
	if next < DURATION:
		for i in VOICE_TIMES.size():
			var start: float = VOICE_TIMES[i]
			if at < start and next >= start and vocals[i]:
				_play(voice,vocals[i],next-start,-.6)
		for cue in FX:
			if at < cue[0] and next >= cue[0]:
				_play(_players[_cursor],_sounds[cue[1]],next-cue[0],cue[2])
				_cursor = (_cursor+1)%_players.size()
	seek(next)
	return at >= DURATION


func _play(player: AudioStreamPlayer, stream: AudioStream, offset: float, db: float) -> void:
	if offset >= stream.get_length():
		return
	player.stream = stream
	player.volume_db = db
	player.play(offset)


func seek(time: float) -> void:
	at = clampf(time,0,DURATION)
	_calm = not Game.settings.motion
	_strokes.frames.clear()
	for frame in frames:
		frame.hide()
	var turn := _step(TURN_START,TURN_END)
	_fold = lerpf(1780,-320,turn)
	if turn < 1.0:
		_first_page()
	if turn > 0.0:
		_second_page()
	_strokes.fold = _fold if turn > 0.0 and turn < 1.0 else -500.0
	_strokes.queue_redraw()


func _step(start: float, end: float) -> float:
	if _calm:
		return 1.0 if at >= (start+end)*.5 else 0.0
	return smoothstep(start,end,at)


static func _cross(a: Vector2, b: Vector2, x: Vector2, y: Vector2) -> Vector2:
	# Unique intersection of the two slanted panel dividers.
	var r := b-a
	var s := y-x
	return a+r*((x-a).cross(s)/r.cross(s))


func _first_page() -> void:
	var side := _step(.55,1.08)
	var bottom := _step(3.11,3.72)
	var a := Vector2(LEFT,TOP)
	var b := Vector2(lerpf(RIGHT,835,side),TOP)
	var c := Vector2(lerpf(RIGHT,633,side),BOTTOM)
	var d := Vector2(LEFT,lerpf(BOTTOM,349,bottom))
	var e := Vector2(RIGHT,lerpf(BOTTOM,437,bottom))
	var joint := _cross(b,c,d,e)
	_frame(0,[a,b,joint,d])
	if side>0:
		_frame(1,[b,Vector2(RIGHT,TOP),e,joint])
	if bottom>0:
		_frame(2,[d,e,Vector2(RIGHT,BOTTOM),Vector2(LEFT,BOTTOM)])


func _second_page() -> void:
	var side := _step(9.37,9.94)
	var bottom := _step(11.95,12.53)
	var a := Vector2(lerpf(RIGHT,487,side),TOP)
	var b := Vector2(lerpf(RIGHT,614,side),BOTTOM)
	var s := lerpf(1,.475,bottom)
	var left := a.lerp(b,s)
	var right := Vector2(RIGHT,lerpf(BOTTOM,335,bottom))
	_frame(3,[Vector2(LEFT,TOP),a,b,Vector2(LEFT,BOTTOM)])
	if side > 0:
		_frame(4,[a,Vector2(RIGHT,TOP),right,left])
	if bottom > 0:
		_frame(5,[left,right,Vector2(RIGHT,BOTTOM),b])


func _clip(points: PackedVector2Array, incoming: bool) -> PackedVector2Array:
	if _fold > 1660 or _fold < -180:
		return points if incoming == (_fold < 0) else PackedVector2Array()
	var output := PackedVector2Array()
	var last := points[-1]
	var normal := Vector2(1.0,360.0/810.0)
	var depth := last.dot(normal)-(_fold+180)
	for p in points:
		var d := p.dot(normal)-(_fold+180)
		if (depth < 0) != (d < 0):
			output.append(last.lerp(p,depth/(depth-d)))
		if (d >= 0) == incoming:
			output.append(p)
		depth = d
		last = p
	return output


func _frame(index: int, corners: PackedVector2Array) -> void:
	var bounds := Rect2(corners[0],Vector2.ZERO)
	for p in corners:
		bounds = bounds.expand(p)
	if bounds.size.x < 10 or bounds.size.y < 10:
		return
	var poly := _clip(corners,index>=3)
	if poly.size() < 3:
		return
	var frame := frames[index]
	var art := pictures[index]
	frame.polygon = poly
	frame.show()
	art.position = bounds.position.round()
	# Each incoming illustration slides in at full scale behind a growing
	# paper mask. Resizing the picture to its exposed sliver would squash it.
	var area := bounds.size
	if index == 1 and at < 1.08: area.x = maxf(area.x,783)
	if index == 2: area.y = maxf(area.y,437)
	if index == 4: area.x = maxf(area.x,929)
	if index == 5: area.y = maxf(area.y,451)
	art.pose(area,at,_calm)
	_strokes.frames.append(poly)


func _draw() -> void:
	draw_rect(Rect2(0,0,1440,810),Ink.PAPER)
	draw_rect(Rect2(4,4,1432,802),Color("c9845f"),false,2.0)
	for i in 44:
		var x := i*33+7
		draw_rect(Rect2(x,9,3,3),Color("cc6f477f"))
		draw_rect(Rect2(x,798,3,3),Color("cc6f477f"))
