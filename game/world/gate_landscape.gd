extends "res://game/world/gate_etching.gd"
## Each habitat has its own horizon, landmark and history. The right side
## of the painting is the stage left empty by the guardian's first pose.
func bake(n:int)->Dictionary:
	begin(n)
	match n:
		1:_nursery()
		2:_quarry()
		3:_hourglass()
		4:_orchard()
		5:_karst()
		6:_shipwreck()
		7:_skylands()
		8:_ice()
		9:_harbor()
		10:_choir()
		11:_shrine()
		12:_ferry()
		13:_relay()
		14:_drill()
		15:_smelter()
		16:_orrery()
	_frame(n)
	return {"art":ImageTexture.create_from_image(paper),"lights":lights}


func _frame(n:int)->void:
	# Silt and cut stones taper into the actual bedrock. Keep the central
	# approach open and avoid painting any ledges at jump height.
	if n in [3,4,5,8,11,14,16]:
		# A slit in the roof frames the distant sky. Long strata reach
		# into the corners and broken columns stay rooted on real sills.
		for side:float in [-1.,1.]:
			for i in 7:
				var x:=170.+side*(77+i*16)
				var h:=6.+i*3+rand.randf_range(0,11)
				boulder(x,169,22,h+9,dark)
				shape([Vector2(x-21,0),Vector2(x+18,0),Vector2(x+6,h*.74),Vector2(x-3,h),Vector2(x-9,h*.70)],dark)
				for j in 4:
					box(x+rand.randf_range(-11,9),h*.49+1.5*j,rand.randf_range(4,13),.5,wall)
		for i in 6:boulder(115+i*24,165,22,rand.randf_range(9,23),dark)
	for i in 52:
		var x:=rand.randf_range(0,340)
		var scale:=.25+pow(absf(x-170.)/170.,3)
		boulder(x,162,rand.randf_range(5,21),rand.randf_range(4,19)*scale,ink)
	for side in 2:
		for i in 18:
			var y:=rand.randf_range(7,156)
			var r:=rand.randf_range(3,9)
			boulder(340*side,y,r,rand.randf_range(11,27),ink)
	for i in 64:
		var x:=rand.randf_range(-6,346)
		if absf(x-170)<51:continue
		var w:=rand.randf_range(3,17)
		var h:=rand.randf_range(3,8)+absf(x-170.)*.042
		shape([Vector2(x-w,0),Vector2(x+w,0),Vector2(x+w*.45,h*.8),Vector2(x-w*.6,h)],ink)
	for i in 490:
		var x:=rand.randf_range(0,339)
		var y:=rand.randf_range(1,159)
		var color:=paper.get_pixel(roundi(2*x),roundi(2*y))
		box(x,y,rand.randf_range(.5,2.5),.5,color.lerp(lit,.11))
	if n in [1,4,6,7,12]:
		for x in [6.,16.,39.,303.,317.,332.]:
			sprig(Vector2(x,156),rand.randf_range(12,28),rand.randf_range(-1.8,-.3),wall)
	box(0,158.5,340,1.5,ink)
	box(0,0,340,2,ink)


func _grotto()->void:
	hills(79.,23.,fog)
	hills(105.,24.,wall)
	hills(128.,12.,dark)
	for i in 22:
		var x:=rand.randf_range(3,335)
		var tip:=rand.randf_range(15,57)
		var w:=rand.randf_range(4,28)
		shape([Vector2(x-w,0),Vector2(x+w,0),Vector2(x,tip)],dark)
		shape([Vector2(x-w,0),Vector2(x,3),Vector2(x,tip)],wall)


func _mushroom(x:float,y:float,r:float,h:float,tone:Color)->void:
	shape([Vector2(x-r*.33,y+h),Vector2(x-r*.05,y+h*.38),Vector2(x-r*.19,y),Vector2(x+r*.19,y),Vector2(x+r*.16,y+h*.63),Vector2(x+r*.39,y+h)],tone)
	oval(x,y,r,r*.21,tone)
	oval(x,y+1,r*.86,r*.12,tone.lerp(metal,.25))
	for i in 14:
		var tip:=Vector2(x+r*.79*cos(i*.23),y+r*.14*sin(i*.23))
		stroke(Vector2(x,y-3),tip,tone)
	oval(x,y-r*.16,r*.89,r*.25,tone)
	oval(x-r*.09,y-r*.24,r*.68,r*.19,tone.lerp(air,.45))
	for j in 9:
		box(x+cos(j*7.3)*r*.65,y+r*(-.2+.1*sin(j*5.8)),r*.056,r*.028,lit)


