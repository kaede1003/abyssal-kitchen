extends RefCounted
## Read-only landing preview. No changes to character motion, drilling,
## damage or terrain. World coordinates use the same 20 px/metre as boots.
const REACH:=88.
const GOLD:=Color("ffb338")
const RIM:=Color("652f22")
const LIGHT:=Color("fff3b1")
const INK:=Color("171535")
var active:=false
var contact:=Vector2.INF
var _rung:=false


static func _lit(d,x:int,y:int)->bool:
	if y<0:return true
	var index:int=y*d.cave.width+x+d.cave.half_width
	return index>=0 and index<d.sight.visible.size() and d.sight.visible[index]!=0 and d.surveyed(Vector2i(x,y))


static func _soft(d,cell:Vector2i,gap:float,mine:Vector2,dt:float)->bool:
	# Count only the exposed face. A continuous down-cut can have several
	# ticks on the rock before the boots arrive, even at terminal velocity.
	if mine.y<.99 or d.firing>0. or d.impact.locked(d,cell):return false
	var duration:float=d.impact.seconds(d,cell,mine)
	if duration<=0.:return false
	if d.drill_cell==cell:duration*=1.-d.drill_part
	var window:float=minf(gap,d.REACH-d.FOOT.y)/d.vel.y
	return duration+dt*.5<=window


static func _landing(d,mine:Vector2,dt:float)->Vector2:
	var feet:Vector2=d.actor+d.FOOT
	var tile:float=d.TILE
	var x:=floori(feet.x/tile)
	var first:=floori(feet.y/tile)
	for y in range(first,floori((feet.y+REACH)/tile)+1):
		# Survey memory alone must not disclose a hidden ledge.
		if not _lit(d,x,y) or d.cave.falling_at(x,y)!="air":return Vector2.INF
		if not d.cave.solid(x,y):
			if d.cave.tile(x,y)!="air":return Vector2.INF
			continue
		var surface:=y*tile
		var gap:=surface-feet.y
		if gap<=0. or d.fall_distance+gap<=tile*5.:return Vector2.INF
		# The cable and the pressure grate can both end a descent early.
		if d.rope.length+gap>=d.rope.max_length or (d.field_kit and y>=d.field_kit.cap):return Vector2.INF
		if d.express.held and d.express.limit>feet.y and d.express.limit<=surface:return Vector2.INF
		# Query one-way decks without advancing them. Include the edge case
		# where the deck and rock face share a height.
		if d.saga.rail(d,gap+.01)<=gap or d.reef.rail(d,gap+.01)<=gap or d.wilds.rail(d,gap+.01)<=gap or d.convoy.rail(d,gap+.01)<=gap:return Vector2.INF
		# Give an easy cut the benefit of the doubt, except after a long
		# unbroken drop. Then even a brief jam can cost 40 HP or more.
		# Never look behind the first exposed face to predict a blockage.
		if _soft(d,Vector2i(x,y),gap,mine,dt) and (d.fall_distance<15.*tile or gap>3.*tile):return Vector2.INF
		var eta:float=gap/d.vel.y
		if d.invincible>=eta:return Vector2.INF
		# Do not point to the edge of a ledge the player is leaving.
		var ahead:=floori((feet.x+d.vel.x*eta)/tile)
		if ahead!=x and (not _lit(d,ahead,y) or not d.cave.solid(ahead,y)):return Vector2.INF
		for dx in [-4,0,4]:
			if d.cave.fluid_at(Vector2(feet.x+dx,surface-.1))!="air":return Vector2.INF
		return Vector2(feet.x,surface)
	return Vector2.INF


func _ring()->void:
	Sound.fx("alarm")


func tick(d,mine:=Vector2.ZERO,dt:=1./60.)->void:
	active=false
	contact=Vector2.INF
	if d.grounded or d.climbing or d.fall_distance<=0. or d.vel.y<=0.:
		_rung=false
		return
	if not Game.settings.hints or d.hp<=0 or d.recovering or d.finished or not d.card.is_empty():return
	if d.wet() or d.suspended or d.rope.taut or d.vel.y<=150. or d.fall_distance<d.TILE*3.:return
	contact=_landing(d,mine,dt)
	active=contact.is_finite()
	if active and not _rung:
		_rung=true
		if Game.settings.master>0. and Game.settings.fx>0.:_ring()


static func _chevron(c:CanvasItem,p:Vector2,tint:Color)->void:
	# Stepped pixels stay crisp at both 2x and 3x display scales.
	for i in range(-4,5):
		var q:=p+Vector2(i,absi(i)*.75).floor()
		c.draw_rect(Rect2(q-Vector2.ONE,Vector2(3,5)),INK)
	for i in range(-4,5):
		var q:=p+Vector2(i,absi(i)*.75).floor()
		c.draw_rect(Rect2(q,Vector2(1,3)),RIM)
		c.draw_rect(Rect2(q,Vector2(1,2)),tint)
		if absi(i)<=2:c.draw_rect(Rect2(q,Vector2.ONE),LIGHT)


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not active or not Game.settings.hints or d.recovering or d.finished or d.hp<=0 or not d.card.is_empty():return
	var boot:Vector2=(d.actor+d.FOOT-cam).round()
	var face:Vector2=(contact-cam).round()
	var beat:float=.5+.5*sin(t*14.) if Game.settings.motion else .5
	if face.y-boot.y>17.:
		var cue:=boot+Vector2(0,6.-roundf(beat*2.))
		_chevron(c,cue,GOLD.lerp(LIGHT,beat*.42))
		_chevron(c,cue+Vector2(0,5),Color("ef791f").lerp(GOLD,1.-beat))
	# Light only the actual point of contact, never the tile below it.
	for side:int in [-1,1]:
		c.draw_rect(Rect2(face+Vector2(side*5-2,-2),Vector2(4,2)),RIM)
		c.draw_rect(Rect2(face+Vector2(side*5-1,-2),Vector2(3,1)),GOLD)
	c.draw_rect(Rect2(face-Vector2(1,3),Vector2(2,2)),LIGHT)
