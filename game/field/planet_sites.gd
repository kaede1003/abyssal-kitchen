extends RefCounted
## Three physical mechanisms on newly generated endless maps. Permanent
## progress is stored in the same room state as the gate and the treasure.
const Art = preload("res://game/field/ruin_art.gd")
const Routes = preload("res://game/world/planet_routes.gd")
const IDS := ["fault","pollen","mirror"]
const NATIVE := [6,11,20]
const NAMES := ["地热踏印","授粉花闸","极光折镜"]
const FOOD := ["D021","D038","D079"]
const HARVEST := ["红扣枣","卷蕨嫩芯","霜原鲜乳"]
const TINT := [Color("ff934d"),Color("88f2a2"),Color("89dfff")]
const INK := Color("221831")
const GOLD := Color("ffe287")
const MINT := Color("85ffd0")

static func mode(world:Dictionary,planet:int,number:int)->String:
	var layer:Dictionary=world.get("continent",{})
	if layer.get("routes",0)!=Routes.REVISION or layer.get("story",true):return ""
	if planet<0 or planet>=IDS.size():return ""
	return IDS[planet] if number==2 or number==NATIVE[planet] else ""

static func install(layout,r:Dictionary)->void:
	match r.mode:
		"fault":
			layout._piece(3,6,"plate","first")
			layout._piece(6,6,"plate","second")
			layout._piece(2,5,"tablet","marker")
			# The hot seal is the impact target. Reverse the direction in
			# the second hall, and show it on the plate itself.
			r.reverse=r.id!="R002"
			r.rise=0.0
		"pollen":
			# One real, finite reservoir. Water must reach the roots.
			for v in range(1,5):
				for u in [2,4]:layout._piece(u,v,"column")
			layout._piece(3,1,"beam")
			for v in [2,3]:layout._put(3,v,"water")
			layout._piece(3,4,"wall","plug")
			layout._piece(3,6,"lever","first")
			layout._piece(6,6,"lever","second")
		"mirror":
			layout._piece(3,2,"tablet","source")
			layout._piece(3,5,"lever","first")
			layout._piece(6,5,"lever","second")
			layout._piece(6,2,"tablet","sink")
			# An opaque, drillable lens cover interrupts the horizontal beam.
			for v in range(1,5):layout._piece(5,v,"column")
			layout._piece(5,5,"wall","shutter")
			if not r.state.has("prisms"):
				r.state.prisms=[r.style%2,1+r.style/2]

static func clue(r:Dictionary)->String:
	if r.state.open:return "机关已启动"
	match r.mode:
		"fault":return "跳起落在橙色踏印上，再跳砸另一处"
		"pollen":
			if r.state.get("picked",false):return "靠近金蕊花按 E 授粉"
			if r.state.get("bloom",false):return "靠近开花的绿藤按 E 取粉"
			return "凿开蓝纹石塞，让清水浇到下方的花根"
		"mirror":return "凿开两镜间的冰封，按 E 转镜让蓝光照入上方菱晶"
	return ""

static func tip(r:Dictionary,part:Dictionary)->String:
	var i:=IDS.find(r.mode)
	if part.kind=="chest" and not r.state.looted:
		return "藏有"+str(HARVEST[i])+"  ·  靠近按 E 取出" if r.state.open else "解开机关再开箱，额外获得"+str(HARVEST[i])
	if r.state.looted and not r.state.open:return "宝箱已取  ·  "+clue(r)
	return NAMES[i]+"  ·  "+clue(r)

static func use(sites,d,r:Dictionary,part:Dictionary)->void:
	var state:Dictionary=r.state
	if r.mode=="mirror":
		var side:=0 if part.p==r.first else 1
		state.prisms[side]=posmod(int(state.prisms[side])+1,3)
		sites._pulse(d,part.p,TINT[2],"servo")
		if focused(d.cave,r):sites._open(d,r)
		return
	if part.p==r.first:
		if state.get("bloom",false):
			state.picked=true
			state.lamps[part.key]=true
			sites._pulse(d,part.p,GOLD,"pickup")
		else:
			# A ruptured wall may have diverted the spring. A mushroom
			# carried in the pack can feed the dry root, never the warehouse.
			var game=d.get_node_or_null("/root/Game")
			if d.cave.solid(r.plug.x,r.plug.y):
				d.hint(clue(r),1.5)
				return
			if not game or game.count("cap",true)<1:
				d.hint("花根干涸  ·  引清水或带一朵灯菇补种",1.7)
				return
			if d.elapsed>r.get("sow_until",-1.0):
				d.hint("泉眼已干  ·  再按 E 用一朵灯菇补种",2.0)
				r.sow_until=d.elapsed+2.0
				return
			game.s.bag.cap-=1
			if game.s.bag.cap==0:game.s.bag.erase("cap")
			_bloom(sites,d,r)
	elif state.get("picked",false):
		sites._pulse(d,part.p,GOLD,"seal")
		sites._open(d,r)
	else:d.hint(clue(r),1.5)

