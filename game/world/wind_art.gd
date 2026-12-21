extends RefCounted
## Local wind signs. No stored discovery, random draws or replay state.
const Habitats=preload("res://game/world/habitats.gd")
const Current=preload("res://game/world/wind_current.gd")
const FRAME:=Rect2(-12,-12,504,294)
const INK:=Color("102032")
const GOLD:=Color("ffdb84")
const LIGHT:=Color("fff7ce")
const FLUID:={"water":Color("8deeff"),"swamp":Color("d2f476")}
const TONES:=[Color.WHITE,Color("79f5c5"),Color("ffcd94"),Color("ffb871"),
	Color("a5ef89"),Color("87e4f6"),Color("ffa8b1"),Color("e0afff"),Color("b3e5ff"),
	Color("74e5ea"),Color("b8bcff"),Color("fbaaee"),Color("ceea7a"),Color("8fbfff"),
	Color("ffc278"),Color("ff9267"),Color("deacff")]


static func _visible(d,p:Vector2i)->bool:
	if absi(p.x)>d.cave.half_width or p.y<0 or p.y>=d.cave.depth:return false
	var k:int=p.y*d.cave.width+p.x+d.cave.half_width
	return k<d.sight.visible.size() and d.sight.visible[k]


static func _lit(d,p:Vector2i)->bool:
	return _visible(d,p) and d.cave.tile(p.x,p.y) in Current.PASSABLE


static func _tone(d,p:Vector2i)->Color:
	return TONES[Habitats.zone_at(p.x,p.y,d.cave.seed_id,Game.s.climate)]


# Same candidate used by steering, including re-entry at a midstream ledge.
static func prompt(d)->Dictionary:
	if not Game.settings.hints or d.current.riding():return {}
	var entry:Array=d.current.near(d)
	if entry.is_empty():return {}
	var cell:Vector2i=entry[0].cells[entry[1]+1]
	if not _lit(d,cell):return {}
	var medium:String=d.cave.tile(cell.x,cell.y)
	var exposure:String=d.exposure
	if exposure=="swamp" or medium=="air":medium=exposure
	return {"cell":cell,"side":Current.local_side(entry),"medium":medium}


static func tip(d,world:Vector2)->String:
	var cue:=prompt(d)
	if cue.is_empty() or d.tile_at(world)!=cue.cell:return ""
	var title:=L10n.t("顺风道")
	if cue.medium=="water":title=L10n.t("水下暗流")
	if cue.medium=="swamp":title=L10n.t("毒沼暗流  ·  注意防毒")
	var key:="A" if cue.side<0 else "D"
	return title+"\n"+L10n.t("按住 %s 顺流滑行，松开脱离。")%key+"\n"+L10n.t("按住方向键，横钻侧壁短暂停留，松开钻头继续滑行。")


static func _dot(c:CanvasItem,p:Vector2,size:Vector2,tint:Color)->void:
	c.draw_rect(Rect2(p.round(),size),tint)


# One pixel fronds with bright seed tips, bending together in gusts.
static func _tuft(c:CanvasItem,p:Vector2,t:float,side:int,tone:Color,root_side:int)->void:
	var stalk:=tone.darkened(.46)
	for i in 3:
		var root:=p+Vector2(side*(i*3-6),9 if root_side>0 else -10)
		var length:=6+i%2*3
		var at:=root
		for j in length:
			var bend:=float(j)/length
			at=root+Vector2(side*bend*bend*(6.+sin(t*4.+i)),-j*root_side)
			_dot(c,at+Vector2(-side,0),Vector2.ONE,INK)
			_dot(c,at,Vector2.ONE,stalk.lerp(tone,bend))
		_dot(c,at+Vector2(side,-root_side),Vector2(2,1),tone)
		_dot(c,at+Vector2(side*2,-2*root_side),Vector2.ONE,LIGHT)


static func _inlet(d,c:CanvasItem,cam:Vector2,t:float,branch:Dictionary)->void:
	# A tuft on the first visible shelf or a hanging sprig under a lip.
	# Never use the face of a wall still behind the fog as a support.
	for i in range(1,mini(5,branch.cells.size())):
		var mouth:Vector2i=branch.cells[i]
		if not FRAME.has_point(d.center_of(mouth)-cam) or not _lit(d,mouth):continue
		for dy:int in [1,-1]:
			var cell:=mouth
			for j in 4:
				var step:=cell+Vector2i(0,dy)
				if not _visible(d,step):break
				if d.cave.solid(step.x,step.y):
					_tuft(c,d.center_of(cell)-cam,t,branch.side,_tone(d,cell),dy)
					return
				if d.cave.tile(step.x,step.y)=="lava":break
				cell=step


