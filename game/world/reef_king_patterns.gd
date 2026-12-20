extends RefCounted
## Mobile citadel broadside. Coordinates use the shaft as zero; X points
## toward the open gallery even on a mirrored coast. A volley is completely
## determined at the tell, except for the explicitly tracking reticle.
const Shot=preload("res://game/world/weapon_fire.gd")
const Marks=preload("res://game/world/deep_hunt_art.gd")
const Light=preload("res://game/field/life_art.gd")
const DARK:=Color("16152b")
const IVORY:=Color("fff8d9")
const MINT:=Color("78ffdb")
const RED:=Color("ff5f52")
const GOLD:=Color("ffce79")
const BANDS:=["开港","断索","潮汐","围城","沉没"]
# Name, hover hint, signal colour, raw impact, base telegraph.
const MOVES:={
	"stone":["投石","离开红圈。",Color("ff7041"),128,3.55],
	"gate":["闸门","闸门合拢，进入青色缺口。",Color("ffbe54"),157,4.10],
	"surge":["裂堤","收绳升入井道，越过横向巨浪。",Color("46ddff"),204,4.15],
	"ebb":["倒灌","向下潜回横道，避开灌入竖井的浪头。",Color("5fa6ff"),178,3.35],
	"lance":["飞弩","让开弩矢瞄准区，或击碎飞行中的箭头。",Color("ee8cff"),158,3.60],
	"fork":["双铡","两把闸刀交错，走进青光区。",Color("ffa266"),172,3.70],
	"march":["碾潮","赶在推浪前穿过横道，躲到远端。",Color("ff965f"),183,4.55],
	"clasp":["藏腹","背壳挡住箭雨，到巨螯落脚处避箭。",Color("8cd6ff"),198,4.20],
	"coil":["震环","不要跑太远，站在两道冲击之间的青环内。",Color("cf91ff"),157,3.85],
	"crush":["沉城锤","巨锤可一击摧毁机体，立即离开红圈。",Color("ff4153"),400,4.42],
	"pursuit":["猎星","准星先跟随。等它钉住地面，再离开红圈。",Color("ff728d"),177,4.00],
	"storm":["流星弩","双侧落雷，去青光间隙或击碎紫色导引箭。",Color("bc91ff"),214,4.05]}
# New geometry and follow-ups enter the deck as the city loses floors.
# The campaign's reef current and city outcome offset each rotation.
const DECKS:=[
	["stone","gate","lance","fork","surge","pursuit"],
	["gate","clasp","pursuit","surge","march","lance","fork","stone"],
	["surge","fork","coil","pursuit","march","gate","clasp","storm","lance"],
	["storm","crush","clasp","surge","gate","coil","march","pursuit","fork","lance"],
	["pursuit","surge","storm","clasp","crush","coil","march","fork","lance","gate"]]
const LINKS:={"stone":"fork","gate":"stone","clasp":"coil","surge":"ebb","lance":"stone",
	"fork":"lance","pursuit":"fork","march":"coil","storm":"stone","coil":"lance","crush":"clasp"}


static func color(h)->Color:
	var form:String=h.task.get("pattern",{}).get("form","stone")
	return MOVES[form][2]


static func title(h)->String:
	var p:Dictionary=h.task.get("pattern",{})
	if p.is_empty():return "开港"
	var follow:String=" · 追击" if p.beat==1 else ""
	return BANDS[p.band]+" · "+MOVES[p.form][0]+follow


static func hint(h)->String:
	var p:Dictionary=h.task.get("pattern",{})
	if p.is_empty():return "闪避攻击，瞄准绿光。"
	var link:String="  随后 · "+MOVES[p.link][0] if not p.link.is_empty() else ""
	return MOVES[p.form][1]+link+"\n避开重击能震开胸甲。站在原地会引来沉城锤。"


