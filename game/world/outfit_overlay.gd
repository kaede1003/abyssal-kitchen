extends RefCounted
## Native cave pixels. These instruments are drawn before the survey mask,
## so the headlamp and its warning light cannot reveal an unexplored room.
const Outfit = preload("res://game/core/outfit.gd")
const CREAM := Color("fff1bd")
const GOLD := Color("ffbf5b")
const MINT := Color("75fbd5")
const LILAC := Color("c5abff")
const CORAL := Color("ff7662")
const LIME := Color("bcf579")
const INK := Color("0e1931")


static func draw(canvas: CanvasItem, dive, cam: Vector2) -> void:
	if not "field_kit" in dive or not dive.field_kit or dive.recovering or not dive.combat_tuning.is_empty():
		return
	var rig: Outfit = dive.field_kit
	var actor: Vector2 = (dive.actor - cam).round()
	var clock := float(dive.elapsed) if Game.settings.motion else 0.0
	if Game.Kit.current(Game.s)=="light":_collect(canvas,dive,cam)
	if rig.lamp>0 and dive.depth>0:
		_lamp(canvas,dive,actor,rig.lamp)
	if rig.cap<dive.cave.depth and absf(float(dive.depth)-rig.cap)<11:
		_barrier(canvas,dive,cam,rig.cap,clock)
	if dive.climbing or dive.fauna.boss_active or rig.exposure.is_empty():
		return
	if rig.intensity<=0:
		# A small steady light acknowledges a fully protected crossing.
		canvas.draw_rect(Rect2(actor+Vector2(-12,2),Vector2(2,3)),MINT)
		return
	match rig.exposure:
		"mask": _pollen(canvas,actor,clock)
		"rod": _storm(canvas,rig,actor,cam,clock)
		"shell": _heat(canvas,rig,actor,clock)


static func _collect(c:CanvasItem,d,cam:Vector2)->void:
	if not d.life or not Game.settings.motion:return
	var duration:=.28
	var t:float=(d.elapsed-d.life.last_pick)/duration
	if t<0.0 or t>=1.0:return
	var item:Vector2=d.life.pick_point
	# Keep the jaws on the same sightline that produced the harvest.
	if not d.rope.clear(d.actor,item,Vector2.ONE*.45):return
	var axis:Vector2=d.actor.direction_to(item)
	var length:float=d.actor.distance_to(item)
	if length<12.0:return
	var a:Vector2=d.actor+axis*8-cam
	var p:Vector2=(a.lerp(item-cam,1.0-smoothstep(.26,1.0,t))).round()
	c.draw_line(a,p,INK,2.8)
	c.draw_line(a,p,Color("56baa4"),1.3)
	for joint in [.3,.64,1.0]:
		var q:=a.lerp(p,joint).round()
		c.draw_rect(Rect2(q-Vector2.ONE*2,Vector2(4,4)),INK)
		c.draw_rect(Rect2(q-Vector2.ONE,Vector2(2,2)),CREAM)
	for sign_ in [-1,1]:
		var n:Vector2=axis.orthogonal()*float(sign_)
		var hinge:Vector2=p+axis*2+n*3
		var tip:Vector2=p+axis*6+n*(1.0+3.0*(1.0-smoothstep(.0,.24,t)))
		var claw:=PackedVector2Array([p,hinge,tip])
		c.draw_polyline(claw,INK,2.8)
		c.draw_polyline(claw,MINT,1.25)
	c.draw_circle(p+axis*4,1.2,GOLD)


static func _lamp(c: CanvasItem,dive,at: Vector2,rank: int) -> void:
	var source := at+Vector2(5*dive.facing,-7)
	var aim: Vector2 = dive.aim
	if aim.is_zero_approx() or signf(aim.x) != dive.facing:
		aim = Vector2(dive.facing,.35).normalized()
	var previous: Vector2
	# Stop each ray on the near wall. The illuminated fan never bleeds
	# into a surveyed passage behind a second, opaque layer.
	for i in 11:
		var ray := aim.rotated((i-5)*.049)
		var reach := 32+21*rank
		for distance in range(2,reach,3):
			var cell: Vector2i = dive.tile_at(dive.actor+source-at+ray*distance)
			if dive.cave.solid(cell.x,cell.y):
				reach=distance+1
				break
		var point := source + ray*reach
		if i>0:
			var opacity := .025+.055*(1.0-absf(i-5.5)/5.0)
			c.draw_colored_polygon(PackedVector2Array([source,previous,point]),Color(CREAM,opacity))
		previous=point
	for radius in [7,4,2]:
		c.draw_circle(source,radius,Color(CREAM,.16))
	c.draw_rect(Rect2(source-Vector2.ONE,Vector2(3,2)),Color.WHITE)