func _nursery()->void:
	_grotto()
	for i in 11:_mushroom(i*30,77+sin(i*7)*18,rand.randf_range(10,22),75,wall)
	_mushroom(255,63,44,80,dark)
	_mushroom(290,88,22,70,dark)
	_mushroom(48,52,32,97,dark)
	for i in 28:
		var x:=rand.randf_range(0,334)
		var h:=rand.randf_range(19,75)
		if absf(x-170)<40:h*=.59
		stroke(Vector2(x,0),Vector2(x,h),dark)
		var r:=rand.randf_range(1.8,5.)
		oval(x,h,r,r*1.53,wall)
		oval(x-.44,h,r*.7,r*1.21,lit)
		if i%3==1:beacon(x,h)
		else:oval(x-.62,h,r*.44,r*.88,metal)
	for i in 4:
		var x:=214+i*24
		post(x,111.,3.,43.,wall)
		if i==3:continue
		for j in 2:
			var y:=115+j*17
			box(x,y,24,3,wall)
			box(x,y,24,.5,air)
			oval(x+12,y+10,6,5,wall)
			oval(x+10,y+9,3,3,lit)
			box(x+6,y+5,12,2,dark)


func _quarry()->void:
	for j in 16:
		var y:=22+j*7
		var stripe:Color=[wall,wall.lerp(lit,.28),fog,air.lerp(metal,.28),wall,dark][j%6]
		var v:=rand.randf_range(.92,1.42)
		for x in 170:
			var offset:=15*sin(x*.041)+5*cos(x*.205)*v
			box(x*2,y+offset,2,147-y+22,stripe)
			box(x*2,y+offset,2,.75,stripe.lerp(metal,.29))
	hills(128.,7.,dark)
	for x in [26,67,229,313]:post(x,67,7,83,wall)
	bridge(Vector2(16,79),Vector2(322,55),8)
	cable(Vector2(15,28),Vector2(231,9),18)
	for j in 4:
		var x:=36+j*59
		var y:=84-j*4
		for side in [-6,6]:
			stroke(Vector2(x+side,y),Vector2(x+side,y+19),dark,1)
			oval(x+side,y,2,2,metal)
		shape([Vector2(x-11,y+16),Vector2(x+11,y+16),Vector2(x+8,y+28),Vector2(x-8,y+28)],ink)
		box(x-9,y+16,18,4,wall)
		boulder(x,y+17,8,7,wall)
		if j==3:beacon(x,y+22)
	for j in 3:
		boulder(270+j*31,153,41,28+j*17,dark)
		for i in 4:box(247+j*31,130+i*5-j*10,28+i*7,1,wall.lerp(lit,.2))


func _hourglass()->void:
	oval(212,70,39,39,lit)
	oval(212,70,36,36,metal.lerp(air,.44))
	for i in 10:box(137+i*4,68+i*4,120,1+i*.2,air)
	for p in [Vector2(102,67),Vector2(180,75),Vector2(153,55),Vector2(248,39),Vector2(86,43)]:
		shape([p,p+Vector2(-47,54),p+Vector2(47,54)],fog)
		shape([p,p+Vector2(9,54),p+Vector2(47,54)],wall)
	hills(92,16,wall,.044)
	hills(112,12,dark,.05)
	hills(139,16,ink,.04)
	for x in [26,58,270,316]:
		post(x,48,8,111,wall)
		shape([Vector2(x-9,48),Vector2(x,33),Vector2(x+9,48)],air)
		beacon(x,53)
	for y in [51,129]:
		box(261,y,63,6,dark)
		box(264,y,57,1,metal)
		box(261,y+4,63,1,lit)
	for side in [-1,1]:
		var a:=Vector2(293+side*19,59)
		var b:=Vector2(293-side*19,128)
		stroke(a,b,wall,2)
		stroke(a+Vector2.RIGHT,b,metal)
	shape([Vector2(280,74),Vector2(305,74),Vector2(293,94)],lit)
	shape([Vector2(278,127),Vector2(307,127),Vector2(293,109)],lit)
	stroke(Vector2(293,93),Vector2(293,110),metal)