static func valid(h)->bool:
	var m:Dictionary=h.task
	if not m.has("pattern"):return m.phase!="siege"
	var p:Variant=m.pattern
	if not p is Dictionary or m.phase not in ["siege","split"]:return false
	for key in ["form","link"]:
		if not p.get(key) is String:return false
	if not MOVES.has(p.form) or not (p.link=="" or MOVES.has(p.link)):return false
	for key in ["beat","band","dir","number"]:
		if not p.get(key) is int:return false
	if p.beat not in [0,1] or p.band<0 or p.band>=BANDS.size() or p.number<0 or p.dir not in [-1,1]:return false
	if p.link!="" and (p.beat!=0 or LINKS.get(p.form,"")!=p.link):return false
	for key in ["start","end","slot"]:
		if not (p.get(key) is int or p.get(key) is float) or not is_finite(p[key]) or p[key]<0 or p[key]>m.span:return false
	for key in ["cut","locked","warned","punish"]:
		if not p.get(key) is bool:return false
	if p.cut and p.form not in ["lance","storm"]:return false
	if not p.locked and p.form!="pursuit":return false
	return absf(m.lock_x)<310. and absf(m.lock_y)<310.


static func _band(h)->int:
	var ratio:float=float(h.task.wall)/h.WALL
	if ratio<=.12:return 4
	if ratio<=.32:return 3
	if ratio<=.54:return 2
	return 1 if ratio<=.78 else 0


static func _seed(h,d,i:int)->int:
	return posmod(hash(Vector3i(d.cave.seed_id,i,173+h.site.city*31)),2147483647)


static func _next(h,d,old:Dictionary,i:int,b:int)->String:
	if i==0:return "stone"
	var deck:Array=DECKS[b]
	var order:=deck.duplicate()
	# Shuffle each full voyage, not every strike: no random droughts.
	var n:=_seed(h,d,floori(float(i)/deck.size())+b*257)
	for j in range(order.size()-1,0,-1):
		n=posmod(n*48271+31,2147483647)
		var k:=posmod(n,j+1)
		var tmp:String=order[k]
		order[k]=order[j]
		order[j]=tmp
	var slot:=i%order.size()
	if order[slot]==old.get("form",""):slot=(slot+1)%order.size()
	return order[slot]


static func begin(h,d)->void:
	var m:Dictionary=h.task
	var old:Dictionary=m.get("pattern",{})
	var punish:bool=old.get("punish",false)
	var second:bool=old.get("link","")!="" and not punish
	var n:=int(old.get("number",-1))+(0 if second else 1)
	var b:=_band(h)
	var roll:=_seed(h,d,n+1)
	var form:String="crush" if punish else (old.link if second else _next(h,d,old,n,b))
	var pivot:Vector2=h.root_pos()
	var x:float=(d.actor.x-pivot.x)*m.side
	var y:float=d.actor.y-pivot.y
	var width:float=m.span
	var dir:=1 if x<=width*.5 else -1
	# Cut the pattern short if a new collapse blocks the winch. Never
	# require a crossing into rock or a forced climb at a capped ceiling.
	var free:bool=d.rope.clear(pivot,h.pos(width),Vector2(6,7))
	if not free or x< -8 or x>width+8 or y>10:
		form="crush" if punish else "stone"
	elif y< -48 and not punish and n>0:
		form="ebb"
	elif form=="surge" and (y< -18 or not d.rope.clear(pivot,h.pos(0,-57),Vector2(6,7))):
		form="fork"
	var link:String=""
	if not second and not punish and LINKS.has(form):
		if form=="surge" and (b>=1 or h.site.variant==1):link="ebb"
		elif b>=2 and roll%5<b-1:link=LINKS[form]
	var slot:=clampf(width*.5+dir*width*(.19+.068*(roll%3)),12.,width-12.)
	var dest:=width-16. if m.x<width*.5 else 15.
	match form:
		"clasp":
			slot=clampf(slot,18.,width-19.)
			dest=slot
		"gate","storm":
			if absf(x-slot)<28.:slot=width-17. if dir>0 else 17.
		"march":
			dest=width-25. if dir>0 else 25.
			slot=width-10. if dir>0 else 10.
		"surge":
			slot=0.
			dest=15.
		"ebb":slot=24.
		"fork":
			# Alternate between the middle refuge and split edge pockets.
			dir=1 if absf(x-width*.5)<width*.27 else -1
			slot=(9. if x<width*.5 else width-9.) if dir>0 else width*.5
		"coil":slot=clampf(x+dir*38.,3.,width-3.)
		_:slot=width-5. if dir>0 else 5.
	if form!="clasp" and form!="march" and form!="surge":
		dest=clampf(dest+float(roll%11)-5.,13.,width-13.)
	var time:float=MOVES[form][4]-.10*b
	if second:time=2.53 if form!="ebb" else 2.83
	if form in ["gate","march","clasp","storm","fork","ebb"]:
		# Conservative allowance for the 43 px/s down-thruster under
		# poison and 49 px/s swimming, plus a full half-second to read.
		time=maxf(time,.77+absf(slot-x)/40.+maxf(0.,-y-2.)/40.)
	if form=="surge":time=maxf(time,1.4+absf(x)/90.)
	m.pattern={"form":form,"number":n,"band":b,"link":link,"beat":int(second),
		"start":m.x,"end":dest,"slot":slot,"dir":dir,"cut":false,"locked":form!="pursuit",
		"warned":false,"punish":false}
	m.lock_x=d.actor.x-pivot.x
	m.lock_y=d.actor.y-pivot.y
	h._begin("siege",minf(9.8,time))
	if old.is_empty() or b!=old.band:
		d.view.ring(h.king(),color(h),54,.72)
		d.view.quake(3.1)
		Sound.fx("roar")
	else:Sound.fx("whoosh" if second else "charge")