static func _barrier(c:CanvasItem,dive,cam:Vector2,row:int,t:float)->void:
	# Solid rock already has a natural silhouette. A safety grate spans
	# only openings, passing liquid and light through its slots.
	var y:=roundf(row*20.0-cam.y)
	var first:=floori(cam.x/20)-1
	var steel:=Color("496178")
	var pulse:=GOLD.lerp(CREAM,.5+.5*sin(t*3))
	for x in range(first,first+27):
		if dive.cave.solid(x,row) or dive.cave.solid(x,row-1):continue
		var px:=roundf(x*20-cam.x)
		c.draw_rect(Rect2(px,y,20,4),INK)
		c.draw_rect(Rect2(px,y,20,1),steel.lightened(.4))
		c.draw_rect(Rect2(px,y+2,20,1),steel)
		for j in 4:
			c.draw_rect(Rect2(px+1+j*5,y+1,3,2),INK)
		for side in [-1,1]:
			if dive.cave.solid(x+side,row) or dive.cave.solid(x+side,row-1):
				var joint:=px+(0 if side<0 else 16)
				c.draw_rect(Rect2(joint,y,4,7),INK)
				c.draw_rect(Rect2(joint+1,y+1,2,4),pulse)
		if x%2==0:c.draw_rect(Rect2(px+7,y,6,1),pulse)


static func _pollen(c: CanvasItem,at: Vector2,t: float) -> void:
	for i in 12:
		var u := fposmod(.24*t+i*.33,1.0)
		var x := (i*37%84)-42+3*sin(i+t*2.0)
		if absf(x)<12:x+=signf(x)*10
		var p := (at+Vector2(x,19-46*u)).round()
		var opacity := sin(u*PI)
		c.draw_circle(p,4,Color(LIME,.08*opacity))
		c.draw_rect(Rect2(p,Vector2(2,2)),Color(LIME,.7*opacity))
		c.draw_rect(Rect2(p+Vector2(0,1),Vector2.ONE),Color(CREAM,opacity))


static func _storm(c: CanvasItem,rig: Outfit,at: Vector2,cam: Vector2,t: float) -> void:
	var target := rig.target-cam
	if rig.flash>0.0:
		var arc := PackedVector2Array([target+Vector2(4,-67),target+Vector2(-7,-38),
			target+Vector2(4,-41),target+Vector2(-4,-19),target+Vector2(3,-21),target])
		c.draw_polyline(arc,Color(LILAC,.36),5.0)
		c.draw_polyline(arc,Color.WHITE,1.55)
		return
	if not rig.charging():
		var p := at+Vector2(15,-9)
		c.draw_polyline(PackedVector2Array([p+Vector2(2,-3),p,p+Vector2(2,0),p+Vector2(-1,4)]),LILAC,1.25)
		return
	var r := Outfit.STRIKE_RADIUS
	c.draw_circle(target,r,Color(LILAC,.10))
	c.draw_arc(target,r,0,TAU,32,Color(LILAC,.85),1.15)
	var f := clampf((Outfit.PERIOD-rig.elapsed)/Outfit.WARNING,0,1)
	c.draw_arc(target,r+2,-PI*.5,-PI*.5+TAU*f,36,CORAL,1.15)
	for k in 4:
		var axis := Vector2.from_angle(k*PI*.5 + sin(4*t)*.1)
		c.draw_line(target+axis*(r-3),target+axis*(r+4),CREAM,1.25)


static func _heat(c: CanvasItem,rig: Outfit,at: Vector2,t: float) -> void:
	for side in [-1,1]:
		for i in 3:
			var u := fposmod(t*.8+float(i)/3.0,1.0)
			var p := at+Vector2(side*(14+i*3+sin(t*9+i)),14-u*22)
			c.draw_rect(Rect2(p.round(),Vector2(1,3)),Color(CORAL,1.0-u*.8))
	if rig.charging():
		var f := clampf((Outfit.PERIOD-rig.elapsed)/Outfit.WARNING,0,1)
		c.draw_arc(at,18,-PI*.5,-PI*.5+TAU*f,36,CORAL,1.2)