func _orchard()->void:
	hills(71,29,fog)
	for x in [11,81,123,156,211,269,315]:
		var foot:=Vector2(x,148)
		var crown:=foot-Vector2(18,134)
		stroke(foot,crown,fog,6)
		stroke(foot-Vector2(8,78),crown+Vector2(37,8),fog,3)
	hills(115,23,wall)
	for x in [18,78,285,332]:
		var root:=Vector2(x,155)
		var fork:=root-Vector2(13,110)
		stroke(root,fork,dark,23)
		for side in [-1,1]:
			stroke(fork,fork+Vector2(56*side,-43),dark,15)
			stroke(root-Vector2(7,49),root+Vector2(43*side,0),dark,12)
		for j in 9:
			var tip:=Vector2(x+rand.randf_range(-33,31),rand.randf_range(2,28))
			oval(tip.x,tip.y,18,12,wall)
			cable(tip,tip+Vector2(8,rand.randf_range(12,58)),2,3)
		for j in 5:
			var a:=Vector2(x+sin(j*55)*8,153)
			stroke(a,fork+Vector2(rand.randf_range(-9,6),0),wall,1.4)
	cable(Vector2(30,50),Vector2(326,27),36,3)
	cable(Vector2(26,67),Vector2(297,48),32)
	for x:float in [27.,98.,155.,223.,297.]:
		var v:=(x-27)/270.
		stroke(Vector2(x,43-10*v+28*sin(v*PI)),Vector2(x,68.-19*v+32*sin(v*PI)),dark,1.)
	for j in 40:
		var v:=j/40.
		var y:=69.-19*v+32*sin(v*PI)
		var x:=27+v*271
		box(x,y,6,4,dark)
		box(x,y,6.5,.7,air)
	for j in 3:
		var x:=207+j*42
		var y:=35+sin(j*1.8)*16
		for side in [-8,8]:stroke(Vector2(x,0),Vector2(x+side,y),wall)
		oval(x,y,10,7,dark)
		for i in 4:oval(x-6+i*3.6,y-3+sin(i)*2,2.1,2.6,lamp.lerp(air,.57))
		box(x-10,y,20,2,lit)
		beacon(x,y+5)


func _karst()->void:
	_grotto()
	for j in 5:
		var x:=12+j*72
		var r:=18+8*sin(j)
		shape([Vector2(x-r,154),Vector2(x,25),Vector2(x+r,154)],wall)
		for i in 6:
			var tip:=Vector2(x+rand.randf_range(-r,r),rand.randf_range(42,112))
			stroke(tip,tip+Vector2(-2,43),fog,1.)
	for x:float in [35.,86.,228.,301.]:
		var h:=rand.randf_range(27,59)
		var size:=18.+8.*sin(x*.05)
		var phase:=rand.randf_range(-8,13)
		for i in 3:
			var y:=h+i*37
			var p:=x+sin(i*1.85)*11
			var extent:=size+absf(phase)*.32+i*2
			# Rounded travertine shelves over a solid fluted core.
			var root:=Vector2(p+phase,y+48)
			shape([Vector2(p-extent,y),Vector2(p+extent,y),root+Vector2(8,0),root-Vector2(9,0)],wall)
			for j in 8:
				var a:=Vector2(p-extent*.86+j*extent*.24,y)
				stroke(a,root+Vector2(j-3,0),fog if j%3==0 else dark,1.3)
			oval(p,y,extent,3.8,dark)
			oval(p,y-1,extent,2.1,fog)
			oval(p,y-1,extent-2,1.5,lit)
			for j in 9:
				var a:=Vector2(x-7+j*1.65,y)
				var tip:=a+Vector2(sin(j)*1.78,39.+rand.randf_range(-3,5))
				stroke(a,tip,air if j%3 else lit,1.7)
				box(a.x-1,y,.5,rand.randf_range(5,27),metal.lerp(air,.62))
			for j in 5:box(p+rand.randf_range(-extent*.9,extent*.9),y,rand.randf_range(2,7),.5,metal)
		shape([Vector2(x-7,h),Vector2(x+7,h),Vector2(x+10,0),Vector2(x-4,0)],fog)
		for j in 4:box(x+j*2-5,8,1.,h-7,air)
	for i in 25:crystal(i*14,0,rand.randf_range(2,11),rand.randf_range(8,49),PI,wall)