static func tick(h,d,dt:float)->void:
	var m:Dictionary=h.task
	var p:Dictionary=m.pattern
	m.march+=dt
	var k:float=h.progress()
	if not p.locked:
		var origin:Vector2=h.root_pos()
		m.lock_x=d.actor.x-origin.x
		m.lock_y=d.actor.y-origin.y
		if m.duration-m.clock<=1.92:
			p.locked=true
			d.view.ring(h.target(),RED,27,.21)
			Sound.fx("seal")
	if not p.warned and m.duration-m.clock<.63:
		p.warned=true
		if not p.cut:Sound.fx("bell")
	var pace:=smoothstep(.02,.96,k)
	match p.form:
		"march":pace=smoothstep(.24,.98,k)
		"clasp":pace=smoothstep(.07,.72,k)
		"pursuit":pace=smoothstep(.49,.97,k)
		"surge":pace=smoothstep(.55,.98,k)
	m.x=lerpf(p.start,p.end,pace)
	if p.form in ["stone","lance","storm","coil"]:
		m.x=clampf(m.x+sin(k*TAU)*8.*p.dir,12.,m.span-11.)


static func radius(h)->float:
	match h.task.pattern.form:
		"stone":return 27.
		"crush":return minf(38.,h.task.span*.35)
		"pursuit":return 29.
		"lance":return 28.
		"clasp":return 22.
		"storm":return 18.
		"gate":return 19.
	return 24.


static func _danger(h,point:Vector2)->bool:
	var p:Dictionary=h.task.pattern
	if p.cut:return false
	var x:float=(point.x-h.root_pos().x)*h.task.side
	var y:float=point.y-h.root_pos().y
	var delta:=point.distance_to(h.target())
	var width:float=h.task.span
	match p.form:
		"surge":return y> -26.
		"ebb":return y< -16. or x<12.
		"fork":
			if absf(y)>21.:return true
			var dist:=absf(x-width*.5)
			return dist<width*.24 if p.dir>0 else dist>width*.19
		"gate","storm","clasp":return absf(x-p.slot)>radius(h) or absf(y)>22.
		"march":return (x-(width-35. if p.dir>0 else 35.))*p.dir<0 or absf(y)>22.
		"coil":return delta<22. or delta>57.
	return delta<=radius(h)


static func resolve(h,d)->void:
	var m:Dictionary=h.task
	var p:Dictionary=m.pattern
	var prior:bool=h.exposed()
	var moved:float=h.target().distance_to(d.actor)
	var hit:=_danger(h,d.actor)
	var center:Vector2=d.actor if hit else h.target()
	var tint:=color(h)
	var force:int=MOVES[p.form][3]
	if hit:
		h._hurt(d,center,force)
		d.view.burst(center,RED,22,88.)
	if not p.cut:
		d.view.quake(4.8 if p.form in ["crush","surge"] else 2.8)
		d.view.ring(center,tint,36,.37)
		d.view.burst(h.king(),tint,12,93.)
		Sound.fx("blast")
	# A guard bubble, standing outside the bay, or a bolt being cut while
	# stationary never satisfies the motion requirement for a weak point.
	var inside:bool=d.actor.distance_to(h.root_pos())<=m.span+61.
	var dodged:=not hit and moved>=12. and inside
	m.exposed=dodged
	p.punish=moved<12. or not inside
	if dodged and d.hp>0:h.dodge_reward(d)
	if prior!=m.exposed:
		var signal_tint:=MINT if m.exposed else GOLD
		d.view.burst(h.weak(),signal_tint,15,82.)
		d.view.ring(h.weak(),signal_tint,27,.33)
		d.hud.float_text(h.weak()+Vector2.UP*22,"破绽" if m.exposed else "合甲",signal_tint)
		Sound.fx("break2" if m.exposed else "servo")
	begin(h,d)


