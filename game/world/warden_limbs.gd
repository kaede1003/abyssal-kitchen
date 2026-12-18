extends RefCounted
## Secondary anatomy anchored to a guardian's atlas root. The floor under
## each planted foot and the wind-up are sampled from the live encounter.
const INK:=Color("141328")
const CREAM:=Color("ffedbe")
const STEEL:=Color("506080")
const COPPER:=Color("c86942")
const COLD:=Color("58dce6")
const JADE:=Color("3c9385")
const NECTAR:=Color("ffd974")
const PLUM:=Color("775694")
const PINK:=Color("ef8ed2")
const FLESH:=Color("da6959")
const WHITE:=Color("f7f5e8")
const LEGS:={1:2,2:3,3:3,4:2,5:2,8:2,15:3}
const RIBS:={1:"54974e", 2:"3e9bba",3:"ac5932",4:"739d50",5:"70c9e8",8:"9eacd8",15:"6c6b84"}


static func _bar(c:CanvasItem,from:Vector2,to:Vector2,width:float,col:Color)->void:
	var n:Vector2=from.direction_to(to).orthogonal()
	if n.y>0:n=-n
	c.draw_line(from,to,INK,width+2)
	c.draw_line(from,to,col.darkened(.35),width)
	c.draw_line(from+n*width*.18,to+n*width*.18,col,width*.53)
	c.draw_line(from+n*width*.32,from.lerp(to,.63)+n*width*.32,col.lightened(.39),1)


static func _pad(c:CanvasItem,p:Vector2,width:float,col:Color)->void:
	c.draw_circle(p,width+1,INK)
	c.draw_circle(p,width,col.darkened(.23))
	c.draw_circle(p-Vector2(.5,width*.21),width*.68,col)
	c.draw_rect(Rect2(p-Vector2(1,width*.6),Vector2(2,1.5)),CREAM)


static func _limbs(c:CanvasItem,no:int,p:Vector2,ground:float,t:float,q:float,hit:float)->void:
	var width:=6.0 if no in [3,8] else 9.0
	var tone:=Color(RIBS[no])
	var legs:int=LEGS[no]
	# Stance travels against body motion. During the swing the toe is lifted
	# and the knee starts the next step before the foot has reached it.
	for side:int in [-1,1]:
		for i in range(legs-1,-1,-1):
			var a:=t*(4.0 if no!=3 else 7.0)+i*2.04+side*1.56
			var reach:=sin(a)*5.1*(1-q)
			var rise:float=maxf(0.0,cos(a))*6.0*(1-q)+12*q*(1 if i==1 else .2)
			var base:=p+Vector2(side*(16+9*i),12+i)
			var foot_x:float=p.x+side*(14.0+17*i+6*q)+reach
			var toe:=Vector2(foot_x,minf(ground-2,p.y+67)-rise+2*hit)
			var knee:=base.lerp(toe,.43)+Vector2(side*(9+4*i+sin(a)*2),-5-5*hit)
			_bar(c,base,knee,width+1,tone)
			_bar(c,knee,toe,width*.7,tone)
			_pad(c,knee,width*.71,tone)
			if no in [2,15]:_pad(c,knee,width*.33,COPPER)
			if no in [3,5,15]:
				_bar(c,toe+Vector2.UP*3,toe+Vector2(side*5,0),3.5,CREAM)
			else:
				for n in 3:
					var tip:=toe+Vector2(side*(n*3-2),-n*1.1)
					_pad(c,tip,width*(.28 if no==8 else .36),tone)


static func _strand(c:CanvasItem,root:Vector2,dir:Vector2,t:float,q:float,shade:Color,count:int)->void:
	var prev:=root
	for i in count:
		var u:=(i+1.0)/count
		var tangent:=dir.rotated(sin(t*3.7-u*3.0)*(.27+.44*u)+u*q*.29)
		var dest:=prev+tangent*(1.0+u*.19)
		_bar(c,prev,dest,lerpf(6,1.4,u),shade)
		if i%2==0:_pad(c,dest,lerpf(2.7,1.2,u),shade.lightened(.18))
		prev=dest
	_pad(c,prev,2.05,shade.lightened(.29))