func _shipwreck()->void:
	hills(76,22,fog)
	hills(113,30,wall)
	for j in 7:
		var x:=36+j*43
		var top:=31+23*cos(j*1.7)
		var keel:=127+17*sin(j*.76)
		stroke(Vector2(x-5,top),Vector2(x+7,keel),dark,3.)
		shape([Vector2(x-7,top+7),Vector2(x-39,keel-23),Vector2(x+2,keel-17)],air.lerp(lit,.21))
		for i in 7:
			var v:=(i+.5)/7.
			stroke(Vector2(x-7,top+7).lerp(Vector2(x-38,keel-23),v),Vector2(x-4,top+7).lerp(Vector2(x+1,keel-17),v),fog)
		stroke(Vector2(x-5,top),Vector2(x-38,keel-21),wall,1.)
		cable(Vector2(x-5,top),Vector2(x+56,keel-29),9,2)
	shape([Vector2(4,97),Vector2(86,120),Vector2(241,109),Vector2(323,75),Vector2(281,148),Vector2(36,163)],dark)
	for row in 3:
		var x:=307-row*6
		cable(Vector2(52,111+row*9),Vector2(x,83+row*11),19)
	for i in 15:
		var x:=271-i*15
		var y:=119+18*sin(.17*i)
		oval(x,y,3,3,wall)
		oval(x,y,1.65,1.65,metal)
		if i%4==0:lights.append(Vector2(x,y))
	for j in 6:post(j*51+25,120+cos(j)*12,4,54,wall)


func _skylands()->void:
	for i in 57:
		var p:=Vector2(rand.randf_range(0,340),rand.randf_range(47,121))
		oval(p.x,p.y,rand.randf_range(7,32),rand.randf_range(1,6),fog if i%2 else air)
	for j in 7:
		var x:=25+j*48
		var y:=68+39*cos(j*3.8)
		var r:=rand.randf_range(16,31)
		shape([Vector2(x-r,y),Vector2(x+r,y),Vector2(x+7,y+19),Vector2(x-6,y+16)],wall)
		stroke(Vector2(x-r,y),Vector2(x+r,y),metal,1.4)
		_mushroom(x,y-21,r,21,wall)
		for i in 4:
			var a:=Vector2(x-9+i*6,y+9)
			stroke(a,a+Vector2(-2,rand.randf_range(12,45)),wall)
		beacon(x-9,y+13)
	hills(133,21,dark)
	_mushroom(297,89,49,84,dark)
	_mushroom(34,116,42,53,dark)


func _ice()->void:
	for i in 23:crystal(i*15,130,22,rand.randf_range(52,114),rand.randf_range(-.24,.2),fog)
	hills(102,15,wall)
	for side in [1,-1]:
		var x:float=170+side*99
		for i in 7:crystal(x+side*i*14,144,12,52+i*14,-side*.42,wall)
		for i in 7:crystal(x+side*i*15,0,9,26+i*5,PI+side*.47,wall)
		for i in 4:
			var tip:=Vector2(x-25+18*i,26+absf(i-1.5)*24)
			stroke(tip,Vector2(tip.x,0),wall)
			var base:=tip+Vector2(0,11)
			rim(base,6,10,lit,side*.18,1.)
			stroke(base-Vector2(2,-4),base+Vector2(2,-5),metal,1.)
	hills(149,14,dark)
	for i in 13:crystal(5+i*28,160,7,rand.randf_range(9,26),sin(i)*.42,dark)


