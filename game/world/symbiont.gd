extends RefCounted
## A single native symbiont. Only the compass bearing is visible through
## untouched rock. Ore, chests and the minimap keep their real fog state.
const COLORS:=[Color("b8fa93"),Color("73e3ff"),Color("e1b2ff"),Color("ffb676")]
const BENEFIT:=["嗅出 7 米内的蓝晶、芯片与遗物","浸入清水 1.5 秒后补氧 12 秒并充满喷气，每潜两次",
	"灯声探出 36 米内的遗迹宝箱和遗失包","远近交替命中，2 秒内的追击威力提升 25%"]
var kind:=-1
var age:=0.
var charge:=0.
var spent:=0
var hand:=-1
var period:=0.
var destination:=Vector2.INF


func setup(index:int,state:Dictionary)->void:
	kind=index
	charge=state.get("charge",0.)
	spent=state.get("spent",0)
	hand=state.get("hand",-1)
	age=state.get("age",0.)


func packed()->Dictionary:
	if kind==1:return {"charge":charge,"spent":spent}
	if kind==3 and age>0.:return {"hand":hand,"age":age}
	return {}


static func valid(index:int,state:Variant)->bool:
	if not state is Dictionary:return false
	if state.is_empty():return true
	if state.size()!=2:return false
	if index==1:
		if not state.get("spent") is int or state.spent not in [0,1,2]:return false
		return (state.get("charge") is float or state.get("charge") is int) and state.charge>=0 and state.charge<1.5
	if index==3:
		if not state.get("hand") is int or state.hand not in [0,1]:return false
		return (state.get("age") is float or state.get("age") is int) and state.age>0 and state.age<=2.
	return false


func _sniff(d)->void:
	var center:Vector2i=d.tile_at(d.actor)
	var best:=140.*140.
	destination=Vector2.INF
	for y in range(maxi(0,center.y-7),center.y+8):
		if d.field_kit and y>d.field_kit.cap:break
		for x in range(center.x-7,center.x+8):
			if d.cave.tile(x,y) not in ["crystal","chip","relic"]:continue
			var p:Vector2=d.center_of(Vector2i(x,y))
			var dist:=p.distance_squared_to(d.actor)
			if dist<best:
				best=dist
				destination=p


func lamp(d)->void:
	if kind!=2 or age>3.:return
	age=4.
	destination=Vector2.INF
	var best:=720.*720.
	# Prefer wreckage the crew dropped before revealing a treasure trail.
	for entry in d.caches:
		if entry.kind!="lost":continue
		var p:Vector2=d.cache_pos(entry)
		if p.distance_squared_to(d.actor)<best:
			best=p.distance_squared_to(d.actor)
			destination=p
	if not destination.is_finite() and d.cave.sites:
		for room in d.cave.sites.rooms:
			if room.state.looted:continue
			var p:Vector2=d.center_of(room.chest)
			if p.distance_squared_to(d.actor)<best:
				best=p.distance_squared_to(d.actor)
				destination=p
	d.view.ring(d.actor,COLORS[kind],65,.48)
	Sound.fx("seal" if destination.is_finite() else "bubble")


func combo(ranged:bool)->bool:
	return kind==3 and age>0 and hand!=int(ranged)


func strike(d,ranged:bool,p:Vector2)->void:
	if kind!=3:return
	if combo(ranged):
		d.view.ring(p,COLORS[kind],23,.22)
		d.view.burst(p,COLORS[kind],7,65.)
	hand=int(ranged)
	age=2.


func tick(d,dt:float)->void:
	if kind<0 or d.recovering:return
	age=maxf(0.,age-dt)
	if kind==0:
		period-=dt
		if period<=0.:
			period=.25
			_sniff(d)
	elif kind==1 and spent<2:
		if d.intake!="water" or d.exposure!="water":
			charge=0.
			return
		charge+=dt
		if charge>=1.5:
			charge=0.
			spent+=1
			d.jet_fuel=d.JET_CAPACITY
			var gain:=minf(12.,d.air_max-d.oxygen)
			d.oxygen+=gain
			d.view.ring(d.actor,COLORS[kind],29,.4)
			d.hud.float_text(d.actor+Vector2.UP*14,"浪鳍  +%d s"%roundi(gain),COLORS[kind])
			Sound.fx("bubble")


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if kind<0 or d.recovering or d.hp<=0:return
	var tone:Color=COLORS[kind]
	var p:Vector2=d.actor-cam
	if kind==0 or (kind==2 and age>0):
		if not destination.is_finite():return
		var delta:Vector2=destination-d.actor
		if delta.length()<19.:return
		var a:=delta.normalized()
		for j in 3:
			var r:float=18.+fposmod(t*15+j*4.,12.)
			var q:Vector2=(p+r*a).round()
			c.draw_rect(Rect2(q-Vector2.ONE,Vector2(4,4)),Color("08102a8a"))
			c.draw_rect(Rect2(q,Vector2(2,2)),Color(tone,1.-(r-18.)/16.))
	elif kind==1 and charge>0.:
		c.draw_arc(p,14,0,TAU*charge/1.5,20,tone,1.)
	elif kind==3 and age>0.:
		for i in 3:
			var q:Vector2=(p+Vector2(-d.facing*(10+i*2),-10+sin(5*t)+i)).round()
			c.draw_rect(Rect2(q,Vector2(2,4-i)),Color(tone,minf(1.,age*2.)))
