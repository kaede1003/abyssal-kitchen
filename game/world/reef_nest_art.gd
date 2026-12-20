extends RefCounted
## A geode folded around five hanging cocoons. Each vacancy corresponds to
## a real kill, including the ones the diver made on an earlier survey.
const Ink=preload("res://game/world/depth_event_art.gd")
const DARK:=Color("171431")
const SLATE:=Color("303560")
const BLUE:=Color("4851a0")
const ICE:=Color("83c9ff")
const PEARL:=Color("ffe6a2")
const LILAC:=Color("cb96ff")
const GREEN:=Color("93ffd8")


static func _line(c:CanvasItem,a:Vector2,b:Vector2,col:Color,w:=1.)->void:
	c.draw_line(a.round(),b.round(),col,w)


static func _gem(c:CanvasItem,p:Vector2,v:Vector2,r:float,col:Color)->void:
	var u:=v.orthogonal().normalized()*r
	var tip:=p+v
	var half:=p+v*.51
	c.draw_colored_polygon(PackedVector2Array([p,half+u,tip,half-u]),DARK)
	c.draw_colored_polygon(PackedVector2Array([p+v*.12,half+u*.76,tip-v*.11,half-u*.75]),BLUE)
	c.draw_colored_polygon(PackedVector2Array([p+v*.2,half-u*.72,tip-v*.11,half]),col)
	_line(c,half,tip-v*.12,Color("fff5eb"))


static func paint(nest,c:CanvasItem,cam:Vector2,t:float)->void:
	var p:Vector2=(nest.roost()-cam).round()
	var clear:int=nest._cleared()
	var active:bool=not nest.task.is_empty()
	var cut:float=nest.task.get("cut",0.)
	var alive:=clear!=31
	var tone:=LILAC if alive else GREEN
	Ink._halo(c,p,tone,33.)
	c.draw_circle(p,14.,DARK)
	c.draw_circle(p,12.,SLATE)
	for i in 12:
		var v:=Vector2.from_angle((i+.4)*TAU/12.)
		var length:=6.+float((i*17)%8)
		_gem(c,p+v*10.,v*length,3.8,ICE if i%2 else BLUE)
	for side:int in [-1,1]:
		var top:=p+Vector2(8*side,-13)
		for j in 3:
			var end:=p+Vector2((17+j)*side,-20+j*4)
			_line(c,top,end,DARK,3.)
			_line(c,top,end,BLUE)
			Ink._dot(c,end,Vector2(2,2),ICE)
		for j in 4:
			var at:=p+Vector2(side*(4+j*2),-5+j*3)
			_gem(c,at,Vector2(side*(14-j*2),-8+j),3.,tone)
		var string:=p+Vector2(side*6.,-7.)
		_line(c,string,p+Vector2(0,-15.-7.*(1.-cut)),Color(tone,1.-cut))
	for i in 5:
		var q:=p+Vector2(6*(i-2),12.-absf(i-2.)*2.)
		_line(c,p+Vector2(5*(i-2),3),q,DARK,2.)
		_gem(c,q,Vector2(0,7.+(i%2)*3.),3.5,SLATE if clear&(1<<i) else PEARL)
		if not (clear&(1<<i)):Ink._spark(c,q+Vector2(0,3),PEARL)
	var core:=p+Vector2(0,roundf(sin(t*3.)))
	if cut<1.:
		_gem(c,core+Vector2(0,8),Vector2(0,-18),6.,tone)
		Ink._spark(c,core,Color.WHITE)
		if active and not alive:
			for side:int in [-1,1]:_line(c,p+Vector2(side*4,-19),p-Vector2(0,23),PEARL,2.)
			c.draw_arc(p,10.,-PI*.5,-PI*.5+maxf(.02,cut)*TAU,23,GREEN,1.5)
	elif not nest.task.get("returning",false):
		Ink._halo(c,core,PEARL,18.)
		for side:int in [-1,1]:
			_gem(c,core,Vector2(9*side,-4.+sin(t*6.)*3),5.,PEARL)
		Ink._spark(c,core,Color.WHITE)


static func pod(c:CanvasItem,p:Vector2,v:Vector2,t:float)->void:
	Ink._halo(c,p,PEARL,26.)
	for k in [-1,1]:
		_gem(c,p+Vector2(0,k*4),v*12.+Vector2(0,k*5),5.,LILAC)
		_line(c,p-v*9.,p-v*14.+Vector2(0,k*4),PEARL,2.)
	_gem(c,p+Vector2(0,11),Vector2(0,-22),9.,PEARL)
	Ink._spark(c,p,Color.WHITE)
	for j in 8:
		var f:=fposmod(j/8.+t*.56,1.)
		Ink._dot(c,p+Vector2(3.*sin(f*18.),70.*(1.-f)),Vector2(2,2),Color(PEARL,sin(f*PI)))