func _tower(x:float,y:float,w:float,col:Color,lit_up:bool)->void:
	var root:=x-w*.5
	box(root,y,w,160-y,col)
	box(root,y,w*.25,160-y,col.lerp(fog,.43))
	box(root-1,y,w+2,2,dark)
	box(root-1,y,w+2,.5,air)
	for i in range(roundi(y+5),153,7):
		for j in range(2,int(w)-2,4):
			if rand.randf()<.45:continue
			box(root+j,i,1.65,rand.randf_range(1,3),metal if lit_up and rand.randf()<.13 else air)
	box(x-1,y-5,2,5,col)
	box(x,y-12,.5,8,col)


func _harbor()->void:
	for i in 7:
		var x:=23+i*56
		shape([Vector2(x,0),Vector2(x+9,0),Vector2(x-24,97),Vector2(x-51,102)],fog.lerp(air,.11))
	for i in 28:_tower(i*13,rand.randf_range(46,99),15,fog,false)
	for i in 15:_tower(i*25,rand.randf_range(69,123),rand.randf_range(11,24),wall,true)
	for x in [36,267]:
		_tower(x,47,14,dark,true)
		oval(x,51,14,4,dark)
		box(x-11,43,22,7,wall)
		for j in 7:box(x-9+j*3,44,2,3,lit)
		oval(x,42,11,3,wall)
		beacon(x,38)
	cable(Vector2(34,65),Vector2(264,75),37,1)
	for x in [65,142,234,315]:post(x,88,7,75,dark)
	bridge(Vector2(0,98),Vector2(340,107),4)
	# A pressure hull moored above the sunken town.
	oval(212,54,26,7,dark)
	box(207,41,12,7,wall)
	box(213,36,1,7,wall)
	box(211,36,4,1,metal)
	shape([Vector2(233,54),Vector2(244,47),Vector2(244,61)],dark)
	for i in 7:oval(192+5*i,53,1.5,1.5,metal)
	cable(Vector2(221,59),Vector2(258,98),13)


func _choir()->void:
	for i in 36:
		var h:=56+sin(i*.6)*24+cos(i*.3)*18
		var x:=i*10
		_tower(x,h,7,wall,false)
		oval(x,h,4,3,lit)
		oval(x,h,3,2,dark)
	hills(123,15,dark)
	for x in [33.,248.]:
		for i in 8:
			var base:=Vector2(x+i*7,133)
			var top:=base-Vector2(0,50+57*absf(sin(i*.49)))
			stroke(base,top,ink,5.)
			stroke(base+Vector2.LEFT,top+Vector2.LEFT,air,2.)
			stroke(top,Vector2(top.x,0),lit)
			crystal(top.x,top.y+4,4,20,0.,fog)
			if i%3==0:lights.append(top)
		cable(Vector2(x-8,11),Vector2(x+60,24),38,2)
	for i in 14:crystal(13+i*27,161,8,rand.randf_range(15,44),cos(i)*.44,wall)
	for i in 4:
		var a:=Vector2(282,16)
		var b:=Vector2(211+i*15,143)
		stroke(a,b,lit)
		var at:=b.lerp(a,.37+i*.13)
		oval(at.x,at.y,2,2,metal)


func _shrine()->void:
	for i in 6:oval(233,45,39-i*2,39-i*2,fog.lerp(metal,i*.128))
	oval(233,45,27,27,lit)
	oval(235,43,26,26,dark)
	rim(Vector2(233,45),31,31,metal)
	hills(80,17,fog)
	for x in [48,157,294]:
		for j in 4:
			var p:=Vector2(x,34+j*13)
			var w:=13+j*4
			box(x-7,p.y,14,38,wall)
			for side in [-1,1]:
				shape([p,p+Vector2(side*w,7),p+Vector2(side*(w+4),5),p+Vector2(side*(w-1),10),p+Vector2(0,10)],dark)
				box(p.x+side*4,p.y+10,2,3,lit)
		box(x,25,.5,13,dark)
	hills(103,17,wall)
	for x in [32,201,267]:
		post(x,63,7,83,dark)
		box(x-4,79,8,1,lit)
		beacon(x-7,93)
	box(187,79,94,3,dark)
	box(196,82,77,1,lit)
	shape([Vector2(174,53),Vector2(190,59),Vector2(279,59),Vector2(294,53),Vector2(283,66),Vector2(184,66)],ink)
	stroke(Vector2(187,63),Vector2(281,63),air)
	cable(Vector2(205,83),Vector2(264,83),13,2)
	# A paper bridge silhouettes the approach.
	for i in 24:
		var y:=128-sin(i*PI/24)*17
		box(107+8*i,y,9,3,dark)
		if i%2==0:post(111+8*i,y-9,2,169-y,wall)
	cable(Vector2(0,21),Vector2(103,13),36,1)
	cable(Vector2(276,24),Vector2(335,7),21,2)


