extends Node2D
## 实际种子与地图下的遗迹画面回归。使用真实地质、解锁和开箱行为。
const Cave=preload("res://game/world/caverns.gd")
const Cast=preload("res://game/art/cast.gd")
const Tether=preload("res://game/world/dive_tether.gd")
const FOOT:=Vector2(0,9)
const NONE:=Vector2i(-100000,-100000)
var view
var cave=Cave.new()
var rope=Tether.new()
var cam:=Vector2.ZERO
var actor:=Vector2.ZERO
var room:Dictionary={}
var dest:=""
var rewards:Dictionary={}
var errors:=0
var check_steady:=false
var t:=1.2
func center_of(cell:Vector2i)->Vector2:return Vector2(cell)*20+Vector2(10,10)
func tile_at(p:Vector2)->Vector2i:return Vector2i((p/20).floor())
func hint(_text:String,_duration:float)->void:pass
func ring(_p:Vector2,_color:Color,_size:int,_time:float)->void:pass
func burst(_p:Vector2,_color:Color,_n:int,_power:float)->void:pass
func quake(_v:float)->void:pass
func award(id:String,n:int,_p:Vector2)->void:rewards[id]=rewards.get(id,0)+n
func _move(cell:Vector2i)->void:
	actor=center_of(cell)+Vector2.DOWN
	rope.setup(cave,actor,80,[])
func _cell(u:int,v:int)->Vector2i:
	return room.origin+Vector2i(u*int(room.dir),v)
func _draw()->void:
	if room.is_empty():return
	cave.render(self,cam,actor,t)
	var feet:=actor+FOOT-cam
	var delta:=Vector2(-4.0*room.dir,-8)
	var anchor:=tile_at(actor)
	for i in range(1,8):
		var p:=tile_at(actor)-Vector2i(0,i)
		if cave.solid(p.x,p.y):break
		anchor=p
	var rope_path:=PackedVector2Array([center_of(anchor)-cam+Vector2(0,-10),feet+delta])
	draw_polyline(rope_path,Color("140e22"),3.0)
	draw_polyline(rope_path,Color("ffd485"),1.0)
	Cast.chef(self,feet,t,room.dir,"idle","drill",1.0)
	cave.foreground(self,cam,actor,t)
func _save(tag:String)->void:
	if dest.is_empty():return
	var previous:=0
	for i in (5 if check_steady else 2):
		queue_redraw()
		await RenderingServer.frame_post_draw
		if check_steady:
			# All clocks are fixed, so a light drawn twice for one frame
			# is a genuine regression, including on first entry.
			var current:=hash(get_viewport().get_texture().get_image().get_data())
			if i>0:_check(current==previous,"lighting changed at fixed time in "+tag)
			previous=current
	var img:=get_viewport().get_texture().get_image()
	var path:=dest.path_join("%d-%s-%s.png"%[room.culture,room.id,tag])
	if img.save_png(path)!=OK:errors+=1
	print("Saved ",path)
func _check(valid:bool,message:String)->void:
	if not valid:
		errors+=1
		push_error("%s %s"%[room.id,message])
func _ready()->void:
	scale=Vector2.ONE*3
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	view=self
	Game.test_mode=true
	var args:=OS.get_cmdline_user_args()
	if args.size()>0:dest=args[0]
	check_steady="steady" in args
	cave.setup(42,0,1,{})
	var chosen:Dictionary={}
	var modes:Dictionary={}
	for r in cave.sites.rooms:
		print(r.id," ",r.mode," ",r.area," culture=",r.culture)
		var k:int=-1 if r.micro else r.culture
		if not chosen.has(k):
			chosen[k]=r
			modes[r.mode]=true
	for r in cave.sites.rooms:
		if not modes.has(r.mode):
			chosen[str(r.mode)]=r
			modes[r.mode]=true
	for key in chosen:
		room=chosen[key]
		if args.size()>1 and args[1]!="steady" and str(key)!=args[1]:continue
		cam=Vector2(room.area.position)*20.0-(Vector2(210,91) if room.micro else Vector2(100,52))
		_move(_cell(-1,3) if room.micro else _cell(4,6))
		await _save("01-closed")
		cave.sites.mined(self,room.entry,false)
		cave.dig(room.entry.x,room.entry.y)
		match room.mode:
			"lever":
				_move(room.entry)
				_check(cave.sites.use(self,room.lever),"lever failed")
			"weight","sluice":
				if room.mode=="weight":
					_move(_cell(2,6))
					_check(cave.sites.use(self,room.release),"release failed")
					_move(_cell(5,6))
				else:cave.dig(room.plug.x,room.plug.y)
				for index in 120:
					cave.step(1.0/60.0)
					cave.sites.tick(self,1.0/60.0)
					if index==5:await _save("02-motion")
					if room.state.open and index>=5:break
			"step":
				_move(room.plate)
				cave.sites.tick(self,1.0/60.0)
			"lamps":
				_move(room.first)
				_check(cave.sites.use(self,room.first),"first lamp failed")
				_move(room.second)
				_check(cave.sites.use(self,room.second),"second lamp failed")
		_check(room.state.open,"did not open")
		if not room.micro:_move(_cell(4,6))
		await _save("03-open")
		_move(_cell(1,3) if room.micro else _cell(11,6))
		_check(cave.sites.use(self,room.chest),"chest failed")
		_check(room.state.looted,"loot not collected")
		_check(not cave.sites.use(self,room.chest),"double loot")
		for index in 45:
			cave.step(1.0/60)
			cave.sites.tick(self,1.0/60)
		await _save("04-loot")
		if room.mode=="sluice" and room.id=="R005":
			_move(_cell(6,3))
			await _save("05-core")
			_move(_cell(4,6))
			for ix in [1,2,3]:
				var floor_cell:=_cell(ix,7)
				cave.dig(floor_cell.x,floor_cell.y)
				cave.dig(floor_cell.x,floor_cell.y+1)
				_check(not cave.solid(floor_cell.x,floor_cell.y),"damaged foundation persists")
			for tick in 15:
				cave.step(1.0/60.0)
				cave.sites.tick(self,1.0/60.0)
			await _save("06-cut")
	print("Ruin art verification errors=",errors)
	await Sound.shutdown()
	get_tree().quit(1 if errors>0 else 0)
