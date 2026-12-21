extends RefCounted
## A single world-space cue on the visible relief. Reuse the backpack
## shell so the player can recognise the action without a second HUD.
const Dock=preload("res://game/world/shell_dock.gd")
const INK:=Color("112035")
const FOAM:=Color("9bfef0")
const PEARL:=Color("fff7cf")
const KEY:=Color("ffdb84")


static func _lit(d,p:Vector2)->bool:
	var cell:Vector2i=d.tile_at(p)
	if absi(cell.x)>d.cave.half_width or cell.y<0 or cell.y>=d.cave.depth:return false
	var k:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	return k<d.sight.visible.size() and d.sight.visible[k] and not d.cave.solid(cell.x,cell.y) \
		and d.cave.tile(cell.x,cell.y)!="lava" and d.fauna._visible(d.actor,p)


static func marker(d)->Vector2:
	if not Game.settings.hints or d.finished or d.recovering or d.hp<=0 or not d.card.is_empty():return Vector2.INF
	var guard=d.fauna.free_guard
	if guard.count()==0 or d.major_combat():return Vector2.INF
	var at:Vector2=guard.shrine(d)
	if not at.is_finite() or not _lit(d,at) or guard._reserved(d.fauna):return Vector2.INF
	# Never cover the player's helmet. The alternatives still require an
	# unobstructed view of both the centre and the actual glyph.
	if at.distance_to(d.actor)<22.:
		for delta in [Vector2.UP,Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN]:
			var p:Vector2=at+delta*d.TILE
			if p.distance_to(d.actor)>=20. and _lit(d,p):return p
		return Vector2.INF
	return at


static func _pixel(c:CanvasItem,p:Vector2,color:Color)->void:
	c.draw_rect(Rect2(p,Vector2.ONE),color)


static func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	var at:=marker(d)
	if not at.is_finite():return
	var origin:=(at-cam).round()
	if not Rect2(-10,-10,500,290).has_point(origin):return
	# Each ornament, including the highest point of the bob, fits inside
	# one live cell. No glow spill onto the other side of a closed gate.
	var shell:=origin+Vector2(-9,-6+roundf(sin(t*3.)))
	for y in Dock.PIXELS.size():
		var row:String=Dock.PIXELS[y]
		for x in row.length():
			if row[x]==" ":continue
			var p:=shell+Vector2(x,y)
			_pixel(c,p+Vector2.DOWN,INK)
			_pixel(c,p,Dock.GLASS[row[x]])
	var spark:=origin+Vector2(-7,-7)
	_pixel(c,spark,PEARL)
	if sin(t*4.)>.3:
		for delta in [Vector2.LEFT,Vector2.UP,Vector2.RIGHT,Vector2.DOWN]:
			_pixel(c,spark+delta,FOAM)
	var q:=origin+Vector2(5,-4)
	c.draw_rect(Rect2(q-Vector2(4,4),Vector2(9,10)),INK)
	c.draw_rect(Rect2(q-Vector2(3,5),Vector2(7,12)),INK)
	c.draw_rect(Rect2(q-Vector2(3,4),Vector2(7,9)),KEY)
	c.draw_rect(Rect2(q-Vector2(3,4),Vector2(7,1)),PEARL)
	var rows:=[2,6,10,18,31,2,2]
	for y in rows.size():
		for x in 5:
			if rows[y]&(16>>x):_pixel(c,q+Vector2(x-2,y-3),INK)
