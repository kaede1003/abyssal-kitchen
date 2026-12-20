extends RefCounted
## A moving front leaves only a fading wake behind its current position.
## The front reaches each committed endpoint on that segment's hurt tick.
const Art = preload("res://game/world/warden_stage.gd")
const Ink := Color("170f27")
const Pearl := Color("fff8d5")
const Mint := Color("79ffde")
const Floors := ["sand","roll","magma","surf","bolt","poison"]


static func _pendulum(c:CanvasItem,pivot:Vector2,head:Vector2,hue:Color,t:float)->void:
	var links:=maxi(2,ceili(pivot.distance_to(head)/5.))
	c.draw_line(pivot,head,Ink,2.7)
	for i in links:
		var at:=pivot.lerp(head,i/float(links))
		Art.dot(c,at,1.2 if i%2==0 else .7,hue)
		Art.dot(c,at-Vector2(.5,.7),.49,Pearl)
	var n:=pivot.direction_to(head)
	var edge:=n.orthogonal()
	var metal:=PackedVector2Array([head-n*11.,head-n*6.+edge*5.,head+n*7.+edge*9.,
		head+n*6.,head+n*7.-edge*9.,head-n*6.-edge*5.])
	c.draw_colored_polygon(metal,hue.darkened(.45))
	c.draw_polyline(metal,Ink,2.6)
	c.draw_polyline(metal,hue,1.1)
	c.draw_line(head+n*4.+edge*8.,head+n*4.-edge*8.,Pearl,1.)
	Art.gem(c,head,3.,hue,t*.6)
	Art.dot(c,head+n*9.,2.,Pearl)


static func _front(c:CanvasItem,head:Vector2,dir:Vector2,kind:String,hue:Color,t:float)->void:
	Art.halo(c,head,19.,hue,.53)
	match kind:
		"shadow":
			for j in 3:
				var tip:=head+dir.orthogonal()*(j-1.)*4.
				c.draw_line(tip-dir*15.,tip,hue,1.9)
				c.draw_line(tip-dir*6.,tip+dir*2.,Pearl,.92)
		"shell":
			c.draw_circle(head,8.,Ink)
			for i in 3:c.draw_arc(head,7.-2.*i,8.*t,8.*t+5.1,17,Pearl if i==0 else hue,1.34)
		"cap","vine":
			c.draw_circle(head,6.4,Ink)
			c.draw_circle(head,5.,hue)
			Art.glint(c,head-Vector2.ONE*2.,3.2,Pearl)
			for sign_x in [-1.,1.]:
				Art.gem(c,head+Vector2(sign_x*4.,-6.),2.1,Mint,sign_x*.8)
		"spray":
			c.draw_arc(head,5.2,dir.angle()-2.,dir.angle()+2.,12,Pearl,1.65)
			for i in 4:
				var drop:=head-dir*(3.+i*3.)+dir.orthogonal()*sin(i+t*17.)*5.
				Art.dot(c,drop,1.45-.25*i,hue)
		_:
			Art.gem(c,head,4.,hue,dir.angle()-PI*.5)
			Art.glint(c,head,4.,Pearl)


