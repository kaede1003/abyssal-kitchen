extends RefCounted
## The relay is a trail through the physical cave. Never persist references
## to rooms, the current dive, or a generated answer in the player's journal.
const Art=preload("res://game/field/ruin_art.gd")
const Planet=preload("res://game/field/planet_sites.gd")
const NAMES:=["","荧苔引光","沉岩刻盘","赤砂封骨","藤心传种","暗河量泉","潮汐鸣贝",
	"风托浮孢","霜镜解冻","深渊听潮","鸣晶和弦","蕈暗灭灯","毒泽净滤","磁极逆转","齿轮咬合","熔炉分压","星核倒谱"]
const COLORS:=[Color("6affcb"),Color("ffbe4f"),Color("e794ff")]
const LIVE:=Color("6effc5")
const DARK:=Color("17182b")
const WARM:=Color("ffe498")
const POINTS:=["一","二","三"]
const PERM:=[[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0],[0,1,2]]

static func prepare(cave,world:Dictionary,saved:Dictionary)->void:
	var area:=int(world.get("district",0))
	if area<1 or area>23 or not cave.continental or saved.has("trail") or saved.retrofitted:return
	var theme:=clampi(world.get("theme",1),1,16)
	var options:Array=[]
	for entry in saved.layout:
		if entry[0]>2 and not entry[0] in Planet.NATIVE:options.append(entry)
	if options.size()<3:return
	options.sort_custom(func(a,b):return a[2]<b[2] if a[2]!=b[2] else a[1]<b[1])
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(cave.seed_id,area,4721))
	# Replace the east winch tutorial with the local puzzle. Pick three
	# deeper waypoints, preserving the native vault and starter shrine.
	var ids:=["R002"]
	for fraction in [.25,.57,.87]:
		var index:=clampi(roundi(fraction*(options.size()-1))+rng.randi_range(-1,1),0,options.size()-1)
		ids.append("R%03d"%options[index][0])
	var styles:=[theme]
	while styles.size()<4:
		var style:=rng.randi_range(1,16)
		if not style in styles:styles.append(style)
	saved.trail={}
	for j in 4:
		saved.trail[ids[j]]={"type":styles[j],"variant":rng.randi_range(0,119),"order":j}

static func report(world:Dictionary)->Dictionary:
	var data:Dictionary=world.get("sites",{})
	var states:Dictionary=data.get("progress",{})
	var result:={"solved":0,"looted":0,"cleared":0,"complete":false,"next":"","hint":"","ids":[]}
	for state in states.values():
		if state.get("open",false):result.solved+=1
		if state.get("looted",false):result.looted+=1
	if world.get("district",0)<=0:return result
	var trail:Dictionary=data.get("trail",{})
	if trail.is_empty():
		result.next="R002"
		result.hint="回响碑 · 东 20 井，向右入厅"
		return result
	result.ids.resize(4)
	for id in trail:result.ids[int(trail[id].order)]=id
	for id in result.ids:
		if states.get(id,{}).get("open",false):
			result.cleared+=1
		elif result.next.is_empty():
			result.next=id
			for p in data.layout:
				if int(p[0])!=int(id.substr(1)):continue
				result.hint="%s · %s %d 格 · 深 %d m"%[NAMES[int(trail[id].type)],"东" if p[1]>0 else "西",absi(p[1]),Game.depth_meters(int(p[2])+7)]
				break
	result.complete=result.cleared==4
	if result.complete:result.hint="四碑共鸣  ·  矿道回响已连通"
	return result

