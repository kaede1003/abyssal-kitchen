extends RefCounted
## Artwork only. Nothing here changes the mine or seeds its liquid cells.
const Painter=preload("res://game/world/gate_landscape.gd")
const Atlas=preload("res://game/world/cavern_atlas.gd")
const COOL:=Color("8abbdc")
const METAL:=Color("a88263")
const INK:=Color("13172b")
static var _cache:={}
var _number:=0
var _scene:Dictionary={}


func prepare(mine,dive)->void:
	var n:int=mine.sluice.id if "sluice" in mine else 0
	if not n:
		# Standalone galleries and pre-continental saves have no sluices.
		n=14
		if is_instance_valid(dive) and "fauna" in dive and dive.fauna is RefCounted and "wyrm" in dive.fauna:
			var actor=dive.fauna.wyrm
			if actor and "no" in actor:n=actor.no
	if _number==n:return
	_number=n
	if not _cache.has(n):
		if _cache.size()>=3:_cache.erase(_cache.keys()[0])
		_cache[n]=Painter.new().bake(n)
	_scene=_cache[n]


func _glow(c:CanvasItem,p:Vector2,r:float,col:Color,a:float)->void:
	c.draw_texture_rect(Atlas.halo,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(col,a))


func draw(c:CanvasItem,origin:Vector2,left:bool,t:float)->void:
	# Mirror the landmark, never the collision space. The beast enters
	# from the open half on either side of the planet.
	c.draw_set_transform(origin if left else origin+Vector2(340,0),0,Vector2(1 if left else -1,1))
	c.draw_texture_rect(_scene.art,Rect2(0,0,340,160),false)
	var cool:bool=_number in [5,7,8,9,10,12,13,16]
	var color:=COOL if cool else Color("f3ae69")
	for light in _scene.lights:
		var p:Vector2=light
		_glow(c,p,14,color,.19+.06*sin(t*2+p.x))
		_glow(c,p,5,color,.27+.11*cos(t*3+p.y))
	match _number:
		3:
			var y:=94+fposmod(t*12,14)
			c.draw_rect(Rect2(292.5,y,1,2),Color("ffc17b89"))
		5:
			for x:float in [35.,86.,228.,301.]:
				for j in 7:
					var p:=Vector2(x+sin(j*7.7)*8,46+fposmod(t*24+17*j+x,92))
					c.draw_line(p,p+Vector2(0,4),Color("bceff34e"),.6)
		11:
			_glow(c,Vector2(235,40),45,Color("ed7364"),.10+.032*cos(t))
		14:
			for j in 8:
				var v:=Vector2.from_angle(t*.27+TAU*j/8.)
				var p:=Vector2(265,77)
				c.draw_line((p+v*9).round(),(p+v*16).round(),Color("e1ae7177"),1.6)
				c.draw_rect(Rect2((p+v*14).round(),Vector2(1.5,1.5)),Color("dfab70ae"))
		15:
			for x in [54,176,267]:
				var y:=90+fposmod(t*21+x,34)
				c.draw_rect(Rect2(x-2,y,1,3),Color("ffdb8775"))
		16:
			for j in 5:
				var p:=Vector2(220,62)+(Vector2.from_angle(t*(.45+j*.08)+j*1.93)*Vector2(83-j*8,24+j*3)).rotated(j*.64)
				_glow(c,p,8,COOL,.36)
				c.draw_rect(Rect2(p.round(),Vector2(1,1)),Color("fde7b9"))
	# Dust, drifting pollen, snow, and cinders, behind every live creature.
	var rise:bool=_number in [1,6,7,9,12,14,15]
	for j in 21:
		var pace:=t*(4+j%7)
		var x:=11+fposmod(73*j+sin(t*1.4+j)*9,316)
		var y:=8+fposmod(111*j+pace*(-1 if rise else 1),139)
		var at:=Vector2(x,y).round()
		var ink:=Color(color,.31+.16*sin(j+t*2))
		if _number in [6,9,12] and j%3==0:c.draw_circle(at,1+j%2,ink,false,.5)
		elif _number in [4,7,11]:c.draw_line(at,at+Vector2(2,sin(t+j)*1.4),ink,1.)
		else:c.draw_rect(Rect2(at,Vector2.ONE),ink)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func outlets(c:CanvasItem,mine,cam:Vector2,t:float)->void:
	if not "sluice" in mine:return
	for cell:Vector2i in mine.sluice.drains:
		var dx:int=cell.x-mine.gate.x
		var entrance:bool=cell.y<mine.gate.y
		var p:=Vector2(cell)*20.-cam+Vector2(10,18)
		if not Rect2(-14,-12,508,300).has_point(p):continue
		var kind:String=mine.tile(cell.x,cell.y)
		var active:=kind in ["water","swamp","lava"]
		if mine.solid(cell.x,cell.y):continue
		var lip:bool=mine.solid(cell.x,cell.y+1)
		if entrance and lip:
			c.draw_rect(Rect2(p+Vector2(-10,-.5),Vector2(20,2.5)),INK)
			c.draw_line(p+Vector2(-10,1),p+Vector2(10,1),Color("967658"),.7)
		if not active:
			if not lip and (entrance or dx%4!=0):continue
			if absi(dx) not in [4,8]:continue
		var tint:=Color("bcd678") if kind=="swamp" else (Color("ed944c") if kind=="lava" else COOL)
		if not lip:
			# Overflow outlets in a wet chamber are wall fittings, not
			# platforms. Give them a rising pipe instead of a horizontal lip.
			c.draw_line(p,p+Vector2.DOWN*11,Color(INK,.81),3.)
			c.draw_line(p,p+Vector2.DOWN*11,Color(METAL,.51),.7)
		c.draw_rect(Rect2(p+Vector2(-5,-2),Vector2(10,4)),INK)
		c.draw_rect(Rect2(p+Vector2(-4,-1.5),Vector2(8,3)),Color(tint,.6 if active else .26))
		for x in [-3,-1,1,3]:c.draw_line(p+Vector2(x,-1),p+Vector2(x,1),INK,1.)
		if active:
			_glow(c,p,8,tint,.31)
			var at:=p+Vector2(1,-7+floor(fposmod(t*14+dx,5)))
			c.draw_line(at,at+Vector2.DOWN*2,Color(tint,.89),1.)