static func _crest(c:CanvasItem,a:Vector2,b:Vector2,r:float,hue:Color,kind:String,t:float,
		alpha:float) -> void:
	if kind=="bolt":
		Art.spark(c,a,b,t,Color(hue,alpha))
		Art.spark(c,a+Vector2.UP*5.,b,t+.12,Color(Pearl,alpha*.62))
		return
	for j in 5:
		var p:=a.lerp(b,j*.2)
		var phase:=fposmod(j*.352+t*2.1+a.x*.049,1.)
		var rise:=r*(.49+absf(sin(t*7.+j*1.3+a.x*.12))*.69)
		var top:=p+Vector2.UP*rise
		if kind=="magma":
			var flick:=Vector2(sin(t*17.+j*1.3)*2.6,-rise*.45)
			var coal:=p+Vector2.DOWN*8.
			var tongue:=PackedVector2Array([coal,p,top+flick])
			c.draw_polyline(tongue,Color("ff4b24",alpha*.53),5.)
			c.draw_line(coal,p.lerp(top,.6),Color("ffab3a",alpha),3.)
			c.draw_line(coal,p,Color(Pearl,alpha),1.6)
			Art.halo(c,p,13.,hue,.44*alpha)
		elif kind in ["roll","sand"]:
			var direction:=signf(a.x-b.x)
			var peak:=top+Vector2(direction*3.,0.)
			var foot:=p+Vector2.DOWN*8.
			var side:=p+Vector2(2.4,-rise*.72)
			var shard:=PackedVector2Array([foot-Vector2(2.9,0.),p+Vector2(-2.6,-1.),peak,side,foot+Vector2(2.3,0.)])
			c.draw_colored_polygon(shard,Color(hue.darkened(.47),alpha))
			c.draw_line(shard[1],peak,Color(hue,alpha),2.3)
			c.draw_line(peak,side,Color(Pearl,alpha),.92)
			Art.gem(c,peak+Vector2(direction*phase,-phase*5.),1.3,Color(hue,alpha),t*3.+j)
		else:
			c.draw_line(p+Vector2.DOWN*4.,top,Color(hue,alpha*.59),4.)
			c.draw_arc(top,3.,PI,TAU,6,Color(Pearl,alpha),1.22)
		Art.dot(c,top+Vector2(phase*3.,-phase*7.),1.13,Color(Pearl,alpha*(1.-phase)))


static func paint(b,c:CanvasItem,m:Dictionary,cam:Vector2,t:float)->void:
	if m.state!="strike" or not m.has("tactic"):return
	var time:float=m.window-m.timer
	var hue:=Mint if m.brace else Art.tint(b.no)
	for i in m.lanes.size():
		var lane:Dictionary=m.lanes[i]
		if lane.has("cut") or not lane.has("sweep"):continue
		var a:=Vector2(lane.x,lane.y)-cam
		var end:=Vector2(lane.u,lane.v)-cam
		var axis:=a.direction_to(end)
		if axis==Vector2.ZERO:continue
		var age:float=time-lane.delay
		if m.fired&(1<<i):
			if age>.24:continue
			var fade:=1.-smoothstep(.01,.24,age)
			if lane.shape in Floors:_crest(c,a,end,lane.r,hue,lane.shape,t,fade)
			else:
				c.draw_line(a,end,Color(hue,fade*.37),3.6*fade)
				c.draw_line(a,end,Color(Pearl,fade),.83)
			continue
		if lane.shape in Floors:continue
		var previous:float=m.lanes[lane.prev].delay if lane.has("prev") else maxf(0.,lane.delay-.1)
		if time<previous:continue
		var head:=a.lerp(end,clampf((time-previous)/maxf(.001,lane.delay-previous),0.,1.))
		if b.no==16 and lane.has("pin"):
			var hook:Array=m.tactic.pins[lane.pin]
			_pendulum(c,Vector2(hook[3],hook[4])-cam,head,hue,t)
		else:_front(c,head,axis,lane.shape,hue,t)
	if b.no==12 and m.tactic.has("raft"):
		var knots:Array=m.tactic.raft
		var at:=Vector2(lerpf(knots[0],knots[1],smoothstep(.24,.74,time)),knots[2])-cam
		c.draw_line(at+Vector2(-17,2),at+Vector2(17,2),Ink,5.5)
		c.draw_line(at+Vector2(-17,0),at+Vector2(17,0),Mint,1.3)
		for i in range(-3,4):
			var bone:=at+Vector2(i*5.,1.)
			c.draw_line(bone,bone+Vector2(1.,3.),Pearl,2.1)
		Art.glint(c,at+Vector2.UP*(6.+sin(t*5.)),4.,Mint)