static func _bloom(sites,d,r:Dictionary)->void:
	r.state.bloom=true
	if d.center_of(r.first).distance_squared_to(d.actor)<280*280:
		sites._pulse(d,r.first,TINT[1],"bubble")

static func _clear(cave,a:Vector2i,b:Vector2i)->bool:
	var step:=(b-a).sign()
	var p:=a
	while p!=b:
		if cave.solid(p.x,p.y):return false
		p+=step
	return not cave.solid(b.x,b.y)

static func focused(cave,r:Dictionary)->bool:
	return int(r.state.prisms[0])==2 and int(r.state.prisms[1])==0 and _clear(cave,r.source,r.first) and _clear(cave,r.first,r.second) and _clear(cave,r.second,r.sink)

static func _target(r:Dictionary)->Vector2i:
	return r.second if r.reverse!=r.state.get("struck",false) else r.first

static func tick(sites,d,r:Dictionary)->void:
	match r.mode:
		"pollen":
			if r.state.get("bloom",false) or d.cave.solid(r.plug.x,r.plug.y):return
			var p:Vector2i=r.first
			if d.cave.tile(p.x,p.y)=="water" and d.cave.fluid_level(p.x,p.y)>.07:
				_bloom(sites,d,r)
		"mirror":
			if focused(d.cave,r):sites._open(d,r)
		"fault":
			var target:=_target(r)
			var feet:Vector2=d.actor+d.FOOT
			var center:Vector2=d.center_of(target)+Vector2.DOWN*10
			if not r.area.has_point(d.tile_at(d.actor)):
				r.rise=0.0
				return
			if not d.grounded:
				r.rise=maxf(r.rise,center.y-feet.y)
				return
			var impact:bool=r.rise>=22 and absf(feet.x-center.x)<=10 and absf(feet.y-center.y)<.8
			r.rise=0.0
			if not impact or not d.cave.solid(target.x,target.y+1):return
			sites._pulse(d,target,TINT[0],"break")
			d.view.quake(1.25)
			if r.state.get("struck",false):sites._open(d,r)
			else:r.state.struck=true

static func loot(d,r:Dictionary,p:Vector2)->String:
	if not r.state.open:return ""
	var index:=IDS.find(r.mode)
	d.award(FOOD[index],1,p)
	return "  ·  "+str(HARVEST[index])

static func center(p:Vector2i,cam:Vector2)->Vector2:
	return Vector2(p)*20+Vector2(10,10)-cam

static func paint(c:CanvasItem,cave,cam:Vector2,r:Dictionary,t:float)->void:
	var a:=center(r.first,cam)
	var b:=center(r.second,cam)
	var end:=center(r.doors[-1],cam)
	var on:=int(r.state.open)
	var node:=Vector2(b.x,end.y+7)
	if r.mode=="mirror":Art.link(c,b,node,r.culture,"wire",on,t)
	Art.link(c,node,Vector2(end.x,node.y),r.culture,"wire",on,t)
	match r.mode:
		"fault":
			for tile:Vector2i in [r.first,r.second]:
				var at:=center(tile,cam)+Vector2.DOWN*7
				var lit:bool=r.state.open or (r.state.get("struck",false) and tile!=_target(r))
				var hot:bool=not lit and tile==_target(r)
				var tint:Color=MINT if lit else TINT[0] if hot else Color("745045")
				Art._glow(c,at,19,tint,.38 if hot else .16)
				c.draw_rect(Rect2(at-Vector2(7,2),Vector2(14,2)),tint)
				if hot:
					for j in 2:
						var p:=at-Vector2(0,10+4*j+roundf(1.8*sin(t*5.0)))
						var tri:=PackedVector2Array([p+Vector2(-4,-3),p,p+Vector2(4,-3)])
						c.draw_polyline(tri,INK,3.5)
						c.draw_polyline(tri,GOLD,1.35)
					for j in 6:
						var f:=fposmod(t*.67+j*.318,1)
						Art._spot(c,at+Vector2(sin(32*j+t)*7,-3-19*f),Color(tint,1-f),1.3)
		"pollen":
			_blossom(c,a,0,r.state.get("bloom",false),t)
			_blossom(c,b,1,r.state.open,t)
			if r.state.get("picked",false) and not r.state.open:
				for i in 12:
					var f:=fposmod(i*.239+t*.6,1.0)
					var p:=a.lerp(b,f)-Vector2(0,5+sin(f*PI)*12+sin(i*7+t*4))
					Art._spot(c,p,GOLD,1.6)
		"mirror":
			var source:=center(r.source,cam)
			var sink:=center(r.sink,cam)
			Art._glow(c,source,16,TINT[2],.5)
			Art._glow(c,sink,21,MINT if on else GOLD,.40)
			_gem(c,source,TINT[2],1.0)
			_gem(c,sink,MINT if on else GOLD,1.2)
			if cave.tile(r.shutter.x,r.shutter.y)=="site_wall":
				var ice:=center(r.shutter,cam)
				for j in 4:
					var point:=ice+Vector2(-7+4*j,sin(j*4))
					_gem(c,point,TINT[2],1.12+sin(j*4)*.4)
			for k in 2:
				var pos:=a if k==0 else b
				var prism:=int(r.state.prisms[k])
				var d:=Vector2(1,(prism-1)*r.dir).normalized()*8 if prism!=1 else Vector2(0,8)
				c.draw_circle(pos,10,INK)
				c.draw_circle(pos,9,Color("9e643e"))
				c.draw_arc(pos,9,3.3,5.8,9,Color("ffe594"),1)
				c.draw_circle(pos,7.8,Color("193356"))
				c.draw_arc(pos,7.2,.45,2.4,8,Color("34618c"),1)
				for i in 4:
					var pin:=pos+Vector2.from_angle(PI*.5*i)*8-Vector2.ONE
					Art._spot(c,pin,INK,2.5)
					Art._spot(c,pin,GOLD,1.5)
				c.draw_line(pos-d,pos+d,Color("338cc0"),4)
				c.draw_line(pos-d,pos+d,Color("c8ffff"),1.5)
			var left:=int(r.state.prisms[0])
			var right:=int(r.state.prisms[1])
			_beam(c,cave,cam,r.source,r.first,t)
			if not _clear(cave,r.source,r.first):return
			var axis:=Vector2i(0,1) if left==1 else Vector2i((left-1)*r.dir,0)
			_beam(c,cave,cam,r.first,r.first+axis*(1 if left==1 else 3),t)
			if left!=2 or not _clear(cave,r.first,r.second):return
			axis=Vector2i(r.dir,0) if right==1 else Vector2i(0,right-1)
			_beam(c,cave,cam,r.second,r.second+axis*(1 if right==2 else 3),t)