static func install(layout,r:Dictionary)->void:
	var v:int=r.station.variant
	var kind:int=r.station.type
	r.notes=PERM[v%6].duplicate()
	r.phase=0.0
	r.charge=0.0
	r.tone=0
	r.caps=[]
	for i in 3:layout._piece(2+2*i,6,"lever")
	layout._piece(1,4,"tablet","memory")
	var s:Dictionary=r.state
	if not s.has("step"):s.step=0
	match kind:
		1,11,13:
			r.flips={1:[3,6,4],11:[1,3,6],13:[3,7,6]}[kind]
			r.goal=0 if kind==11 else 7
			if not s.has("lit"):
				# Start one valid scramble away from the target, never with
				# disconnected or unreachable bulbs.
				s.lit=r.goal
				for j in (3 if v%4==0 else 2):s.lit^=r.flips[r.notes[j]]
		2,14,15:
			r.gear={2:[[1,0],[0,1]],14:[[1,1],[0,1]],15:[[1,-1],[-1,2]]}[kind]
			r.goal=[1+v%3,1+v/3%3]
			if not s.has("dials"):s.dials=[0,0]
		3,8:
			# Fragile layers are real blocks, drilled by the normal tool.
			# A previously blasted seal can still be read at its pedestal.
			for i in 3:
				layout._piece(2+2*i,4,"wall","cap"+str(i))
				r.caps.append(r["cap"+str(i)])
			if kind==3:r.notes.resize(2)
		4,7:
			if v%2:r.notes=[2,1,0]
			else:r.notes=[0,1,2]
			if not s.has("left"):s.left=0.0
		5,12:
			r.capacity=[5,3] if kind==5 else [3,5]
			r.goal=(2 if v%2 else 4) if kind==5 else (1 if v%2 else 2)
			if not s.has("cups"):s.cups=[0,0]
		6,9:
			r.period=3.6 if kind==6 else 2.85
			if kind==6:r.notes.resize(2)
		16:
			r.notes.append(r.notes[0])

static func _tune(r:Dictionary)->String:
	var order:PackedStringArray=[]
	for n in r.notes:order.append(POINTS[n])
	if r.station.type==16:order.reverse()
	return "、".join(order)

static func clue(r:Dictionary)->String:
	var s:Dictionary=r.state
	if s.open:return "已共鸣"
	match int(r.station.type):
		1:return "全部点亮  ·  每盏连带下一盏反转"
		11:return "熄灭菌灯  ·  每盏连带前一盏反转"
		13:return "全亮导通  ·  同时反转相邻两极"
		2,14,15:
			var rule:String={2:"各进一格",14:"首轮带动两轮",15:"一升一降，二退一进二"}[int(r.station.type)]
			return "对准金线 %d、%d  ·  %s，三复位"%[r.goal[0],r.goal[1],rule]
		3,8:
			var target:int=r.notes[s.step]
			return "凿开第%s座上方的%s，按 E 唤醒"%[POINTS[target],"砂封" if r.station.type==3 else "冰封"]
		4,7:
			if s.step==0:return "在第%s株取种，沿花粉飘动的方向传递"%POINTS[r.notes[0]]
			if s.step==1 and r.station.type==7:return "在中间花苞上方跳起，让风托住孢子"
			return "趁花粉仍亮，在第%s株授粉"%POINTS[r.notes[s.step]]
		5,12:
			var a:="左" if r.dir>0 else "右"
			var b:="右" if r.dir>0 else "左"
			return "%s罐留 %d 滴  ·  一加满，二%s倒%s，三清%s"%[a,r.goal,a,b,b]
		6,9:return "第%s枚  ·  白针进入金色潮窗时按 E"%POINTS[r.notes[s.step]]
		10:return "依谱奏响  ·  "+_tune(r)
		16:return "从末尾倒奏  ·  "+_tune(r)
	return ""

static func tip(world:Dictionary,r:Dictionary,part:Dictionary)->String:
	if r.state.open:return report(world).hint if part.kind!="chest" else "石门已开  ·  靠近按 E 取宝"
	var i:int=r.switches.find(part.p)
	var title:String=NAMES[int(r.station.type)]
	if i>=0:title+="  ·  "+POINTS[i]+"  E"
	if r.station.type in [5,12]:title+="  ·  现存 %d、%d 滴"%r.state.cups
	if part.kind=="chest":return "回响碑尚未共鸣  ·  绕路取宝不计解谜\n"+clue(r)
	return title+"\n"+clue(r)

static func _miss(sites,d,r:Dictionary,index:int,message:String)->void:
	sites._pulse(d,r.switches[index],Color("ff804d"),"deny")
	d.hint(message,1.65)

static func _tone(sites,d,r:Dictionary,index:int)->void:
	r.charge=.46
	r.tone=index
	sites._pulse(d,r.switches[index],COLORS[index],["tea","clue","bell"][index])

static func _advance(sites,d,r:Dictionary,index:int)->void:
	_tone(sites,d,r,index)
	r.state.step+=1
	if r.state.step==r.notes.size():sites._open(d,r)

static func _pour(r:Dictionary,index:int)->void:
	var cups:Array=r.state.cups
	match index:
		0:cups[0]=r.capacity[0]
		1:
			var amount:=mini(cups[0],r.capacity[1]-cups[1])
			cups[0]-=amount
			cups[1]+=amount
		2:cups[1]=0

