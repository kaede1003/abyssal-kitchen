extends RefCounted
## A quiet, violet canopy over the acoustic switches. The predator is the
## same creature as on the combat route, drawn behind the escort and diver.
const Paint=preload("res://game/world/intercept_run_art.gd")
const Ink=preload("res://game/world/depth_event_art.gd")
const Signs=preload("res://game/world/abyss_trials_art.gd")
const TEX_OBELISK_DIM: Texture2D = preload("res://game/art/v23/props/obelisk_dim.png")
const TEX_OBELISK_LIT: Texture2D = preload("res://game/art/v23/props/obelisk_lit.png")
const NIGHT:=Color("191730")
const LILAC:=Color("9c99ef")
const SLATE:=Color("3b4166")
const DEEP:=Color("243057")
const PEARL:=Color("fdf2d2")
const BRASS:=Color("bd754d")
const RUBY:=Color("d45259")
const WINE:=Color("7f3d58")
const GOLD:=Color("ffcb77")
const JADE:=Color("87ffe4")


static func _bar(c:CanvasItem,p:Vector2,x:float,y:float,w:float,h:float,tint:Color)->void:
	c.draw_rect(Rect2((p+Vector2(x,y)).round(),Vector2(w,h)),tint)


static func _grate(c:CanvasItem,p:Vector2,k:int)->void:
	_bar(c,p,-10,10,20,4,NIGHT)
	_bar(c,p,-10,10,20,1,SLATE)
	_bar(c,p,-8,10,16,1,LILAC)
	_bar(c,p,-6,11,12,1,DEEP)
	for side:int in [-1,1]:
		_bar(c,p,side*8-1,10,2,4,BRASS)
		_bar(c,p,side*8-1,10,2,1,GOLD)
		_bar(c,p,side*4-1,11,3,2,SLATE)
	if k%3==0:
		c.draw_arc(p+Vector2(0,11),6.,.14,PI-.14,8,NIGHT,2.6)
		c.draw_arc(p+Vector2(0,11),6.,.14,PI-.14,8,BRASS,.8)
		Paint._lens(c,p+Vector2(0,16),1.5,LILAC)


static func _shelter(c:CanvasItem,p:Vector2,index:int,passed:bool,goal:bool,t:float)->void:
	var hue:=JADE if passed else (GOLD if goal else LILAC)
	var lamp:=p-Vector2(0,14)
	Ink._halo(c,lamp,hue,14.+1.4*sin(t*3.4))
	for side:int in [-1,1]:
		_bar(c,p,side*12-2,-6,4,16,NIGHT)
		_bar(c,p,side*12-1,-5,2,13,SLATE)
		_bar(c,p,side*12-2,5,4,2,BRASS)
		_bar(c,p,side*12-3,7,6,3,NIGHT)
		_bar(c,p,side*12-2,7,4,1,GOLD)
		for n in 3:
			var a:=p+Vector2(side*(1+n*4),-14+n*n)
			var b:=a+Vector2(side*5,2*n+1)
			Paint._rib(c,a,b,2.8,BRASS if n%2==0 else SLATE)
		Paint._lens(c,p+Vector2(12*side,-5),2.,hue)
	if index==2:
		Paint._rib(c,p+Vector2(0,9),lamp,3.6,SLATE)
		Paint._rib(c,p-Vector2(7,0),p+Vector2(7,0),3.,BRASS)
		Paint._lens(c,p,4.,GOLD)
	elif index==4:
		Ink._icon(c,"O013",p,16.)
	else:
		c.draw_arc(p,7.,0.,PI,12,DEEP,3.)
		c.draw_arc(p,7.,0.,PI,12,JADE if passed else LILAC,1.)
	Paint._lens(c,lamp,3.5,hue)
	if goal:Ink._spark(c,lamp-Vector2(0,5.+sin(t*4.)),PEARL)