static func spear(h)->Vector2:
	var k:float=h.progress()
	var tip:Vector2=h.target()
	var mid:Vector2=h.root_pos().lerp(h.pos(h.task.span),.5)
	var start:Vector2=mid.lerp(tip,.4)
	return start.lerp(tip,k)+Vector2.UP*(4.+sin(k*PI)*2.)


static func intercept(h,d,axis:Vector2,travel:float,blade:bool)->bool:
	var m:Dictionary=h.task
	if m.phase!="siege" or not m.has("pattern"):return false
	var p:Dictionary=m.pattern
	if p.form not in ["lance","storm"] or p.cut or h.progress()<.12 or h.progress()>.93:return false
	var tip:=spear(h)
	if not h._contact(d,axis,travel,tip,6.3,blade):return false
	# Do not eat a hit meant for a physically closer open breastplate.
	if h.exposed() and h._contact(d,axis,travel,h.weak(),9.4,blade):
		if blade and d.actor.distance_to(h.weak())<=d.actor.distance_to(tip):return false
		if not blade and Shot.intersection(d.actor,axis,travel,h.weak(),9.4)<=Shot.intersection(d.actor,axis,travel,tip,6.3):return false
	p.cut=true
	d.view.ring(tip,MINT,36,.29)
	d.view.burst(tip,MINT,16,97.)
	d.view.beam(tip,h.king(),MINT,2.1,.22)
	d.hud.float_text(tip+Vector2.UP*13,"断弩",MINT)
	Sound.fx("break2")
	return true


# Everything is drawn in world pixels. Boundaries share timing and spatial
# tests with the damaging pass; thick motion trails are cosmetic only.
static func _edge(c:CanvasItem,a:Vector2,b:Vector2,tone:Color,k:float)->void:
	if a.distance_squared_to(b)<.01:return
	c.draw_line(a,b,Color(DARK,.84),2.9)
	c.draw_line(a,b,tone,1.)
	if k>.001:c.draw_line(a.lerp(b,maxf(0.,k-.12)),a.lerp(b,k),IVORY,1.36)


static func _arrow(c:CanvasItem,p:Vector2,ray:Vector2,tone:Color)->void:
	var n:=ray.orthogonal()*2.5
	var edge:=PackedVector2Array([p-ray*3.5+n,p,p-ray*3.5-n])
	c.draw_polyline(edge,DARK,2.8)
	c.draw_polyline(edge,tone,1.24)


static func _pocket(h,c:CanvasItem,cam:Vector2,lo:float,hi:float,bad:bool,k:float,t:float)->void:
	if hi-lo<.01:return
	var a:Vector2=h.pos(lo)-cam
	var b:Vector2=h.pos(hi)-cam
	var tint:=RED if bad else MINT
	var bright:=smoothstep(.58,1.,k)
	c.draw_line(a,b,Color(tint,.08+.14*bright),33.)
	for side:float in [-1.,1.]:
		var shift:=Vector2(0,side*15.)
		_edge(c,a+shift,b+shift,tint,k)
	if bad:
		var width:=absf(a.x-b.x)
		for i in ceili(width/9.):
			var offset:=fposmod(i*9.-t*23.,width)
			var mark:=a.lerp(b,offset/width)
			var y:=12.-k*5.
			c.draw_line(mark+Vector2(-1,y),mark+Vector2(1,y-2.5),Color(GOLD,.78),1.)
	else:
		for sign_x:float in [-1.,1.]:
			var q:=a if sign_x<0 else b
			_edge(c,q+Vector2.UP*15.,q+Vector2.DOWN*15.,MINT,k)
			for i in 2:
				var s:=fposmod(t*8.+i*7.,14.)
				_arrow(c,q+Vector2(sign_x*s*h.task.side,-10.),Vector2(-sign_x*h.task.side,0),MINT)


