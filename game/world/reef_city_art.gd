extends RefCounted
## Brass ribs and broken glazed tiles are cut into the local stone. Teal
## roofs belong to the spirit quarter, amber roofs to the royal quarter.
const Ink=preload("res://game/world/depth_event_art.gd")
const Signs=preload("res://game/world/abyss_trials_art.gd")
const NIGHT:=Color("11142a")
const BLUE:=Color("1c3151")
const SLATE:=Color("345579")
const SEA:=Color("23717c")
const JADE:=Color("53bca1")
const MINT:=Color("88fee0")
const WINE:=Color("5f344a")
const CLAY:=Color("a45347")
const RUST:=Color("b96c4b")
const GOLD:=Color("ffce76")
const MOSS:=Color("759855")
const WHITE:=Color("fff4ce")
const PLUM:=Color("c1a0ff")


static func _box(c:CanvasItem,p:Vector2,x:int,y:int,w:int,h:int,tint:Color)->void:
	c.draw_rect(Rect2(p+Vector2(x,y),Vector2(w,h)),tint)


static func _jewel(c:CanvasItem,p:Vector2,hue:Color,r:=2.2)->void:
	c.draw_circle(p,r+1.,NIGHT)
	c.draw_circle(p,r,hue.darkened(.46))
	c.draw_circle(p+Vector2(-.2,-.5),r*.7,hue)
	Ink._dot(c,p-Vector2.ONE*r*.27,Vector2(1,1),WHITE)


static func _chain(c:CanvasItem,a:Vector2,b:Vector2)->void:
	c.draw_line(a,b,NIGHT,2.6)
	c.draw_line(a,b,RUST,.89)
	var n:=ceili(a.distance_to(b)/4.)
	for k in n:
		var p:=a.lerp(b,float(k)/n)
		Ink._dot(c,p,Vector2(2,1),GOLD)


static func _glyph(c:CanvasItem,p:Vector2,i:int,hue:Color,t:float)->void:
	c.draw_circle(p,6.3,NIGHT)
	c.draw_arc(p,5.5,0.,TAU,20,RUST,.8)
	match i:
		0:
			for n in 8:
				var a:=Vector2.from_angle(n*PI*.25+t*.36)
				Ink._dot(c,p+a*4.,Vector2.ONE,hue)
			_jewel(c,p,hue,2.6)
		1:
			c.draw_circle(p,4.,hue)
			c.draw_circle(p+Vector2(1.4,-.9),3.45,NIGHT)
			Ink._dot(c,p+Vector2(2,-1),Vector2.ONE,WHITE)
		_:
			for n in 4:
				var ray:=Vector2.from_angle(n*PI*.5)
				c.draw_line(p,p+ray*4.,hue,1.25)
			Ink._dot(c,p,Vector2(3,3),hue)
			Ink._dot(c,p,Vector2.ONE,WHITE)


static func _runner(c:CanvasItem,p:Vector2,i:int,k:int,t:float,raised:bool)->void:
	var shine:=MINT if i==0 else GOLD
	var tile:=SEA if i==0 else WINE
	var bright:=JADE if i==0 else RUST
	_box(c,p,-10,10,20,5,NIGHT)
	_box(c,p,-10,10,20,1,bright)
	_box(c,p,-10,11,20,1,tile)
	_box(c,p,-9,13,18,1,tile)
	var n:=posmod(k*5+i,4)
	_box(c,p,-6+n,10,6+n,1,shine)
	if raised:_box(c,p,((int(t*26)%11)-6)*(1 if i else -1),11,3,1,WHITE)
	for side:int in [-1,1]:
		_box(c,p,side*8-1,11,2,3,BLUE)
		_box(c,p,side*8-1,11,2,1,SLATE)
	if k%3==1:
		for j in 4:
			_box(c,p,j*2-4,15,2,4-absi(j-2),tile)
		_jewel(c,p+Vector2(0,16),bright,1.55)


static func _bud(c:CanvasItem,p:Vector2,t:float,hue:Color)->void:
	for j in 4:
		var root:=p+Vector2(j*2-3,0)
		var mid:=root+Vector2((j-1)*1.4,-5+sin(2*j+t))
		var tip:=mid+Vector2(2.6*sin(2*t+j),-4.-j%3)
		c.draw_line(root,mid,SEA,1.5)
		c.draw_line(mid,tip,JADE,1.)
		Ink._dot(c,mid+Vector2(-2,0),Vector2(4,2),MOSS)
		Ink._dot(c,tip,Vector2(2,3),hue)
		Ink._dot(c,tip-Vector2(0,1),Vector2.ONE,WHITE)