static func in_window(r:Dictionary)->bool:
	var phase:float=fposmod(r.phase+float(r.station.variant%5)*.16,r.period)/r.period
	return phase>=.36 and phase<=.67

static func use(sites,d,r:Dictionary,part:Dictionary)->void:
	var index:int=r.switches.find(part.p)
	if index<0:return
	var s:Dictionary=r.state
	var kind:int=r.station.type
	match kind:
		1,11,13:
			s.lit^=r.flips[index]
			_tone(sites,d,r,index)
			if s.lit==r.goal:sites._open(d,r)
		2,14,15:
			if index==2:s.dials=[0,0]
			else:
				for j in 2:s.dials[j]=posmod(s.dials[j]+r.gear[index][j],4)
			_tone(sites,d,r,index)
			if s.dials==r.goal:sites._open(d,r)
		5,12:
			_pour(r,index)
			_tone(sites,d,r,index)
			if s.cups[0]==r.goal:sites._open(d,r)
		_:
			if r.notes[s.step]!=index:
				if kind in [10,16]:
					s.step=0
					_miss(sites,d,r,index,"失谐  ·  从第一声重来")
				else:_miss(sites,d,r,index,clue(r))
				return
			if kind in [3,8]:
				var p:Vector2i=r.caps[index]
				if d.cave.solid(p.x,p.y):
					_miss(sites,d,r,index,clue(r))
					return
			elif kind in [4,7]:
				if kind==7 and s.step==1:
					d.hint(clue(r),1.65)
					return
				s.left=6.5
			elif kind in [6,9] and not in_window(r):
				_miss(sites,d,r,index,"潮窗未合  ·  等白针划入金光")
				return
			_advance(sites,d,r,index)

static func tick(sites,d,r:Dictionary,dt:float)->void:
	r.charge=maxf(0,r.charge-dt)
	var s:Dictionary=r.state
	if r.station.type in [6,9]:
		r.phase=fposmod(r.phase+dt,r.period)
	if not r.station.type in [4,7] or s.step==0:return
	s.left=maxf(0,s.left-dt)
	var p:Vector2=d.center_of(r.switches[1])
	if s.left<=0:
		s.step=0
		if p.distance_squared_to(d.actor)<180*180:d.hint("花粉散去  ·  可重新取种",1.4)
	elif r.station.type==7 and s.step==1 and not d.grounded:
		var offset:Vector2=p-d.actor
		if absf(offset.x)<14 and offset.y>=18 and offset.y<=50:
			_advance(sites,d,r,1)
			s.left=6.5

static func finish(d,r:Dictionary)->void:
	r.charge=0.0
	var info:=report(d.cave._world)
	if info.complete:
		# Only _open calls us, and only once per latch. Full bags put
		# this find into a real return cache at the last activated altar.
		d.hint(info.hint,3.5)
		d.award("relic",1,d.actor)
		for p in r.switches:d.view.ring(d.center_of(p),LIVE,28,.48)
	else:d.hint("回响所指  ·  "+info.hint,3.5)

static func _pip(c:CanvasItem,q:Vector2,i:int,col:Color)->void:
	for n in i+1:
		var p:=q+Vector2(n*3-i*1.5-1,-1)
		Art._spot(c,p-Vector2.ONE,DARK,4)
		Art._spot(c,p,col,2)

static func _base(c:CanvasItem,p:Vector2,i:int,col:Color)->void:
	var pt:=p+Vector2(-9,5)
	c.draw_rect(Rect2(pt,Vector2(18,5)),DARK)
	c.draw_rect(Rect2(pt+Vector2(1,0),Vector2(16,1)),Color("eaa26f"))
	c.draw_rect(Rect2(pt+Vector2(2,2),Vector2(14,2)),Color("675369"))
	for x in [-6,6]:
		c.draw_rect(Rect2(p+Vector2(x-1,1),Vector2(2,6)),Color("915b49"))
		Art._spot(c,p+Vector2(x-1,1),WARM,2)
	_pip(c,p+Vector2.DOWN*7,i,col)