static func _gates(h,c:CanvasItem,cam:Vector2,t:float)->void:
	var p:Dictionary=h.task.pattern
	var width:float=h.task.span
	var k:float=h.progress()
	var lo:=0.
	var hi:=width
	var invert:=false
	match p.form:
		"fork":
			var half:=width*(.24 if p.dir>0 else .19)
			lo=width*.5-half
			hi=width*.5+half
			invert=p.dir>0
		"march":
			if p.dir>0:lo=width-35.
			else:hi=35.
		"ebb":lo=12.
		_:
			lo=clampf(p.slot-radius(h),0.,width)
			hi=clampf(p.slot+radius(h),0.,width)
	_pocket(h,c,cam,0.,lo,not invert,k,t)
	_pocket(h,c,cam,lo,hi,invert,k,t)
	_pocket(h,c,cam,hi,width,not invert,k,t)
	var tint:=color(h)
	if p.form=="march":
		var end_x:=lo if p.dir>0 else hi
		var x:=lerpf(0. if p.dir>0 else width,end_x,smoothstep(.08,1.,k))
		var q:Vector2=h.pos(x)-cam
		var face:=Vector2(h.task.side*p.dir,0)
		for j in 5:
			var a:=q-Vector2(0,10.-j*5.)-face*absf(2.-j)
			_arrow(c,a,face,GOLD)
			c.draw_line(a-face*6.,a-face*(10.+sin(t*14.+j)*3.),tint,1.3)
	elif p.form in ["gate","fork"]:
		for x:float in [lo,hi]:
			var q:Vector2=h.pos(x)-cam
			for side:float in [-1.,1.]:
				var point:=q+Vector2(0,side*(11.+9.*(1.-k)))
				var hinge:=point+Vector2(0,side*7.)
				c.draw_line(point,hinge,DARK,6.3)
				c.draw_line(point,hinge,tint,4.6)
				c.draw_line(point+Vector2(-1.,0.),hinge+Vector2(-1.,0.),IVORY,.93)
				_arrow(c,point,Vector2(0,-side),tint)
	elif p.form in ["storm","clasp"]:
		# Draw a canopy above the shadow in which the pilot can shelter.
		var center:Vector2=h.pos(p.slot)-cam
		c.draw_arc(center,18.,-PI*.93,-PI*.07,24,MINT,1.3)
		for i in 16:
			var x:=width*(i+.5)/16.
			if x>=lo and x<=hi:continue
			var age:=fposmod(t*1.85+i*.23,1.)
			var q:Vector2=h.pos(x,lerpf(-34.,8.,age))-cam
			if p.form=="storm":
				var zig:=Vector2(2.*sin(i*4.+t*14.),-4.)
				c.draw_polyline(PackedVector2Array([q,q+zig,q-zig+Vector2.UP*11.,q+Vector2.UP*11.]),tint,1.3)
			else:
				c.draw_line(q,q+Vector2(2,-7.),tint,1.28)
				_arrow(c,q,Vector2.DOWN,tint)


static func _surge(h,c:CanvasItem,cam:Vector2,t:float)->void:
	var k:float=h.progress()
	var origin:Vector2=h.root_pos()-cam
	var up:bool=h.task.pattern.form=="surge"
	var edge:=origin-Vector2(0,26. if up else 16.)
	var tint:=color(h)
	var way:=Vector2.UP if up else Vector2.DOWN
	var start:=origin if up else origin+Vector2.UP*88.
	var end:=origin+Vector2.UP*88. if up else origin
	c.draw_line(start,edge,Color(RED,.21),28.)
	c.draw_line(edge,end,Color(MINT,.15),27.)
	for i in 4:
		var pt:=start.lerp(end,fposmod(i*.25+t*.79,1.))
		_arrow(c,pt,way,IVORY)
	if up:
		var west:Vector2=h.pos(0)-cam
		var east:Vector2=h.pos(h.task.span)-cam
		c.draw_line(west,east,Color(RED,.16+k*.08),30.)
		for i in 22:
			var v:=fposmod(i/22.+t*.24,1.)
			var y:=sin(v*33.+t*6.)*2.2
			var q:=east.lerp(west,v)+Vector2(0,-21.*k+y)
			c.draw_arc(q,4.,PI,TAU,7,tint,1.26)
			c.draw_rect(Rect2(q+Vector2(0,-8.+y),Vector2.ONE*1.3),IVORY)
	else:_gates(h,c,cam,t)
	_edge(c,edge-Vector2(12.,0.),edge+Vector2(12.,0.),GOLD,k)