static func _roof(c:CanvasItem,p:Vector2,i:int,wide:int,t:float)->void:
	var tile:=SEA if not i else WINE
	var front:=JADE if not i else CLAY
	var light:=MINT if not i else GOLD
	_box(c,p,-wide-2,-3,2*wide+4,6,NIGHT)
	_box(c,p,-wide-1,-2,2*wide+2,3,tile)
	_box(c,p,-wide,0,2*wide,1,GOLD)
	_box(c,p,-wide+2,2,2*wide-4,1,RUST)
	for side:int in [-1,1]:
		for n in range(0,wide,2):
			var x:=side*(n+1)
			var y:=minf(0.,sin(PI*float(n)/wide)*3.-1.)
			var level:=roundi(y-3.-3.*(1.-float(n)/wide))
			_box(c,p,x-1,level,2,-level-1,tile)
			_box(c,p,x-1,level,2,1,front)
			if n%4==0:_box(c,p,x,level+1,1,2,front)
			if n%6==2:_box(c,p,x-1,1,2,3,RUST)
		var lip:=p+Vector2(side*wide,-2)
		c.draw_line(lip,lip+Vector2(side*3,-3),NIGHT,3.)
		c.draw_line(lip,lip+Vector2(side*3,-3),GOLD,1.)
		if wide>=15:
			var lamp:=lip+Vector2(sin(1.7*t+side),9.)
			_chain(c,lip,lamp)
			_jewel(c,lamp,light,2.2)
			Ink._halo(c,lamp,light,7.)
	_jewel(c,p+Vector2(0,-6),light,2.4)


static func _arch(c:CanvasItem,p:Vector2,i:int,w:int,h:int,live:bool,t:float)->void:
	var col:=MINT if not i else GOLD
	var tile:=SEA if not i else WINE
	var edge:=JADE if not i else CLAY
	var top:=p-Vector2(0,h)
	_box(c,p,-w,-h,w*2,h+9,NIGHT)
	_box(c,p,2-w,1-h,2*w-4,h+7,BLUE if not i else WINE.darkened(.35))
	_box(c,p,3-w,1-h,2*w-6,5,tile)
	for x in range(-w+4,w-3,3):
		_box(c,p,x,3-h,1,h+2,Color(edge,.24))
	var curve:=p+Vector2(0,3)
	c.draw_arc(curve,w-4,PI,TAU,20,NIGHT,3.)
	c.draw_arc(curve,w-4,PI,TAU,20,edge,1.)
	for side:int in [-1,1]:
		var x:=side*(w-1)
		_box(c,p,x-3,-h,6,h+9,NIGHT)
		_box(c,p,x-2,-h,4,h+8,tile)
		_box(c,p,x-1,-h,1,h+8,edge)
		_box(c,p,x-1,3-h,1,4,col)
		for y in [4-h,4]:
			_box(c,p,x-3,y,6,3,RUST)
			_box(c,p,x-3,y,6,1,GOLD)
		if live:_jewel(c,p+Vector2(x,1),col,1.4)
	for j in 2:
		var hw:=w+j*3
		_box(c,p,-hw,6+j*2,2*hw,2,NIGHT)
		_box(c,p,1-hw,6+j*2,2*hw-2,1,edge if j else GOLD)
	_roof(c,top,i,w+2,t)
	if live:Ink._halo(c,p,col,21.+sin(t*3.))


static func _scale(c:CanvasItem,p:Vector2,t:float,balanced:bool)->void:
	var incline:=0. if balanced else 4.
	Ink._halo(c,p,MINT if balanced else PLUM,19.)
	for j in range(3):
		_box(c,p,-8+j*2,7-j*2,16-j*4,3,NIGHT)
		_box(c,p,-7+j*2,8-j*2,14-j*4,1,RUST)
	_box(c,p,-2,-12,4,16,NIGHT)
	_box(c,p,-1,-10,2,15,GOLD)
	var fulcrum:=p-Vector2(0,10)
	var v:=Vector2(16.,incline+.9*sin(2.*t))
	c.draw_line(fulcrum-v,fulcrum+v,NIGHT,4.)
	c.draw_line(fulcrum-v,fulcrum+v,GOLD,1.7)
	for side:int in [-1,1]:
		var top:=fulcrum+v*side
		var cup:=top+Vector2.DOWN*9.
		_chain(c,top,cup+Vector2(-4,0))
		_chain(c,top,cup+Vector2(4,0))
		c.draw_arc(cup,4.,0.,PI,8,RUST,2.1)
		if side==1 or balanced:_jewel(c,cup,GOLD if side==1 else MINT,2.3)
	_glyph(c,fulcrum,2,MINT if balanced else PLUM,t)