static func _gem(c:CanvasItem,p:Vector2,tint:Color,scale:float)->void:
	var top:=p+Vector2(-1,-6)*scale
	var low:=p+Vector2(0,6)*scale
	var left:=p+Vector2(-3,-1)*scale
	var right:=p+Vector2(3,-2)*scale
	c.draw_polyline(PackedVector2Array([top,right,low,left,top]),INK,2)
	c.draw_colored_polygon(PackedVector2Array([top,left,low]),tint.darkened(.34))
	c.draw_colored_polygon(PackedVector2Array([top,right,low]),tint)
	c.draw_colored_polygon(PackedVector2Array([top,left,right]),tint.lightened(.43))
	c.draw_line(top,left,Color.WHITE,.8)
	Art._spot(c,p-Vector2(1,2),Color.WHITE)

static func _blossom(c:CanvasItem,p:Vector2,kind:int,lit:bool,t:float)->void:
	var color:Color=TINT[1] if kind==0 else GOLD
	var radius:=4.4 if lit else 2.0
	var bud:=p-Vector2(roundf(sin(t*2+kind)),3)
	c.draw_line(p+Vector2.DOWN*7,bud,Color("253c32"),3.5)
	c.draw_line(p+Vector2.DOWN*7,bud,MINT,1.0)
	for side in [-1,1]:
		var foot:=p+Vector2(0,7)
		var tip:=p+Vector2(side*8,side)
		c.draw_colored_polygon(PackedVector2Array([foot,tip,p+Vector2(side*6,6)]),Color("2f8667"))
		c.draw_line(foot,tip,Color("90de87"),1)
	Art._glow(c,bud,17,color,.36 if lit else .15)
	for i in 6:
		var dir:=Vector2.from_angle(i*TAU/6+t*.22)
		var point:Vector2=bud+dir*radius
		c.draw_circle(point,2.8,INK)
		c.draw_circle(point,2.1,color.lightened(.23) if lit else color.darkened(.43))
		Art._spot(c,point-Vector2.ONE,GOLD if lit else MINT)
	c.draw_circle(bud,2.3,Color("ff964e") if lit else INK)

static func _beam(c:CanvasItem,cave,cam:Vector2,a:Vector2i,b:Vector2i,t:float)->void:
	var head:=a
	var tail:=center(a,cam)
	while head!=b:
		head+=(b-a).sign()
		var target:=center(head,cam)
		if cave.solid(head.x,head.y):
			target-=Vector2((b-a).sign())*10
			_ray(c,tail,target,t)
			break
		_ray(c,tail,target,t)
		tail=target

static func _ray(c:CanvasItem,a:Vector2,b:Vector2,t:float)->void:
	c.draw_line(a,b,Color("488bea63"),4)
	c.draw_line(a,b,TINT[2],1.45)
	c.draw_line(a,b,Color("e1fffe"),.65)
	Art._spot(c,a.lerp(b,fposmod(t*1.6,1.0)),Color.WHITE,1.5)