static func _boulder(h,c:CanvasItem,cam:Vector2,t:float)->void:
	var p:Dictionary=h.task.pattern
	var at:Vector2=h.target()-cam
	var k:float=h.progress()
	var r:=radius(h)
	var tint:=color(h)
	var warning:=RED if p.locked else GOLD
	if p.form=="coil":
		c.draw_circle(at,22.,Color(RED,.17))
		c.draw_arc(at,39.5,0.,TAU,88,Color(MINT,.12),35.)
		c.draw_arc(at,67.,0.,TAU,88,Color(RED,.16),20.)
		Marks._ring(c,at,22.,t,k,RED)
		Marks._ring(c,at,57.,t,k,MINT)
		for j in 10:
			var ray:=Vector2.from_angle(j*TAU/10.+t*.55)
			_arrow(c,at+ray*52.,-ray,MINT)
			_arrow(c,at+ray*27.,ray,MINT)
		return
	c.draw_circle(at,r,Color(warning,.087+.105*k))
	Marks._ring(c,at,r,t,k,warning)
	c.draw_arc(at,r*(1.-k*.96),0.,TAU,64,Color(tint,.86),1.15)
	if p.form=="pursuit":
		for j in 4:
			var v:=Vector2.from_angle(j*PI*.5+(t*1.83 if not p.locked else 0.))
			var edge:=at+v*r
			c.draw_line(edge-v*4.,edge+v*4.,IVORY,1.35)
			if not p.locked:Marks._spark(c,edge+v*5.,2.5,GOLD)
	if p.form=="stone":
		var origin:Vector2=h.king()-cam+Vector2(14.,-26.)
		var shot:=origin.lerp(at,k)+Vector2.UP*(sin(k*PI)*29.)
		Light.glow(c,shot,18.,tint,.63)
		c.draw_circle(shot,6.6,DARK)
		c.draw_circle(shot,5.3,tint)
		Marks._diamond(c,shot,GOLD,4.)


static func _hammer(c:CanvasItem,p:Vector2,k:float,t:float)->void:
	var q:=p+Vector2(sin(14.*t)*(1.-k)*1.65,-54.*(1.-smoothstep(.49,.98,k))-7.)
	Light.glow(c,q,35.,RED,.58)
	for i in 8:
		var joint:=q+Vector2(0,-9.-5.*i)
		c.draw_circle(joint,3.,DARK)
		c.draw_arc(joint,2.,0.,TAU,8,GOLD,1.05)
	var brass:=Color("cc773b")
	var iron:=Color("482445")
	for side:float in [-1.,1.]:
		var from:=q+Vector2(0,-9.)
		var end:=q+Vector2(side*17.,-2.)
		c.draw_line(from,end,DARK,6.)
		c.draw_line(from,end,brass,3.5)
		c.draw_line(from+Vector2.UP,end+Vector2.UP,GOLD,1.)
	for j in 3:
		var size:=Vector2(19.-j,8.-j)
		c.draw_rect(Rect2(q-size,size*2.),[DARK,brass,iron][j])
	for j in 7:
		var v:=q+Vector2((j-3)*5.,7.)
		c.draw_colored_polygon(PackedVector2Array([v+Vector2(-2.,0.),v+Vector2(0,4.),v+Vector2(2.,0.)]),GOLD)
	for side:float in [-1.,1.]:
		var a:=q+Vector2(14.*side,0.)
		c.draw_line(a+Vector2.UP*8.,a+Vector2.DOWN*6.,brass,4.)
		c.draw_line(a+Vector2.UP*7.,a+Vector2.DOWN*5.,GOLD,1.)
		c.draw_circle(a,2.26,DARK)
		c.draw_circle(a,1.44,RED)
		for j in 2:
			var h:=q+Vector2((5.+j*4.)*side,0.)
			_arrow(c,h+Vector2(0,2.+sin(t*9.)),Vector2.DOWN,RED)
	Marks._diamond(c,q,RED,6.4)
	for i in 15:
		var age:=fposmod(.54*i+t*2.,1.)
		var spark:=q+Vector2(sin(i*16.1)*23.,-3.-age*18.)
		c.draw_rect(Rect2(spark,Vector2(1.,2.)),Color(GOLD,1.-age))


