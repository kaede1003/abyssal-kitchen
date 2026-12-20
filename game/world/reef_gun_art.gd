extends RefCounted
## Short-lived trails only. Hull, muzzle and target positions come straight
## from the hit resolver. Neither drawing nor time of day changes targeting.
const GLOW:=[Color("55ffba"),Color("ff8966"),Color("b597ff"),Color("52d8ff"),
	Color("64ffd6"),Color("16d6ff"),Color("c68aff"),Color("ff7559")]
const LIGHT:=[Color("fff49c"),Color("ffdb66"),Color("67ffff"),Color("b7ffec"),
	Color("d1adff"),Color("96ffab"),Color("ffed89"),Color("6decec")]
const INK:=Color("14213b")
static var _halo:GradientTexture2D


static func _shine(c:CanvasItem,p:Vector2,col:Color,r:float)->void:
	if not _halo:
		_halo=GradientTexture2D.new()
		var g:=Gradient.new()
		g.offsets=PackedFloat32Array([0.,.21,.57,1.])
		g.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.68),Color(1,1,1,.18),Color(1,1,1,0)])
		_halo.gradient=g
		_halo.fill=GradientTexture2D.FILL_RADIAL
		_halo.fill_from=Vector2(.5,.5)
		_halo.fill_to=Vector2(1.,.5)
	c.draw_texture_rect(_halo,Rect2(p-Vector2.ONE*r,Vector2.ONE*2.*r),false,col)


static func _spark(c:CanvasItem,p:Vector2,r:int,color:Color)->void:
	c.draw_rect(Rect2(p.round()-Vector2(r,0),Vector2(2*r+1,1)),color)
	c.draw_rect(Rect2(p.round()-Vector2(0,r),Vector2(1,2*r+1)),color)
	c.draw_rect(Rect2(p.round(),Vector2.ONE),Color(Color.WHITE,color.a))


static func _leaf(c:CanvasItem,p:Vector2,d:Vector2,col:Color,light:Color)->void:
	var axis:=d.normalized()
	var left:=axis.orthogonal()
	var shape:=PackedVector2Array([p-axis*2.,p+left*2.4+axis,p+axis*6.,p-left*2.4+axis])
	c.draw_colored_polygon(shape,col)
	c.draw_line(p,p+axis*4.,light,1.2)


static func _fronds(c:CanvasItem,p:Vector2,r:float,t:float,col:Color,light:Color)->void:
	for j in 3:
		var turn:=t*1.4+TAU*j/3
		var stem:=PackedVector2Array()
		for k in 13:
			var u:=k/12.
			var v:=Vector2.from_angle(turn+u*1.62)
			var q:=p+v*r*(.64+.47*u)
			stem.append(q)
			if k==7:_leaf(c,q,v,col,light)
			if k==12:_leaf(c,q,v.rotated(1.4),light,col)
		c.draw_polyline(stem,Color(INK,col.a*.76),3.)
		c.draw_polyline(stem,col,1.45)


static func _surge(c:CanvasItem,p:Vector2,r:float,t:float,col:Color,light:Color)->void:
	for j in 4:
		var start:=t*.6+j*TAU*.25
		var end:=start+.48+sin(t*4.+j)*.1
		c.draw_arc(p,r,start,end,12,col,2.)
		c.draw_arc(p,r-2.,start+.10,end+.22,12,light,1.)
		var dot:=p+Vector2.from_angle(end+.36)*r
		c.draw_circle(dot,1.5,light)
		_spark(c,dot+Vector2.from_angle(start)*3.,1,col)


static func _tip(c:CanvasItem,p:Vector2,axis:Vector2,col:Color,light:Color)->void:
	var v:=axis.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([p-axis*11+v*4,p,p-axis*11-v*4,p-axis*7]),col)
	c.draw_colored_polygon(PackedVector2Array([p-axis*7+v*1.5,p,p-axis*8-v]),light)
	c.draw_line(p-axis*6,p,Color(Color.WHITE,col.a),.9)