# Glyph fits inside a single visible tile. Hide as soon as the ride starts.
static func _key(c:CanvasItem,p:Vector2,side:int,tone:Color)->void:
	var q:=p-Vector2(2*side,0)
	_dot(c,q-Vector2(6,5),Vector2(13,12),INK)
	_dot(c,q-Vector2(5,6),Vector2(11,14),INK)
	_dot(c,q-Vector2(5,4),Vector2(11,9),tone)
	_dot(c,q-Vector2(4,5),Vector2(9,11),tone)
	_dot(c,q-Vector2(4,5),Vector2(9,1),LIGHT)
	var rows:Array=[14,17,17,31,17,17,17] if side<0 else [28,18,17,17,17,18,28]
	for y in 7:
		for x in 5:
			if rows[y]&(16>>x):_dot(c,q+Vector2(x-2,y-3),Vector2.ONE,INK)
	for y in range(-3,4):
		var at:=p+Vector2((8-absi(y))*side,y)
		_dot(c,at,Vector2.ONE,LIGHT)
		_dot(c,at-Vector2(side,0),Vector2.ONE,tone)


static func _motes(d,c:CanvasItem,cam:Vector2,t:float,cells:Array)->void:
	# Two irregular streams at different speeds. Only sample short tails
	# within a cell's interior, so gusts can't paint across a newly fallen rock.
	var length:=cells.size()-1
	for i in length:
		var phase:float=i*17.31+cells[0].y*1.73
		var travel:=fposmod(i+.36*sin(phase)+t*(2.4 if i%3 else 3.9),length)
		var n:=floori(travel)
		var a:Vector2=d.center_of(cells[n])
		var b:Vector2=d.center_of(cells[n+1])
		var axis:=(b-a).normalized()
		var f:=travel-n
		# Ease the cross-current offset around a bend without cutting a corner.
		if f<.5 and n>0:
			axis=axis.lerp(Vector2(cells[n]-cells[n-1]),.5-f)
		elif f>.5 and n+1<length:
			axis=axis.lerp(Vector2(cells[n+2]-cells[n+1]),f-.5)
		var point:=(a.lerp(b,f)+axis.orthogonal()*sin(phase+t*4.)*4.).round()
		var p:=point-cam
		if not FRAME.has_point(p):continue
		var cell:Vector2i=d.tile_at(point)
		if not _lit(d,cell):continue
		var fade:=minf(1.,minf(travel,length-travel)*.58)*(.74+.18*sin(phase+t*5.))
		var liquid:String=d.cave.fluid_at(point)
		var tint:Color=FLUID[liquid] if FLUID.has(liquid) else _tone(d,cell)
		if FLUID.has(liquid) and i%3==1:
			# A tiny translucent bubble carried along the current. Never
			# project it onto dry air above a partial or draining pool.
			var rim:=Color(tint,fade*.8)
			for delta in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
				if d.tile_at(point+delta)==cell and d.cave.fluid_at(point+delta)==liquid:
					_dot(c,p+delta,Vector2.ONE,rim)
			continue
		_dot(c,p,Vector2.ONE,Color(tint.lerp(LIGHT,.6),fade))
		if i%3==1:continue
		for j in range(1,5 if i%3==0 else 3):
			var tail:=(point-axis*j).round()
			if d.tile_at(tail)!=cell:break
			_dot(c,tail-cam,Vector2.ONE,Color(tint,fade*(1.-.19*j)))


static func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not "hollows" in d.cave or d.cave.hollows.is_empty():return
	for branch in d.cave.hollows:
		var cells:Array=branch.cells
		if cells.size()<2:continue
		var mouth:Vector2=d.center_of(cells.front())
		if absf(mouth.x-cam.x-240.)>580.:continue
		if mouth.y-cam.y>300. or d.center_of(cells.back()).y<cam.y-30.:continue
		_motes(d,c,cam,t,cells)
		_inlet(d,c,cam,t,branch)
	var cue:=prompt(d)
	if not cue.is_empty():_key(c,d.center_of(cue.cell)-cam,cue.side,FLUID.get(cue.medium,GOLD))
