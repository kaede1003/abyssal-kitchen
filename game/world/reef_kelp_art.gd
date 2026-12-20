extends RefCounted
## A tidal comb woven into the rock. All visible rails, stakes, shell
## impacts and moving tide marks use the same lane as the live grazer.
const Ink=preload("res://game/world/depth_event_art.gd")
const EDGE:=Color("14162f")
const RIND:=Color("653044")
const BARK:=Color("964039")
const BRASS:=Color("d98548")
const CREAM:=Color("fff4cf")
const MINT:=Color("8cf6b7")
const WAVE:=Color("5fe3eb")
const RED:=Color("ff7767")
const KELP:=Color("238685")
const GOLD:=Color("ffca65")
const KNOT:=Color("375163")
const SHELL:=[
	"......######......",
	"....##wwwwgg##....",
	"...#wwggggggos#...",
	"..#wggorrrrogoo#..",
	".#wggor#####roos#.",
	".#wgo#ssroog#rros#",
	"#wgo#srgwwwog#ros#",
	"#wgo#rgworrgo#rrs#",
	"#ggor#gor#ogo#ros#",
	"#goo##go##ggoross#",
	"#goor#gooogrrosss#",
	".#gorrr###rroos##.",
	".#ogorrrrrooggs#..",
	"..#oggooooggos#...",
	"...#roggggoss#....",
	"....##rosss##.....",
	"......#####......."]
static var _spiral:Texture2D


static func _shell()->Texture2D:
	if _spiral:return _spiral
	var pixels:=Image.create(18,17,false,Image.FORMAT_RGBA8)
	var colors:={"#":EDGE,"w":CREAM,"g":GOLD,"o":Color("f78743"),"r":Color("bd4846"),"s":RIND}
	for y in SHELL.size():
		var row:String=SHELL[y]
		for x in row.length():
			if row[x]!=".":pixels.set_pixel(x,y,colors[row[x]])
	_spiral=ImageTexture.create_from_image(pixels)
	return _spiral


static func _gem(c:CanvasItem,p:Vector2,tint:Color)->void:
	Ink._dot(c,p,Vector2(3,5),EDGE)
	Ink._dot(c,p,Vector2(5,3),EDGE)
	Ink._dot(c,p,Vector2(3,3),tint)
	Ink._dot(c,p-Vector2(0,1),Vector2.ONE,CREAM)


static func _strand(c:CanvasItem,root:Vector2,h:float,t:float,prickly:bool,bias:float)->void:
	var tint:=RED if prickly else MINT
	var dark:=RIND if prickly else Color("15404d")
	var blade:=Color("cb5051") if prickly else KELP
	var a:=root.round()
	for n in 7:
		var u:float=(n+1)/7.
		var q:Vector2=(root+Vector2(u*(bias*1.4+sin(t*1.73+u*4.+bias)*2.),-u*h)).round()
		c.draw_line(a,q,dark,3.2 if n<5 else 2.4)
		c.draw_line(a,q,blade,1.7)
		if (n+int(absf(bias)))%2==1:
			var dir:=1. if n<3 else -1.
			var leaf:Vector2=q+Vector2(dir*(2.+absf(bias)*.35),-2.)
			c.draw_line(q,leaf,dark,2.)
			c.draw_line(q,leaf,blade,1.)
			Ink._dot(c,leaf,Vector2(1.5,2.),tint)
		a=q
	Ink._dot(c,a,Vector2(2,2),tint)
	if prickly:Ink._dot(c,a-Vector2(0,2),Vector2(1,2),GOLD)