static func _strand(c:CanvasItem,a:Vector2,b:Vector2,t:float,col:Color,light:Color)->void:
	var axis:=a.direction_to(b)
	for sign_ in [-1.,1.]:
		var path:=PackedVector2Array()
		for j in 17:
			var u:=j/16.
			var offset:float=sin(PI*u)*sin(u*TAU*1.6-t*8)*5.*sign_
			path.append(a.lerp(b,u)+axis.orthogonal()*offset)
		c.draw_polyline(path,col if sign_>0 else light,1.1)
		_leaf(c,path[8],axis.orthogonal()*sign_,light,col)


static func _streak(c:CanvasItem,a:Vector2,b:Vector2,t:float,i:int,col:Color,light:Color)->void:
	var axis:=a.direction_to(b)
	var span:=a.distance_to(b)
	c.draw_line(a,b,Color(col,col.a*.2),6.)
	c.draw_line(a,b,Color(INK,col.a*.72),3.5)
	c.draw_line(a,b,col,2.2)
	c.draw_line(a,b,Color(Color.WHITE,col.a),.8)
	if i==4:
		_strand(c,a,b,t,col,light)
	elif i in [1,6,7]:
		var tip:=a.lerp(b,.46+.54*minf(1.,t*2.9))
		_tip(c,tip,axis,light,col)
		for k in 2:
			var q:=tip-axis*(9.+6*k)
			var v:=axis.orthogonal()*(3. if k==0 else -3.)
			c.draw_line(q+v,q+v-axis*minf(span*.18,7.),light,1.)
	else:
		for j in 3:
			var q:=a.lerp(b,fposmod(t*1.45+j/3.,1.))
			c.draw_circle(q,1.7,light)
			c.draw_circle(q,1.,Color(Color.WHITE,col.a))
	_shine(c,b,Color(col,.54*col.a),17.)
	if i==4 or i==5:_fronds(c,b,9.,t,col,light)
	elif i==3 or i==7:_surge(c,b,6.+t*13.,t,col,light)
	_spark(c,b,3,light)


static func paint(c:CanvasItem,cam:Vector2,e:Dictionary,phase:float)->void:
	var i:int=e.mode
	var p:Vector2=e.p-cam
	var t:=phase if Game.settings.motion else .3
	var alpha:=1.-smoothstep(.38,1.,phase)
	var col:=Color(GLOW[i],alpha)
	var light:=Color(LIGHT[i],alpha)
	_shine(c,p,Color(col,alpha*.38),32.)
	if i in [0,4,5]:_fronds(c,p,12.+sin(PI*t)*4.,t,col,light)
	if i in [3,5,7]:
		var span:=minf(1.,t*1.95)
		_surge(c,p,10.+(27. if i==5 else 18.)*span,t,col,light)
		if i==5:_surge(c,p,8.+14.*span,t+.6,light,col)
	if i in [2,4,6]:
		# Mirror chips straddle the incoming ray. They never announce a
		# secondary hit unless a real flight segment was recorded.
		for side in [-1.,1.]:
			var v:Vector2=e.axis.orthogonal()*side
			var at:=p+v*(13.+5.*t)
			_leaf(c,at,v.rotated(.32),light,col)
			_spark(c,at+v*7.,2,col)
	if i in [1,7]:
		for side in [-1.,1.]:
			var v:Vector2=e.axis.rotated(.9*side)
			_tip(c,p+v*(11.+10.*t),v,col,light)
	for j in range(0,e.lines.size(),2):
		_streak(c,e.lines[j]-cam,e.lines[j+1]-cam,t,i,col,light)
	for j in 9:
		var v:=Vector2.from_angle(i*.87+j*2.405)
		var at:=p+v*(9.+(16.+5.*(j%4))*t)-Vector2(0,t*t*10.)
		if j%3==0:_spark(c,at,1 if j else 2,light)
		else:c.draw_arc(at,1.+.45*(j%3),.05,4.9,7,col,1.)