func _ferry()->void:
	hills(79,13,fog)
	for i in 39:
		var p:=Vector2(i*10,130)
		var root:=p+Vector2(rand.randf_range(-29,21),-109)
		stroke(p,root,wall,rand.randf_range(1,6))
		stroke(p.lerp(root,.7),root+Vector2(27,7),wall,1.3)
	hills(114,22,wall)
	for j in 15:
		var x:=j*24
		var h:float=16+43*absf(sin(j*.41))
		var root:=Vector2(x,142)
		var side:=signf(165-x)
		var prev:=root
		for i in 11:
			var v:=i/10.
			var to:=root+Vector2(side*h*(-.42*sin(v*PI)+.32*v),-v*h)
			stroke(prev,to,dark,8.-v*6.)
			stroke(prev-Vector2(2,0),to-Vector2(2,0),air,4.-v*3.)
			prev=to
		oval(x,139,7,5,dark)
	box(0,136,340,25,dark)
	for i in 37:box(i*10,rand.randf_range(138,154),rand.randf_range(2,26),.5,wall)
	shape([Vector2(171,112),Vector2(197,121),Vector2(275,118),Vector2(292,103),Vector2(283,129),Vector2(191,134)],ink)
	for j in 9:oval(199+j*8,125,2.5,2.5,wall)
	post(261,53,3,66,wall)
	cable(Vector2(259,54),Vector2(210,92),6,1)
	stroke(Vector2(215,89),Vector2(277,111),dark,2)
	for x in [184,224,276]:beacon(x,115)


func _relay()->void:
	for i in 5:
		for x in range(0,340,2):
			var y:=33+i*7+sin(x*.03+i*.29)*18
			box(x,y,2,rand.randf_range(2,15),fog.lerp(air,.23*i))
	hills(85,25,wall)
	hills(120,16,dark)
	for x in [36,99,253,312]:
		var p:=Vector2(x,rand.randf_range(19,57))
		bridge(p,Vector2(x,142),6)
		for side in [-1,1]:
			stroke(p+Vector2(0,25),Vector2(x+side*17,157),dark,3)
			stroke(p+Vector2(0,25),Vector2(x+side*17,157),wall,1)
		for j in 8:
			oval(x,p.y+j*4,11,4,dark)
			oval(x,p.y+j*4-1,10,2,lit)
			oval(x,p.y+j*4-1,7,1.5,wall)
		oval(x,p.y-5,6,6,dark)
		oval(x-1,p.y-7,4,3,lit)
		beacon(x,p.y-6)
	for i in 3:cable(Vector2(100,44+i*4),Vector2(253,29+i*6),37+i*6)
	cable(Vector2(0,34),Vector2(40,56),15,1)
	cable(Vector2(254,58),Vector2(325,37),27,2)


func _gear(p:Vector2,r:float)->void:
	for j in 24:
		var axis:=Vector2.from_angle(TAU*j/24.)
		stroke(p+axis*r*.88,p+axis*r,ink,r*.137)
		stroke(p+axis*r*.88,p+axis*r,wall,r*.086)
	oval(p.x,p.y,r*.91,r*.91,dark)
	for i in 3:rim(p,r*(.86-.093*i),r*(.86-.093*i),lit if i!=1 else fog,0.,1.)
	for i in 12:
		var axis:=Vector2.from_angle(TAU*i/12.)
		var edge:=p+axis*r*.69
		stroke(p,edge,ink,6)
		stroke(p,edge,wall,3)
		stroke(p+axis.orthogonal(),edge+axis.orthogonal(),air,1)
		oval(edge.x,edge.y,r*.037,r*.037,metal)
	oval(p.x,p.y,r*.35,r*.35,wall)
	rim(p,r*.32,r*.32,lit)
	oval(p.x,p.y,r*.25,r*.25,ink)
	oval(p.x,p.y,r*.16,r*.16,air)