static func _dial(c:CanvasItem,p:Vector2,angle:float,tide:bool,goal:int,col:Color)->void:
	# The handle stays at ground level. Its face sits above the chef's
	# hat so the active beat can still be read while pressing the handle.
	c.draw_rect(Rect2(p+Vector2(-3,-19),Vector2(6,24)),DARK)
	c.draw_rect(Rect2(p+Vector2(-2,-18),Vector2(4,23)),Color("80564a"))
	c.draw_rect(Rect2(p+Vector2(-1,-18),Vector2(1,22)),WARM)
	for h in [-12,0]:
		c.draw_rect(Rect2(p+Vector2(-4,h-1),Vector2(8,4)),DARK)
		c.draw_rect(Rect2(p+Vector2(-3,h),Vector2(6,2)),col)
	p-=Vector2(0,26)
	c.draw_circle(p,10,DARK)
	c.draw_arc(p,9,0,TAU,18,Color("d18b58"),1.2)
	c.draw_circle(p,7.5,Color("243245"))
	var center:=0.0 if tide else goal*.5*PI-PI*.5
	c.draw_arc(p,7,center-(.28*PI if tide else .32),center+(.34*PI if tide else .32),10,WARM,2)
	for n in 4:Art._spot(c,p+Vector2.from_angle(n*TAU/4)*9-Vector2.ONE,col,1.5)
	c.draw_line(p,p+Vector2.from_angle(angle)*7,Color.WHITE,1.6)
	c.draw_circle(p,2,col)

static func _vessels(c:CanvasItem,a:Vector2,r:Dictionary,t:float)->void:
	var col:=Color("7fdcff") if r.station.type==5 else Color("b2e87f")
	var origin:=a+Vector2(0,-17)
	var end:=origin+Vector2(80*r.dir,0)
	c.draw_line(origin,end,DARK,6)
	c.draw_line(origin,end,Color("915b49"),3)
	for i in 3:
		var top:=origin+Vector2(40*r.dir*i,0)
		c.draw_line(top,top+Vector2.DOWN*17,DARK,5)
		c.draw_line(top,top+Vector2.DOWN*17,Color("bc804e"),2)
		Art._spot(c,top-Vector2.ONE,WARM,2)
	for j in 2:
		var bottom:=a+Vector2((18+24*j)*r.dir,-19)
		var h:float=r.capacity[j]*4
		c.draw_rect(Rect2(bottom-Vector2(8,h+2),Vector2(16,h+4)),DARK)
		c.draw_rect(Rect2(bottom-Vector2(7,h+1),Vector2(14,h+2)),Color("58868e"))
		c.draw_rect(Rect2(bottom-Vector2(6,h),Vector2(12,h)),Color("192746"))
		for n in r.capacity[j]:
			var point:=bottom-Vector2(6,n*4+4)
			if n<r.state.cups[j]:
				c.draw_rect(Rect2(point,Vector2(12,4)),col.darkened(.18+.08*sin(n+t)))
				Art._spot(c,point+Vector2(2,1),col.lightened(.54),1.5)
			c.draw_rect(Rect2(point-Vector2(2,0),Vector2(4,1)),Color.WHITE)
		if j==0:
			var mark:=bottom-Vector2(10,r.goal*4)
			c.draw_rect(Rect2(mark-Vector2(0,1),Vector2(20,2)),WARM)
		if r.state.cups[j]:Art._glow(c,bottom-Vector2(0,6),15,col,.28)