static func _lane(v,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var side:int=v.side()
	var flow:float=signf(v.task.speed) if v.task.speed!=0. else -1.
	for j in range(absi(v.task.arm)+1):
		var q:Vector2=v.point(20.*j)
		if not v.visible(d,q,true):continue
		var p:Vector2=(q-cam).round()
		if not v.visible(d,q):
			for i in 3:Ink._dot(c,p+Vector2(3*i-4,4+cos(t*3+i)*2),Vector2(2,1),BRASS)
			continue
		var feet:=p+Vector2(0,10)
		for n in range(-10,10,2):
			var w:float=n+20*j
			var q2:Vector2=feet+Vector2(n*side,roundf(cos(w*.27)*1.3))
			Ink._dot(c,q2+Vector2(0,2),Vector2(2.,4.),EDGE)
			Ink._dot(c,q2+Vector2(0,1),Vector2(2.,2.5),RIND if n%4 else KNOT)
			Ink._dot(c,q2,Vector2(2.,1.),BRASS if j%3==0 else KELP)
			if n%6==0:Ink._dot(c,q2+Vector2(0,3),Vector2(1,2),KELP.darkened(.28))
		if j%2==0:
			_gem(c,feet+Vector2(3,1),GOLD)
			if not d.cave.solid(d.tile_at(q).x,v.site.y+1):
				var prev:=feet+Vector2(-4.,3.)
				for h in range(1,6+j%5):
					var drop:=Vector2(roundf(sin(h*.9+t*1.4+j)),2.)
					c.draw_line(prev,prev+drop,KELP.darkened(.25),1.4)
					if h%3==0:Ink._dot(c,prev+Vector2(1,0),Vector2(2.,2.),MINT.darkened(.35))
					prev+=drop
				Ink._dot(c,prev,Vector2(2.,2.),WAVE)
			_strand(c,feet-Vector2(3,1),5.+absf(sin(j))*4.,t+j,false,-1.)
		if v.task.phase==v.GRAZE:
			var dot_x:=fposmod(t*46.+j*4.,20.)-10.
			var at:Vector2=p+Vector2(dot_x*side*flow,-4.+sin(2.*t+j)*1.6)
			Ink._dot(c,at,Vector2(3.,1.),Color(WAVE,.83))
			Ink._dot(c,at-Vector2(side*flow*3.,0.),Vector2.ONE,Color(WAVE,.5))


static func _bed(v,d,c:CanvasItem,cam:Vector2,t:float,i:int)->void:
	var p:Vector2=v.point(v.crop(i))
	if not v.visible(d,p):return
	var center:Vector2=(p-cam).round()
	var planted:bool=v.task.net==i
	var tint:=MINT if i==0 else RED
	var floor_at:=center+Vector2(0,10)
	Ink._halo(c,center,tint,22. if planted else 11.)
	for n in 7:
		var x:=n*3-9
		var h:=10.+cos(n*2.7)*4.+(6. if planted else 0.)
		_strand(c,floor_at+Vector2(x,0),h,t+.31*n,i==1,x*.32)
	if not planted:
		_gem(c,center-Vector2(0,11.+sin(t*3.)),tint)
		return
	# A real one-spool enclosure. Its float line rises above both gate
	# posts only when there is an animal inside the pen.
	var closed:bool=v.task.phase>=v.PENNED
	var line:=center+Vector2(0,-11. if closed else -5.)
	for n in range(-16,17,4):
		var at:Vector2=line+Vector2(n,roundf((1.-absf(n)*.0625)*3.))
		for dir:int in [-1,1]:
			var dest:=at+Vector2(dir*7.,11.)
			if absf(float(n)+dir*7.)<=16.:
				c.draw_line(at,dest,Color(CREAM,.32),.64)
		Ink._dot(c,at,Vector2(4.,1.),GOLD)
		if n%8==0:Ink._dot(c,at,Vector2(2,3),tint)
	for s:int in [-1,1]:
		var foot:=floor_at+Vector2(s*16,0)
		var upper:=Vector2(foot.x,line.y)
		c.draw_line(foot,upper,EDGE,4.)
		c.draw_line(foot,upper,BRASS,2.)
		_gem(c,upper,tint)
		Ink._dot(c,foot,Vector2(5,2),KNOT)
		if closed:Ink._spark(c,upper-Vector2(0,5.),tint)


static func _conch(v,c:CanvasItem,p:Vector2,t:float)->void:
	var tucked:bool=v.task.curl or (v.site.variant and v.task.phase==v.GRAZE and v.task.speed!=0.)
	var heading:float=signf(v.task.speed)*v.side() if v.task.speed!=0. else -float(v.side())
	var tint:=MINT if v.task.net==0 else RED
	Ink._halo(c,p,tint if v.task.phase>=v.PENNED else GOLD,18.)
	c.draw_set_transform(p.round(),0.,Vector2(heading,1.))
	if not tucked:
		for n in 11:
			var q:=Vector2(n*2-11,6.+roundf(sin(t*9.+n)*1.1))
			Ink._dot(c,q,Vector2(3,6),EDGE)
			Ink._dot(c,q-Vector2(0,1),Vector2(3,4),KELP)
			Ink._dot(c,q+Vector2(0,1),Vector2(2,2),MINT)
		for j in 2:
			var root:=Vector2(8+j*4,-3)
			var up:=root+Vector2(1.+sin(t*3.+j),-7.+j*3.)
			c.draw_line(up,root,EDGE,3.)
			c.draw_line(up,root,MINT,1.)
			_gem(c,up,GOLD)
		Ink._dot(c,Vector2(10,1),Vector2(10,10),EDGE)
		Ink._dot(c,Vector2(10,1),Vector2(8,8),KELP)
		Ink._dot(c,Vector2(11,0),Vector2(5,6),MINT)
		Ink._dot(c,Vector2(12,-1),Vector2(2,4 if fposmod(t,2.8)<2.63 else 1),EDGE)
		Ink._dot(c,Vector2(12,-2),Vector2.ONE,CREAM)
		for k in 5:
			Ink._dot(c,Vector2(2*k-6,6.),Vector2(1.,1.),CREAM)
		Ink._dot(c,Vector2(10,2),Vector2(2,1),RED)
		Ink._dot(c,Vector2(15,3),Vector2(3,2),CREAM)
	var relative:=Vector2(0,0) if tucked else Vector2(-2,-3.-sin(t*4.)*.65)
	c.draw_set_transform(p+relative*Vector2(heading,1),v.task.pos*.075*v.side() if tucked else .055*sin(t*3.),Vector2(heading,1.))
	c.draw_texture_rect(_shell(),Rect2(-11,-10,22,21),false)
	for dot in [Vector2(-7,-5),Vector2(2,-8),Vector2(7,-2),Vector2(-6,4)]:
		Ink._dot(c,dot,Vector2(1,1),CREAM)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if v.task.phase==v.PENNED:
		Ink._halo(c,p,tint,14.+8.*v.ripple)
		Ink._spark(c,p-Vector2(0,16.+sin(t*4.)),tint)


static func _port(c:CanvasItem,p:Vector2,t:float,empty:bool)->void:
	var color:=GOLD if empty else WAVE
	Ink._halo(c,p,color,19.)
	for s:int in [-1,1]:
		_strand(c,p+Vector2(6*s,9),14.+s,t+s,false,s*2)
		Ink._dot(c,p+Vector2(6*s,5),Vector2(5,9),EDGE)
		Ink._dot(c,p+Vector2(6*s,4),Vector2(3,8),KNOT)
	for j in range(7,2,-1):
		var tint:Color=[EDGE,EDGE,EDGE,EDGE,KNOT,GOLD,BRASS,EDGE][j]
		c.draw_circle(p,j,tint)
	for j in 5:
		var q:=p+Vector2.from_angle(j*TAU/5.+t*.9)*5.
		Ink._dot(c,q,Vector2(1,2),CREAM)
	_gem(c,p,color)


static func paint(v,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not v.task.is_empty():
		_lane(v,d,c,cam,t)
		for i in 2:_bed(v,d,c,cam,t,i)
		var snail:Vector2=v.snail()
		if v.visible(d,snail):
			var p:Vector2=snail-cam
			_conch(v,c,p,t)
			if v.task.phase==v.SURVEY:
				for j in 5:
					var q:=p+Vector2(-8.+4.*j,5.+cos(j*3.)*2)
					Ink._dot(c,q,Vector2(5,6),KNOT)
					Ink._dot(c,q-Vector2(1,2),Vector2(4,2),CREAM)
	if v.visible(d,v.anchor):_port(c,(v.anchor-cam).round(),t,v.task.is_empty())
	if v.active() and v.task.phase==v.CARRY and v.task.net==0 and v.visible(d,v.pool()):
		var berth:Vector2=(v.pool()-cam).round()
		Ink._halo(c,berth,MINT,23.)
		c.draw_arc(berth,10,.18,TAU-.18,24,EDGE,4.)
		c.draw_arc(berth,10,.18,TAU-.18,24,MINT,2.)
		Ink._icon(c,"D031",berth,13.,.14*sin(t*3.))


static func _arrow(c:CanvasItem,p:Vector2,goal:Vector2,col:Color,t:float)->void:
	if p.distance_squared_to(goal)<26.*26.:return
	var dir:=p.direction_to(goal)
	var tip:=p+dir*(23.+sin(t*4.)*1.5)
	for s:int in [-1,1]:
		var tail:=tip-dir*5+dir.orthogonal()*s*3.
		c.draw_line(tip,tail,EDGE,3.5)
		c.draw_line(tip,tail,col,1.6)
	Ink._dot(c,tip-dir*8,Vector2(2,2),col)


static func foreground(v,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if absf(d.actor.y-v.anchor.y)>180. or absf(d.actor.x-v.anchor.x)>325.:return
	var hero:Vector2=d.actor-cam
	var state:Dictionary=v.task
	var tint:=MINT if state.net==0 else RED
	if state.net==-1:
		var first:Vector2=v.point(v.crop(0))
		if absf(first.x-d.actor.x)>20. and v.offset(d.actor)<v.crop(0):_arrow(c,hero,first-cam,MINT,t)
		else:_arrow(c,hero,v.point(v.crop(1))-cam,RED,t)
		return
	if state.phase==v.CARRY:
		var pod:=hero+Vector2(-d.facing*12,-9.+sin(t*5.)*2)
		Ink._halo(c,pod,tint,12.)
		Ink._icon(c,"D031" if not state.net else "D065",pod,13.,sin(t*4.)*.1)
		_arrow(c,hero,(v.pool() if not state.net and absf(v.offset(d.actor))<14. else v.anchor)-cam,tint,t)
		return
	var where:Vector2=v.snail()
	if state.phase==v.SURVEY and v.blocked(d).is_finite():where=v.blocked(d)
	_arrow(c,hero,where-cam,tint,t)
	if state.phase==v.GRAZE and not v.site.variant:
		var target:Vector2=v.point(v.stopping_point())
		if not v.visible(d,target):return
		var fits:bool=absf(v.stopping_point()-v.crop(state.net))<=v.NET_RADIUS
		var q:=target-cam-Vector2(0,18)
		c.draw_circle(q,5.,EDGE)
		c.draw_circle(q,4.,MINT if fits else GOLD,false,1.8)
		if fits:Ink._spark(c,q,CREAM)
		else:Ink._dot(c,q,Vector2(2,2),GOLD)