static func _window(c:CanvasItem,p:Vector2,quiet:bool,passed:bool,ready:bool,t:float)->void:
	var hue:=JADE if passed else (Color("ff7064") if quiet else GOLD)
	var beacon:=p-Vector2(0,13)
	var wave:=sin(t*5.)
	Ink._halo(c,beacon,hue,14.+1.6*wave)
	var ob_tex: Texture2D = TEX_OBELISK_LIT if (passed or not quiet) else TEX_OBELISK_DIM
	var ob_tint: Color = Color(0.85, 1.0, 0.95) if passed else (Color(1.0, 0.72, 0.70) if quiet else Color(1.0, 0.94, 0.76))
	c.draw_texture_rect(ob_tex, Rect2(p + Vector2(-9.0, -14.0), Vector2(18.0, 24.0)), false, ob_tint)
	if not passed:
		if ready:
			c.draw_dashed_line(beacon,p+Vector2(0,7),Color(JADE,.62),1.,2.)
		else:
			c.draw_line(beacon,p+Vector2(0,7),Color(hue,.26),4.)
			c.draw_line(beacon,p+Vector2(0,7),Color(hue,.82),.85)
			Ink._dot(c,p+Vector2(0,-2.+wave*8.),Vector2(5,1),PEARL)
		if quiet:
			for j in 2:
				var r:=7.+fposmod(t*9.+j*6.,12.)
				c.draw_arc(beacon,r,.88,2.28,13,Color(hue,(19.-r)*.06),.9)


static func _hunter(e,d,c:CanvasItem,cam:Vector2,t:float)->void:
	# Patrol along the escort's gallery. When a shutter catches the lamp,
	# the hunter dives in, then sweeps past the insulated glass.
	var danger:bool=e.task.stalled or e.alarm>0.
	var sweep:=sin(t*1.53)
	var sx:int=e.direction()
	var load_p:Vector2=e.load_at()
	var dive:float=1.-e.alarm/.84
	var world:Vector2=load_p+Vector2(sx*(28.+88.*sweep),-51.+8.*sin(t*2.2))
	if e.alarm>0.:
		world=e.seen+Vector2(sx*(.37-dive)*245.,-54.+39.*sin(dive*PI))
	elif e.task.stalled:
		world=load_p+Vector2(sx*32.*sweep,-33.+8.*sin(t*2.6))
	if not e.visible(d,world):
		# In a narrow drilled passage the hunter's eyes glint through
		# cracks. Never paint its body over a solid cell.
		var at:Vector2=load_p+Vector2.UP*20.
		if not e.visible(d,at,true):return
		var pos:Vector2=(at-cam).round()
		var tint:Color=e.ALERT if danger else LILAC
		Ink._halo(c,pos,tint,12.)
		for side:int in [-1,1]:
			var eye:=pos+Vector2(side*4,sin(t*3.)-1)
			Ink._dot(c,eye,Vector2(3,2),tint)
			Ink._dot(c,eye,Vector2.ONE,PEARL)
		return
	var p:Vector2=(world-cam).round()
	for n in range(1,5):
		var fin:=p+Vector2((7*n+8)*sx,sin(t*3.+n)*4.)
		c.draw_line(fin,fin+Vector2(4.+n,sin(t*4.)),Color(LILAC,.33),1.)
	c.draw_set_transform(p,-.47*cos(t*1.5),Vector2.ONE*(.89 if danger else .65))
	Paint._shrimp(c,Vector2.ZERO,t,sin(PI*dive) if e.alarm>0. else .15,false,danger,0.)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _load(e,c:CanvasItem,p:Vector2,t:float)->void:
	var dim:bool=e.task.dim
	var tint:Color=e.DIM if dim else e.BRIGHT
	if e.task.stalled:tint=e.ALERT
	var hover:=sin(4.*t)
	Ink._halo(c,p,tint,16. if dim else 24.+hover*2.)
	if not dim:
		for i in 7:
			var f:=fposmod(t*.55+i*.141,1.)
			var spark:=p+Vector2(12.*sin(i*3.+f*3.),8.-26.*f)
			Ink._dot(c,spark,Vector2.ONE,Color(GOLD,sin(PI*f)))
	var at:=p+Vector2(0,hover if e.whale() else 0.)
	Paint._pod(c,at,e.whale(),t)
	for side:int in [-1,1]:
		var foot:=p+Vector2(10*side,7)
		Paint._rib(c,foot,p+Vector2(0,7),2.,SLATE)
		Paint._lens(c,foot,1.7,tint)
	if dim:
		c.draw_circle(p,12.,Color(DEEP,.61))
		c.draw_arc(p,12.,PI,2.*PI,17,LILAC,1.4)
		c.draw_arc(p,10.,PI*1.16,PI*1.65,8,PEARL,.85)
	else:
		Paint._lens(c,p+Vector2.UP*7,2.2,tint)