static func _foam(h,c:CanvasItem,cam:Vector2,k:float,t:float)->void:
	var p:Vector2=h.root_pos()-cam
	var water:=Color("1f9fd7")
	var crest:=Color("afffff")
	var width:float=h.task.span
	var run:=smoothstep(.38,1.,k)
	for j in range(0,int(width),2):
		var wave:=sin(j*.19+t*8.)*3.1+sin(j*.67-t*5.)*1.3
		var height:=6.+27.*run+wave
		var foot:=p+Vector2(float(j)*h.task.side,10.)
		var top:=foot+Vector2.UP*height
		c.draw_line(foot,top,Color(water,.17+.11*run),2.1)
		c.draw_line(top,top+Vector2.DOWN*4.,Color(crest,.68),1.91)
		if j%6==0:
			c.draw_line(top+Vector2.DOWN*4.,top+Vector2.DOWN*10.,Color(water,.78),1.1)
			var age:=fposmod(t*1.9+j*.23,1.)
			var spray:=top+Vector2(-age*5.,-age*11.)
			c.draw_rect(Rect2(spray,Vector2.ONE*(1.+(j%4)*.4)),Color(crest,1.-age))
	for j in 8:
		var q:=p+Vector2(h.task.side*fposmod(j*16.-t*22.,width),6.-25.*run+sin(j+t*8.)*2.)
		c.draw_arc(q,4.,PI,TAU+.7,12,crest,1.2)
		c.draw_arc(q,3.1,PI,TAU+.4,12,water,1.4)


static func _blades(h,c:CanvasItem,cam:Vector2,k:float)->void:
	var m:Dictionary=h.task
	var normal:=Vector2(m.side,0.)
	for i in range(3,m.span,6):
		if not _danger(h,h.pos(i)):continue
		for side:float in [-1.,1.]:
			var inward:=Vector2(0,-side)
			var q:Vector2=h.pos(i,side*(23.-12.*smoothstep(.36,.99,k)))-cam
			var end:=q+inward*7.
			var a:=q-normal*2.9
			var b:=q+normal*2.9
			c.draw_colored_polygon(PackedVector2Array([a,b,end]),RED)
			c.draw_polyline(PackedVector2Array([a,end,b]),DARK,1.)
			c.draw_line(a,end,GOLD,1.1)
			c.draw_line(a,b,DARK,2.)
			c.draw_line(a-inward,b-inward,RED,1.4)


static func paint(h,_d,c:CanvasItem,cam:Vector2,t:float)->void:
	var p:Dictionary=h.task.get("pattern",{})
	if p.is_empty() or p.cut:return
	match p.form:
		"surge","ebb":_surge(h,c,cam,t)
		"gate","clasp","storm","march","fork":_gates(h,c,cam,t)
		_:_boulder(h,c,cam,t)


static func front(h,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var p:Dictionary=h.task.get("pattern",{})
	if p.is_empty() or p.cut:return
	var k:float=h.progress()
	match p.form:
		"crush":_hammer(c,h.target()-cam,k,t)
		"surge":_foam(h,c,cam,k,t)
		"gate","fork":_blades(h,c,cam,k)
	if p.form in ["lance","storm"] and k>=.12 and k<=.93 and h.clear(d,spear(h)):
		var bolt:=spear(h)-cam
		var glow:=color(h)
		var dir:Vector2=(h.target()-spear(h)).normalized()
		for side:float in [-1.,1.]:
			var offset:=dir.orthogonal()*side
			var q:=bolt-dir*(7.+sin(t*17.))+offset*6.
			c.draw_line(q,bolt+dir*5.,DARK,3.)
			c.draw_line(q,bolt+dir*5.,glow,1.74)
			c.draw_line(q,q-dir*(7.+sin(t*9.)*3.),Color(glow,.74),1.24)
		Light.glow(c,bolt,19.,glow,.8)
		Marks._ring(c,bolt,6.3,t,k,glow)
		Marks._diamond(c,bolt,glow,5.3)
	if k>.69:
		# Four pips around the real projected contact show whether the
		# current stance would survive, including in deep shadow.
		var unsafe:=_danger(h,d.actor)
		var point:Vector2=d.actor-cam
		var tint:=RED if unsafe else MINT
		for j in 4:
			var ray:=Vector2.from_angle(PI*(.25+j*.5))
			var q:=point+ray*(17.-k*4.)
			c.draw_line(q,q+ray*2.,DARK,2.3)
			c.draw_line(q,q+ray*2.,tint,1.2)