static func _prize(c:CanvasItem,p:Vector2,i:int,t:float)->void:
	if i:
		Ink._halo(c,p,GOLD,13.)
		for j in range(3):
			var hw:=8-j*2
			_box(c,p,-hw,3-j*3,hw*2,3,WINE)
			_box(c,p,-hw,2-j*3,hw*2,1,RUST)
			_box(c,p,1-hw,1-j*3,hw*2-2,1,GOLD)
		for x:int in [-5,0,5]:
			var top:=p+Vector2(x,-7+absi(x)/2)
			c.draw_line(p,top,RUST,2.)
			_jewel(c,top,GOLD,1.75)
		_jewel(c,p,PLUM,2.5)
	else:
		p-=Vector2(0,sin(t*2.6)*1.5)
		Ink._halo(c,p,MINT,16.)
		for j in 6:
			var x:=sin(t*3.+j*.82)*2.8
			Ink._dot(c,p+Vector2(x,2+j),Vector2(6-j,2),SEA if j%2 else MINT)
		for s:int in [-1,1]:
			var a:=p+Vector2(s*8,-6+sin(t*4.))
			c.draw_line(a,p,MINT,2.)
			Ink._dot(c,a,Vector2(3,3),WHITE)
		c.draw_circle(p,6.,SEA)
		c.draw_circle(p-Vector2(0,1),5.,MINT)
		_box(c,p,-4,-2,8,4,BLUE)
		for x:int in [-2,2]:_box(c,p,x,-1,1,2,WHITE)


static func _gate(m,c:CanvasItem,p:Vector2,i:int,t:float,h:int)->void:
	var empty:bool=m.workshop(i)<0
	_arch(c,p,i,11,h,m.task.gate==i,t)
	if empty:
		if m.task.weight==0:
			_chain(c,p-Vector2(0,h),p)
			Ink._icon(c,"O021",p,15.)
		return
	if i==0:
		_bud(c,p+Vector2(0,7),t,MINT if m.site.kelp==0 else Color("ff8256"))
		if m.site.kelp==1:
			for j in 4:
				var q:=p+Vector2(j*3-5,4-2*j)
				c.draw_line(q,q-Vector2(3,5),GOLD,2.)
	else:
		if m.site.kiln==0:
			c.draw_circle(p,7.,NIGHT)
			_jewel(c,p,MINT,5.7)
			c.draw_line(p+Vector2(-3,3),p+Vector2(3,-3),WHITE,1.)
		else:
			_chain(c,p-Vector2(0,h),p)
			_box(c,p,-5,-4,10,10,WINE)
			_box(c,p,-4,-5,8,9,RUST)
			_box(c,p,-2,-4,2,8,GOLD)
			_box(c,p,-6,3,12,2,GOLD)
			_jewel(c,p+Vector2(0,6),GOLD,1.65)


static func _lintel(m,d,p:Vector2)->int:
	return 19 if m.visible(d,p+Vector2.UP*20) else 8


static func _city(m,d,c:CanvasItem,cam:Vector2,t:float,i:int)->void:
	var dir:=2*i-1
	var tint:=MINT if i==0 else GOLD
	var row:Vector2=m.axis(i) if m.charged() else m.anchor
	var n:int=m.task.span[i] if m.charged() else m.task.entrance[i]
	# The balance-house floor is still solid when the archive opens.
	# Keep it visible even if the two galleries use different decks.
	if m.charged():
		for j in range(1,m.task.entrance[i]+1):
			var base:Vector2=m.anchor+Vector2(dir*j*20,0)
			if m.visible(d,base):
				_runner(c,(base-cam).round(),i,j,t,false)
				if j==m.task.entrance[i]:
					_box(c,base-cam,-6,5,12,5,NIGHT)
					_box(c,base-cam,-5,6,10,2,SEA if not i else CLAY)
					_jewel(c,base-cam+Vector2(0,4),tint,1.6)
	for k in range(1,n+1):
		var world:=row+Vector2(dir*k*20,0)
		var p:Vector2=(world-cam).round()
		if not Ink.WINDOW.has_point(p) or not m.visible(d,world,true):continue
		if not m.visible(d,world):
			# Tesserae embedded in stone. The arch underneath stays hidden.
			for j in 4:
				var pos:=p+Vector2(4*j-6,posmod(j+k,3)-1)
				Ink._dot(c,pos,Vector2(3,3),SEA if i==0 else CLAY)
				Ink._dot(c,pos,Vector2(2,1),tint)
				if sin(t*3.+j+k)>.96:Ink._spark(c,pos,tint)
			continue
		_runner(c,p,i,k,t,m.charged())
		if k==n:
			var h:=_lintel(m,d,world)
			if not m.charged():
				_gate(m,c,p,i,t,h)
				continue
			_arch(c,p,i,17,h,m.known(i),t)
			for s:int in [-1,1]:
				var q:=p+Vector2(10*s,0)
				_box(c,q,-2,-5,4,10,SLATE if not i else CLAY)
				_jewel(c,q,tint,1.45)
				if not i:_bud(c,p+Vector2(s*19,8),t,MINT)
			if not m.known(i):Ink._icon(c,"O002",p,15.)
			else:_glyph(c,p,m.task.signs[i],tint,t)
		elif m.charged():
			for j in 3:
				if world!=m.shrine(i,j):continue
				_arch(c,p,i,10,_lintel(m,d,world),m.known(i),t)
				if j==m.task.signs[i] and m.breached(i):
					if m.task.cargo!=i:_prize(c,p,i,t)
				else:_glyph(c,p,j,tint if m.known(i) else SLATE,t)
				break
			if k%5==2 and k<n-1:
				_bud(c,p+Vector2(0,9),t,tint)