func _drill()->void:
	hills(55,19,fog)
	for x in range(0,340,27):
		post(x,38,5,99,wall)
		stroke(Vector2(x,51),Vector2(x+26,97),wall,2.)
		if x%2:beacon(x,54,false)
	hills(107,21,wall)
	bridge(Vector2(6,111),Vector2(215,62),8)
	_gear(Vector2(210,112),32)
	_gear(Vector2(265,77),55)
	_gear(Vector2(55,86),41)
	for x in [17,86,316]:
		post(x,3,10,156,wall)
		bridge(Vector2(x,80),Vector2(x,149),6)
		beacon(x,31)
	bridge(Vector2(0,34),Vector2(178,16),5)
	for x in [153,177]:post(x,0,4,23,wall)
	for j in 3:
		var x:=35+j*48
		var y:=84-j*6
		for dx in [-6,6]:stroke(Vector2(x+dx,30),Vector2(x+dx,y),dark)
		box(x-8,y,16,12,dark)
		box(x-10,y-2,20,3,metal)
		box(x-5,y+3,4,6,wall)
	cable(Vector2(23,23),Vector2(333,5),35,1)
	for j in 5:box(300+j*4,116-j*2,1.5,43,lit)
	bridge(Vector2(140,148),Vector2(340,108),7)


func _smelter()->void:
	for i in 14:
		var x:=i*24+4
		var h:=rand.randf_range(45,104)
		_tower(x,h,rand.randf_range(12,26),wall,true)
		post(x,h-25,6,27,dark)
		oval(x,h-22,3,1,metal)
	hills(126,14,dark)
	for x in [18.,85.,214.,305.]:
		post(x,3,8,154,wall)
		for j in 4:box(x-5,31+j*28,10,3,dark)
	bridge(Vector2(0,30),Vector2(340,30),7)
	for x in [54,176,267]:
		for side in [-1,1]:stroke(Vector2(x+side*19,29),Vector2(x+side*18,72),dark,1.5)
		shape([Vector2(x-24,66),Vector2(x+24,66),Vector2(x+16,91),Vector2(x-13,91)],dark)
		oval(x,66,24,6,dark)
		oval(x,66,19,4,lit)
		oval(x,66,16,2,metal)
		for j in 9:box(x-12+j*3,73,1,14,wall)
		box(x-3,88,6,37,air)
		box(x-2,88,2,36,metal)
		oval(x,126,21,3,lit)
		lights.append(Vector2(x,70))
		lights.append(Vector2(x,121))
	bridge(Vector2(198,127),Vector2(313,127),5)


func _orrery()->void:
	for j in 188:
		var p:=Vector2(rand.randf_range(4,330),rand.randf_range(4,118))
		box(p.x,p.y,1,.5,lit)
		if j%13==0:
			box(p.x-1,p.y,3,.5,metal)
			box(p.x,p.y-1,.5,3,metal)
	for j in 5:
		var p:=Vector2(220,62)
		rim(p,83-j*8,24+j*3,wall.lerp(metal,.41),j*.64,.9)
		var at:=p+Vector2.from_angle(j)*57
		oval(at.x,at.y,4,4,wall)
		oval(at.x-1,at.y-1,2,2,metal)
	hills(119,21,wall)
	for x in [29,64,144,303]:
		post(x,26,11,129,dark)
		for j in 3:box(x-8,39+j*7,16,3,lit)
		beacon(x,65)
	bridge(Vector2(0,22),Vector2(340,22),7)
	for x in [216,224]:stroke(Vector2(x,11),Vector2(x,49),dark,2)
	oval(220,57,15,16,dark)
	shape([Vector2(205,54),Vector2(235,54),Vector2(241,82),Vector2(199,82)],dark)
	for j in 3:box(200+j,76+j*3,40-j*2,1,lit)
	oval(220,82,22,5,lit)
	oval(220,83,19,3,dark)
	beacon(220,87)
	for i in 7:
		var v:=Vector2.from_angle(i*.88)*8
		oval(220+v.x,61+v.y,1.44,1.44,metal)
	cable(Vector2(28,43),Vector2(148,50),30,2)
