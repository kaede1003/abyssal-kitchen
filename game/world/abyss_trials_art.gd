extends RefCounted
## Field sprites are drawn under the pilot. Only action cues, water spray
## and the escort lamp appear above the rope. Layers use world pixels.
const Etch=preload("res://game/world/depth_event_art.gd")
const TEX_LEVER: Texture2D = preload("res://game/art/v23/props/lever_brass.png")
const TINT:=[Color("8ae7e8"),Color("ffbe76"),Color("f8d570"),Color("eda4fd")]
const SPRITES:=["A028","A018","A022","C070"]
const INK:=Color("14172d")
const WHITE:=Color("fff3dc")
const JADE:=Color("6dfac4")
const CORAL:=Color("ff6259")
const GOLD:=Color("ffcc66")


static func paint(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var p:Vector2=(rig.anchor-cam).round()
	if not Etch.WINDOW.has_point(p):return
	var kind:int=rig.current.kind
	var shade:Color=TINT[kind]
	var tile:Vector2i=d.tile_at(rig.anchor)
	if not rig._seen(d,rig.anchor):
		if d.surveyed(tile) and d.cave.solid(tile.x,tile.y):
			for i in 5:
				Etch._dot(c,p+Vector2(i*2-4,absi(i-2)-2),Vector2(2,1),shade.darkened(.27))
		return
	if kind==3 and not rig.task.is_empty():return
	var glow:=sin(3.2*t)
	Etch._halo(c,p,shade,24.+glow)
	if kind==3:
		Etch._icon(c,SPRITES[kind],p+Vector2(0,glow*2),22.,glow*.09)
	else:
		# Formal Hi-Bit brass trial console/lever sprite with emblem badge
		var active_now: bool = not rig.task.is_empty()
		var sz := Vector2(22.0, 22.0)
		c.draw_set_transform(p + Vector2(0.0, 1.0), 0.0, Vector2(-1.0 if active_now else 1.0, 1.0))
		c.draw_texture_rect(TEX_LEVER, Rect2(-sz * 0.5, sz), false, Color(1.0, 1.0, 1.0, 1.0))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		Etch._icon(c,SPRITES[kind],p + Vector2(0.0, -11.0 + glow * 1.2),13.,t*.62 if kind==0 else 0.)
	if rig.task.is_empty():Etch._spark(c,p+Vector2(0,-18+glow),WHITE)


static func _arrow(c:CanvasItem,p:Vector2,v:Vector2,tone:Color)->void:
	for sign_:int in [-1,1]:
		var a:=p-v*3+v.orthogonal()*3*sign_
		c.draw_line(a.round(),p.round(),INK,3.)
		c.draw_line(a.round(),p.round(),tone,1.25)


static func _rim(c:CanvasItem,p:Vector2,t:float,col:Color,r:=13.)->void:
	for i in 4:
		var a:=t+i*PI*.5
		c.draw_arc(p,r,a,a+.88,7,INK,2.6)
		c.draw_arc(p,r,a,a+.88,7,col,1.3)


static func _bellows(c:CanvasItem,p:Vector2,t:float,phase:int)->void:
	var up:=phase%2==0
	var direction:=Vector2.UP if up else Vector2.DOWN
	var col:Color=TINT[0] if up else GOLD
	for sign_:int in [-1,1]:
		var edge:=p+Vector2(10*sign_,0)
		Etch._dot(c,edge,Vector2(4,10),INK)
		Etch._dot(c,edge,Vector2(3,7),col.darkened(.38))
		Etch._dot(c,edge,Vector2(2,4),WHITE)
		_arrow(c,edge+direction*(11.+sin(t*6.)),direction,col)
		if phase==2:_arrow(c,edge+direction*(16.+sin(t*6.)),direction,col)
	for k in 10:
		var a:=fposmod(t*1.53+k*.44,1.)
		var q:=p+direction*(a-.5)*31.+Vector2(sin(k*5.2+t*2.)*7.,0)
		Etch._dot(c,q,Vector2(1,.85+a),Color(col,sin(a*PI)*.75))
	c.draw_dashed_line(p+Vector2.LEFT*8,p+Vector2.RIGHT*8,Color(col,.77),1.,2.)


static func _skiff(c:CanvasItem,p:Vector2,t:float,mine:Vector2)->void:
	c.draw_dashed_line(p,mine,Color(WHITE,.68),1.,3.)
	_rim(c,p,t*1.6,JADE,14.)
	_arrow(c,p+(mine-p).normalized()*17.,(mine-p).normalized(),JADE)
	Etch._halo(c,mine,CORAL,17.)
	for i in 5:
		var axis:=Vector2.from_angle(i*TAU/5.+1.8*t)
		c.draw_line(mine+axis*4,mine+axis*8,INK,2.2)
		Etch._dot(c,mine+axis*7,Vector2(2,2),GOLD)
	c.draw_circle(mine,5.2,INK)
	c.draw_circle(mine,4.1,Color("ae3149"))
	c.draw_circle(mine,2.7,CORAL)
	c.draw_circle(mine,1.2+.43*sin(8.*t),WHITE)


static func _seam(c:CanvasItem,p:Vector2,t:float,side:int,charge:float)->void:
	var v:=Vector2.RIGHT*side
	var q:=p+v*9.
	Etch._halo(c,q,GOLD,19.)
	for i in 3:
		var a:=q+Vector2(0,(i-1)*5)
		Etch._dot(c,a,Vector2(7,5),INK)
		Etch._dot(c,a,Vector2(5,4),Color("bb6657"))
		Etch._dot(c,a+v,Vector2(3,3),GOLD)
		Etch._dot(c,a+v+Vector2.UP,Vector2(3,1),WHITE)
	var b:=q+v*(7.+sin(t*6.))
	_arrow(c,b,v,GOLD)
	if charge>0:
		c.draw_arc(q,10.,-PI*.5,-PI*.5+TAU*charge,22,JADE,1.6)
		for j in 4:
			var f:=fposmod(t*3.+j*.25,1.)
			Etch._dot(c,q+Vector2(-side*8.*f,4.*sin(j*4.4)*f),Vector2(1.4,1.1),Color(WHITE,1.-f))


static func _band(c:CanvasItem,p:Vector2,t:float,dark:bool)->void:
	var col:Color=TINT[3] if dark else JADE
	for side in [-1,1]:
		var a:=p+Vector2(side*9,0)
		Etch._halo(c,a,col,16.)
		if dark:
			for i in 3:
				var v:=a+Vector2((i-1)*2.4,0)
				for j in 4:
					var q:=v+Vector2(sin(i+t*3+j)*1.4,2.)
					c.draw_line(v,q,Color(col,1.-j*.16),1.)
					v=q
			c.draw_arc(a,5.,PI,2*PI,10,INK,4.)
			c.draw_arc(a,5.,PI,2*PI,10,col,2.)
			Etch._dot(c,a,Vector2(9,2),WHITE)
		else:
			for i in 3:
				var v:=a+Vector2(i-1,7)
				for j in 5:
					var q:=v+Vector2(sin(t*3+j*1.8)+(i-1)*.65,-2.)
					c.draw_line(v,q,col.darkened(.08*(4-j)),1.75)
					v=q
				Etch._spark(c,v,WHITE)
	c.draw_dashed_line(p+Vector2.LEFT*7,p+Vector2.RIGHT*7,Color(col,.55),1.,3.)


static func foreground(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var kind:int=rig.current.kind
	var point:Vector2=rig.marker()
	var p:Vector2=(point-cam).round()
	var body:Vector2=d.actor-cam
	if kind==3:
		var lamp:Color=TINT[3] if rig.task.dim else JADE
		# In horizontal galleries the floor occupies the normal trailing
		# position. Tuck the calf into the open side of the pilot's trail.
		var bob:=sin(t*4.)*1.7
		for offset:Vector2 in [Vector2(2*sin(t*3.),16.+bob),Vector2(-18*d.facing,bob),Vector2(0,-17.+bob),Vector2(18*d.facing,bob)]:
			var tail:=body+offset
			if not rig._seen(d,tail+cam) or not d.fauna._visible(d.actor,tail+cam):continue
			Etch._halo(c,tail,lamp,16.)
			Etch._icon(c,"C070",tail,16.,.2*sin(t*3.),float(-d.facing))
			break
		var guide:=body+Vector2(11*d.facing,-4)
		Etch._halo(c,guide,lamp,9. if rig.task.dim else 18.)
		c.draw_circle(guide,3.2,INK)
		c.draw_circle(guide,2.45,lamp)
		if rig.task.dim:c.draw_circle(guide+Vector2(1,-1),1.9,INK)
		else:Etch._spark(c,guide,WHITE)
	if rig.outlying():
		var tint:Color=TINT[kind]
		if rig.task.armed:tint=CORAL
		if kind==3:tint=TINT[3] if rig.dark() else JADE
		if body.distance_to(p)>25:
			var dir:=body.direction_to(p)
			var q:=body+dir*(24.+2.*sin(t*4.))
			_arrow(c,q,dir,tint)
			Etch._dot(c,q-dir*7,Vector2(2,2),tint)
		if not Etch.WINDOW.has_point(p) or not rig._seen(d,point):return
		Etch._halo(c,p,tint,24.)
		_rim(c,p,t,tint)
		Etch._icon(c,["A028","A017","O038","O030"][kind],p,17.)
		if rig.task.armed:
			for k in 4:
				Etch._dot(c,p+Vector2.from_angle(t+k*PI/2.)*10.,Vector2(4,4),CORAL)
		return
	if not Etch.WINDOW.has_point(p) or not rig._seen(d,point):return
	match kind:
		0:_bellows(c,p,t,rig.task.stage)
		1:
			var target:Vector2=rig.mine()
			if rig._seen(d,target):_skiff(c,p,t,target-cam)
			else:_rim(c,p,t,JADE)
		2:_seam(c,p,t,rig.side(),rig.task.charge)
		3:_band(c,p,t,rig.dark())