static func _canopy(e,d,c:CanvasItem,cam:Vector2)->void:
	if not e.task.roof:return
	for i in range(1,absi(e.task.arm)):
		var w:Vector2=e.anchor+Vector2(20*i*e.direction(),-20)
		var p:Vector2=(w-cam).round()
		if not Ink.WINDOW.has_point(p) or not e.visible(d,w,true):continue
		var cell:Vector2i=d.tile_at(w)
		var index:int=cell.y*d.cave.width+cell.x+d.cave.half_width
		if not d.cave.physics.canopy.has(index):continue
		var caught:bool=d.cave.physics.falling.has(index)
		var glow:=GOLD if caught else JADE
		_bar(c,p,-10,7,20,3,NIGHT)
		_bar(c,p,-10,8,20,1,BRASS if caught else LILAC)
		for k in [-10,0]:
			c.draw_line(p+Vector2(k,7),p+Vector2(k+5,4),SLATE,2.)
			c.draw_line(p+Vector2(k+5,4),p+Vector2(k+10,7),SLATE,2.)
			_bar(c,p,k+4,4,2,2,glow)
		Paint._lens(c,p+Vector2(0,8),1.45,glow)


static func paint(e,d,c:CanvasItem,cam:Vector2,t:float)->void:
	_canopy(e,d,c,cam)
	if not e.active():return
	for row in 2:
		for i in range(absi(e.task.arm)+1):
			var w:Vector2=e.anchor+Vector2(i*20*e.direction(),-row*e.height())
			var p:Vector2=(w-cam).round()
			if not Ink.WINDOW.has_point(p) or not e.visible(d,w,true):continue
			if e.visible(d,w):_grate(c,p,i)
			elif (row==1)==(e.task.step==3):
				_bar(c,p,-4,6,8,1,SLATE)
				_bar(c,p,-2,6,4,1,LILAC)
	for i in e.task.rise:
		var w:Vector2=e.point(e.width()+10.+i*20.)
		if not e.visible(d,w):continue
		var p:Vector2=(w-cam).round()
		for side:int in [-1,1]:
			_bar(c,p,side*12-1,-10,3,20,NIGHT)
			_bar(c,p,side*12,-10,1,20,BRASS)
			_bar(c,p,side*12-1,-1,3,2,LILAC)
	for w in e.windows():
		var world:Vector2=e.point(w)
		if not e.visible(d,world):continue
		var quiet:bool=e.mask_at(w)==1
		_window(c,(world-cam).round(),quiet,e.task.pos>w,quiet==e.task.dim,t)
	for i in range(1,5):
		var w:Vector2=e.point(e.stop(i))
		if not e.visible(d,w):continue
		_shelter(c,(w-cam).round(),i,i<=e.task.step,e.task.step+1==i,t)
	_hunter(e,d,c,cam,t)
	if e.visible(d,e.load_at()):
		var cart:Vector2=e.load_at()
		var tail:Vector2=cart-e.axis()*19.
		if not e.moored() and e.visible(d,tail) and d.fauna._visible(cart,tail):
			Paint._rib(c,cart-cam,tail-cam,1.4,SLATE)
			cart=tail
		_load(e,c,(cart-cam).round(),t)


static func foreground(e,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if e.can_brace(d):
		var sign_at:Vector2=(e.station()-cam).round()-Vector2(0,30)
		c.draw_circle(sign_at,7.,NIGHT)
		Signs._arrow(c,sign_at-Vector2(0,2),Vector2.UP,JADE)
		c.draw_arc(sign_at,6.,-PI*.5,TAU*maxf(.01,e.task.rivet)-PI*.5,16,GOLD,1.4)
	if not e.visible(d,e.load_at()):return
	var p:Vector2=(e.load_at()-cam).round()
	var tag:=p-Vector2(0,24+sin(t*4.))
	var tint:Color=e.DIM if e.task.dim else GOLD
	if e.task.stalled:
		Signs._rim(c,p,t*2.,e.ALERT,15.)
		tint=e.ALERT
	if e.moored():
		if e.task.step==1:
			var axis:Vector2=Vector2.RIGHT*e.call_side()
			Signs._arrow(c,p+axis*(18.+sin(4.*t)),axis,GOLD)
			Signs._arrow(c,p+axis*(25.+sin(4.*t)),axis,PEARL)
			if e.task.charge>0.:
				c.draw_arc(p,14.,-PI*.5,-PI*.5+TAU*e.task.charge,23,GOLD,1.7)
		else:Ink._spark(c,tag,JADE)
		return
	# Pin the lamp above the pilot, who usually overlaps the sled.
	c.draw_circle(tag,5.2,NIGHT)
	Paint._lens(c,tag,3.4,tint)
	if e.task.dim:c.draw_circle(tag-Vector2(1,1),2.6,NIGHT)
	else:Ink._spark(c,tag,PEARL)
	if not e.task.stalled:Signs._arrow(c,tag+e.axis()*(10.+sin(t*4.)),e.axis(),tint)