static func paint(m,d,c:CanvasItem,cam:Vector2,t:float)->void:
	for i in 2:
		_city(m,d,c,cam,t,i)
		if not m.charged():continue
		var dy:=signi(m.task.layer[i])
		for k in range(1,absi(m.task.layer[i])+1):
			var world:Vector2=m.anchor+Vector2(0,k*20*dy)
			if not m.visible(d,world):continue
			var p:Vector2=(world-cam).round()
			var x:=i*2-1
			var tint:=GOLD if i else MINT
			_chain(c,p+Vector2(x*9,-10),p+Vector2(x*9,10))
			if k==absi(m.task.layer[i]):
				_runner(c,p,i,0,t,false)
				_jewel(c,p+Vector2(x*10,0),tint)
			else:Ink._dot(c,p+Vector2(x*9,dy*(int(t*23.)%20-10)),Vector2(2,3),tint)
	if m.visible(d,m.anchor):
		var base:Vector2=(m.anchor-cam).round()
		_runner(c,base,0,0,t,false)
		_scale(c,base,t,m.charged())


static func foreground(m,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var at:Vector2=(d.actor-cam).round()
	if m.task.cargo>=0:
		var glow:Color=MINT if m.task.cargo==0 else GOLD
		var companion:Vector2=at+Vector2(-d.facing*17,-12+sin(t*3.2)*2.)
		c.draw_dashed_line(at,companion,Color(glow,.64),.8,2.)
		_prize(c,companion,m.task.cargo,t)
	elif m.task.weight==1:
		_chain(c,at,at+Vector2(-d.facing*18,8))
		Ink._icon(c,"O021",at+Vector2(-d.facing*18,8),14.)
	if m.flash>0 and m.visible(d,m.flared):Signs._rim(c,m.flared-cam,t*3.,GOLD,20.-m.flash*15.)
	for i in 2:
		var tint:=MINT if not i else GOLD
		if not m.charged():
			var key:Vector2=m.keyhole(i)
			if not m.visible(d,key):continue
			var needs:bool=(m.workshop(i)<0 and m.task.weight==0) or (m.task.gate==-1 and m.workshop(i)>=0)
			if needs:
				Ink._spark(c,key-cam-Vector2(0,19+1.45*sin(t*3.)),PLUM if m.workshop(i)<0 else tint)
				if m.task.press>0 and m.near(d,key,30.):c.draw_arc(key-cam,12.,-.5*PI,-.5*PI+TAU*m.task.press,21,GOLD,1.4)
			continue
		if m.task.cargo==i:continue
		if m.near(d,m.anchor,36.):
			var launch:Vector2=m.anchor-cam+Vector2((2*i-1)*18,0)
			var lift:=Vector2.UP if m.task.layer[i]<0 else Vector2.DOWN
			Signs._arrow(c,launch+lift*(17.+sin(t*4.)),lift,tint)
		var hall:Vector2=m.mural(i)
		if not m.known(i):
			if m.visible(d,hall):Ink._spark(c,hall-cam-Vector2(0,21+sin(t*4.)),tint)
			continue
		var vault:Vector2=m.true_vault(i)
		var row:Vector2=m.axis(i)
		if (d.actor.x-row.x)*(2*i-1)>5 and absf(d.actor.y-row.y)<26:
			var mark:=at-Vector2(0,25)
			_glyph(c,mark,m.task.signs[i],tint,t)
			Signs._rim(c,mark,t,tint,8.)
		if m.near(d,vault,32.):
			var pos:Vector2=vault-cam
			if m.breached(i):Signs._rim(c,pos,t,tint,11.)
			else:
				var aim:=Vector2.DOWN if m.site.variant else Vector2.UP
				Signs._arrow(c,pos+aim*(17.+sin(t*4.)),aim,tint)
				if m.task.press>0:c.draw_arc(pos,12.,-.5*PI,-.5*PI+TAU*m.task.press,21,WHITE,1.4)