static func paint(c:CanvasItem,cave,cam:Vector2,r:Dictionary,t:float)->void:
	var a:=Planet.center(r.switches[0],cam)
	var last:=Planet.center(r.doors[-1],cam)
	var s:Dictionary=r.state
	var kind:int=r.station.type
	var wire:=a+Vector2(0,8)
	Art.link(c,wire,Vector2(last.x,wire.y),r.culture,"wire",int(s.open),t)
	if kind in [5,12]:_vessels(c,a,r,t)
	if kind in [10,16]:
		# The score is read by matching carved pips, even without colour.
		var margin:=a-Vector2(0,40)
		for i in r.notes.size():
			var k:int=r.notes[r.notes.size()-1-i if kind==16 else i]
			var point:=margin+Vector2(r.dir*i*14,0)
			c.draw_rect(Rect2(point-Vector2(7,5),Vector2(14,10)),DARK)
			c.draw_line(point-Vector2(7,5),point+Vector2(7,-5),WARM,1)
			_pip(c,point,k,COLORS[k])
			if i==(s.step if kind==10 else r.notes.size()-1-s.step):
				c.draw_line(point+Vector2(-4,5),point+Vector2(4,5),LIVE,1.6)
	if kind in [4,7] and not s.open:
		var from:=Planet.center(r.switches[r.notes[0]],cam)
		var to:=Planet.center(r.switches[r.notes[-1]],cam)
		for j in 11:
			var f:=fposmod(j*.168+t*.41,1)
			var point:=from.lerp(to,f)-Vector2(0,6+sin(PI*f)*(28 if kind==7 else 12))
			Art._spot(c,point,Color(WARM,.55 if s.step==0 else 1.0),1.5)
		if s.step:
			var line:=a+Vector2(-r.dir*7,-39)
			c.draw_line(line,line+Vector2(94*r.dir,0),DARK,4)
			c.draw_line(line,line+Vector2(94*r.dir*s.left/6.5,0),WARM,2)
	for i in 3:
		var p:=Planet.center(r.switches[i],cam)
		var col:Color=LIVE if s.open else COLORS[i]
		var active:bool=not s.open and r.notes[s.step]==i
		var glow:float=.25+.08*sin(t*3+i)
		if i==r.tone and r.charge>0:glow+=r.charge
		Art._glow(c,p,18,col,glow)
		match kind:
			1,11,13:
				var lit:bool=(s.lit & (1<<i))!=0
				var lamp:Color=LIVE if lit else Color("67537d")
				if kind==11 and lit:lamp=Color("f978ff")
				if kind==13 and lit:lamp=Color("81e3ff")
				if lit:Art._glow(c,p-Vector2(0,3),22,lamp,.53)
				c.draw_line(p,p-Vector2(0,4),Color("ffe0b9"),2)
				for side in [-1,1]:
					var leaf:=p+Vector2(6*side,-4)
					c.draw_line(p,leaf,DARK,5)
					c.draw_line(p,leaf,lamp.darkened(.4),3)
					Art._spot(c,leaf-Vector2.ONE,lamp,2)
				Planet._gem(c,p-Vector2(0,7+sin(t*3+i)),lamp,1.18)
				if lit:
					for j in 4:
						var f:=fposmod(t*.62+j*.31,1.0)
						Art._spot(c,p+Vector2(sin(j*5+t)*5,-10-16*f),Color(lamp,1-f),1.6)
			2,14,15:
				if i<2:_dial(c,p,s.dials[i]*PI/2-PI/2,false,r.goal[i],col)
				else:
					c.draw_circle(p,6,DARK)
					c.draw_arc(p,4,-PI*.2,TAU*.6,12,col,1.2)
					Art._spot(c,p+Vector2(-4,-3),col,2)
			3,8:
				var cap:Vector2i=r.caps[i]
				if cave.solid(cap.x,cap.y):
					var q:=Planet.center(cap,cam)
					# Short linked chains hang from the recessed backplate,
					# not the ceiling which may already have been drilled out.
					c.draw_rect(Rect2(q+Vector2(-8,-23),Vector2(16,4)),DARK)
					for side in [-1,1]:
						for j in 4:
							var link:=q+Vector2(6*side,-21+3*j)
							c.draw_rect(Rect2(link-Vector2(1,1),Vector2(3,4)),DARK)
							c.draw_rect(Rect2(link,Vector2(1+j%2,3)),Color("b08562"))
						Art._spot(c,q+Vector2(6*side-1,-22),WARM,2)
					for k in 3:Planet._gem(c,q+Vector2((k-1)*5,sin(k)*3),WARM if kind==3 else Color("89eaff"),1.15-.16*k)
				else:Art._glow(c,p,18,LIVE,.47)
				Planet._gem(c,p-Vector2(0,3),WARM if active else col,.9)
				if active:
					var marker:=p+Vector2(0,-21+sin(t*4)*2)
					c.draw_polyline(PackedVector2Array([marker-Vector2(3,-3),marker,marker+Vector2(3,3)]),WARM,2)
			4,7:
				Planet._blossom(c,p,1 if active else 0,s.open or active,t)
			6,9:
				if active:
					var phase:float=fposmod(r.phase+float(r.station.variant%5)*.16,r.period)/r.period
					_dial(c,p,(phase-.5)*TAU,true,0,LIVE if in_window(r) else col)
				else:Planet._gem(c,p-Vector2(0,3),col,.84)
			_:
				for j in 3:
					var h:=float(6+(i+j)%3*2)
					var q:=p+Vector2((j-1)*4,3)
					c.draw_line(q,q-Vector2(0,h),DARK,5)
					c.draw_line(q,q-Vector2(0,h),col.darkened(.38),3)
					Art._spot(c,q-Vector2(1,h),col,2)
				if r.charge>0 and r.tone==i:
					var f:float=r.charge/.46
					c.draw_arc(p-Vector2(0,10),8+10*(1-f),-2.8,-.34,18,Color(col,f),1.6)
		_base(c,p,i,col)