static func _astral(c:CanvasItem,center:Vector2,t:float,q:float,hit:float,ground:float)->void:
	# Six independently jointed watch-legs hold the eye open. Their folded
	# claws and smaller sickles enclose the inner lens before the release.
	for i in 6:
		var angle:=i*TAU/6.0+t*.36+.13*sin(t*1.7)
		var u:=Vector2.from_angle(angle)
		var n:=u.orthogonal()
		var wave:=sin(4.1*t-i*1.13)
		var base:=center+u*27
		var elbow:=center+u*(56+5*wave-7*q)+n*14
		var wrist:=center+u*(77+7*hit)+n*(5+wave*6)
		var end:=center+u*(62+15*hit-20*q)+n*(-16+wave*7)
		elbow.y=minf(elbow.y,ground-9)
		wrist.y=minf(wrist.y,ground-6)
		end.y=minf(end.y,ground-8)
		var flank:=wrist.lerp(elbow,.54)+n*9
		c.draw_colored_polygon(PackedVector2Array([wrist,flank,elbow]),PLUM)
		c.draw_line(wrist,flank,NECTAR,1)
		c.draw_line(flank,elbow,INK,1.5)
		_bar(c,base,elbow,8,PLUM)
		_bar(c,elbow,wrist,5,COPPER)
		_pad(c,elbow,5.1,NECTAR)
		_pad(c,elbow,2.5,COLD if i%2 else PINK)
		_bar(c,wrist,end,3,NECTAR)
		_pad(c,wrist,3.4,PLUM)
		c.draw_line(end,end+n*(-7),INK,3)
		c.draw_line(end,end+n*(-7),CREAM,1.1)
	for side:int in [-1,1]:
		for i in 4:
			var theta:=sin(t*3.6-i*.36)*.34-q*.22
			var origin:=center+Vector2(side*32,-26+i*6)
			var upper:=origin+Vector2(side*34,-33+i*7).rotated(theta*side)
			var tip:=upper+Vector2(side*(17-2*i),-18+i*7).rotated(side*(theta+.5*sin(t*4-i*.43)))
			var apex:=upper+Vector2(-5*side,11)
			var feather:=PackedVector2Array([origin,upper,tip,apex])
			c.draw_colored_polygon(PackedVector2Array([origin,upper,apex]),Color("3d3c67"))
			c.draw_colored_polygon(PackedVector2Array([apex,upper,tip]),Color("ac6793") if i%2 else Color("6e5093"))
			c.draw_polyline(feather,INK,2.7)
			c.draw_polyline(feather,NECTAR if not i else PINK,1)
			_pad(c,upper,3.4,PLUM if i%2 else COLD)


static func back(c:CanvasItem,no:int,p:Vector2,ground:float,t:float,q:float,hit:float,spin:float)->void:
	if no in LEGS and absf(spin)<.06:_limbs(c,no,p,ground,t,q,hit)
	match no:
		6:
			for i in 4:
				_strand(c,p+Vector2(18+i*7,13),Vector2(6,4).rotated(.2-.22*i),t+i*.8,q,JADE,6)
		7:
			for i in 6:
				var base:=p+Vector2((i-2.5)*14,12)
				_strand(c,base,Vector2(1.0*(i-2.5),5),t+i*.64,q,PLUM if i%2 else PINK,9)
		9:
			for i:int in [-1,1]:
				var root:=p+Vector2(i*18,10)
				_strand(c,root,Vector2(i*5,4),t+i*4.1,q,STEEL,7)
		11:
			for i in 3:
				_strand(c,p+Vector2(-30,-12+9*i),Vector2(-6,-3+i*3),t+i*.43,q,PLUM,7)
		12:
			var hand:=p+Vector2(34,7)
			var pole:=Vector2.from_angle(-1.24+.42*sin(3*t)-q*.3)
			_bar(c,hand-pole*43,hand+pole*53,5,COPPER)
			_pad(c,hand+pole*56,5.5,JADE)
		13:
			for i:int in [-1,1]:
				for feather in 4:
					var root:=p+Vector2(i*30,-3)
					var phi:=.39*sin(t*7-feather*.2)-q*.3-feather*.22
					var point:=root+Vector2(i*(42-3*feather),-4).rotated(i*phi)
					_bar(c,root,point,7,STEEL)
					_bar(c,point,point+Vector2(i*12,-5),2,COLD if feather%2 else COPPER)
		16:_astral(c,p,t,q,hit,ground)


static func front(c:CanvasItem,no:int,root:Transform2D,t:float,q:float,hit:float)->void:
	c.draw_set_transform_matrix(root)
	if no==1:
		# The branchial sacs inflate before the tongue strikes.
		for side:int in [-1,1]:
			var cheek:=Vector2(42*side,19)
			_pad(c,cheek,6+q*5+1.9*cos(t*4),JADE)
			var eye:=Vector2(25*side,-5)
			if fposmod(t+side*.04,4.2)<.13:
				c.draw_line(eye-Vector2(9,0),eye+Vector2(9,0),INK,3)
	elif no==7:
		for i in 6:
			var p:=Vector2((i-2.5)*14,-12-7*cos((i-2.5)*.58))
			_pad(c,p,1.35+1.1*(1+sin(t*5-i)),PINK if i%2 else COLD)
	elif no==16:
		var blink:=smoothstep(.5,.96,cos(t*2.1))*(1-q)
		var iris:=Vector2(sin(t*2.3)*3.2,cos(t*1.5)*2)
		c.draw_circle(iris,6,INK)
		c.draw_rect(Rect2(iris-Vector2(1.7,5),Vector2(3.4,10)),PINK)
		c.draw_rect(Rect2(iris-Vector2(1,4),Vector2(2,3)),WHITE)
		for side:int in [-1,1]:
			var lid:=PackedVector2Array([Vector2(-16,0),Vector2(-10,side*7),Vector2(0,side*10),Vector2(10,side*7),Vector2(16,0)])
			for i in range(1,4):lid[i].y*=1.0-.89*blink
			c.draw_polyline(lid,INK,3.4)
			c.draw_polyline(lid,NECTAR,1.8)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
