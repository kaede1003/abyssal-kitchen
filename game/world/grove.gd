extends RefCounted
## A plant bed can shelter a native species. Guardians are ordinary live
## monsters, saved once by the fauna system. The trap belongs to its flower
## and uses the same local-day ledger as harvesting.
const PETS:=["","crab","mole","mole","bat","slime","crab","bat","mole","slime","bat","slime","slime","golem","golem","golem","bat"]
const PET_NAMES:={"crab":"啃叶蟹","mole":"护根鼹","bat":"授粉蝠","slime":"蜜沼团","golem":"荆棘傀儡"}
const MINT:=Color("96f2ab")
const GOLD:=Color("ffcc67")
const ROSE:=Color("ff6e7e")
const WINDUP:=1.1
const RADIUS:=27.0
var guards:Dictionary={}
var traps:Dictionary={}
var _plants:Dictionary={}


func setup(d,flora)->void:
	if not d.cave.continental:return
	var ledger:Dictionary=Game.s.world.life
	traps=ledger.get("pods",{})
	ledger.pods=traps
	var first:bool=not ledger.has("colonies")
	for plant in d.life.actors:
		if plant.kind!=0 or plant.spec.rank<3:continue
		_plants[plant.id]=plant
		if first:
			traps[plant.id]={"state":"closed"}
			if plant.spec.rank==4:
				_spawn(d,plant.home,int(plant.spec.zone),plant.id,true)
	if first:
		# One host group per thriving biome. The claimant must be well
		# outside the surface landing lanes and away from named encounters.
		var hosts:Dictionary={}
		for stem in flora.plants:
			if stem.form<28 or stem.habitat in hosts or stem.cell.y<11:continue
			if absi(stem.cell.x)<26 or stem.habitat not in [1,3,4,5,6,7,8,10,11,12,13,15,16]:continue
			if stem.form>=30 and not flora._occupied.has(stem.cell+Vector2i.RIGHT):continue
			if _spawn(d,stem.cell,stem.habitat,"root"+str(stem.key),false):
				hosts[stem.habitat]=true
		ledger.colonies=true
	for m in d.fauna.mobs:
		if m.has("grove"):guards[m.grove]=m


func _spawn(d,home:Vector2i,zone:int,id:String,champion:bool)->bool:
	var cave=d.cave
	var kind:String=PETS[zone]
	var offsets:=[2,-2,3,-3,1,-1]
	if home.x%2==0:offsets.reverse()
	for dx in offsets:
		for dy in [0,-1,1]:
			var spot:=home+Vector2i(dx,dy)
			if cave.tile(spot.x,spot.y)!="air":continue
			if kind!="bat" and not cave.solid(spot.x,spot.y+1):continue
			if cave.sites and cave.sites.pieces.has(spot):continue
			if spot.y>=cave.ceiling-2 and absi(spot.x-cave.gate.x)<13:continue
			if not d.rope.clear(d.center_of(home),d.center_of(spot),Vector2.ONE):continue
			var legal:=true
			for stop:int in cave.stops:
				if absi(spot.x-stop)<=(0 if champion else 2):
					legal=false
					break
			if not legal:continue
			for p:Vector2i in cave.mainland.points+cave.mainland.elites:
				if p.distance_squared_to(spot)<64:
					legal=false
					break
			if not legal:continue
			for mob in d.fauna.mobs:
				if d.center_of(spot).distance_squared_to(mob.p)<(32*32 if champion else 64*64):
					legal=false
					break
			if not legal:continue
			var m:Dictionary=d.fauna.add(kind,spot)
			m.grove=id
			m.guard_bloom=champion
			m.rematch=true
			if champion:
				m.total=roundi(m.total*2.35)
				m.hp=m.total
				m.damage_scale*=1.25
				m.attack_speed*=1.14
			return true
	return false


func rouse(d,id:String)->void:
	var m:Dictionary=guards.get(id,{})
	if m.is_empty() or m.hp<=0 or m.wake:return
	m.rematch=false
	m.wake=true
	m.cool=.5
	m.alert=2.4
	m.track_x=d.actor.x
	m.track_y=d.actor.y
	d.view.ring(m.p,GOLD if m.guard_bloom else MINT,14,.32)
	d.hud.float_text(m.p+Vector2.UP*15,("精英 · " if m.guard_bloom else "")+PET_NAMES[m.kind],GOLD if m.guard_bloom else MINT)


func warning(m:Dictionary)->String:
	var pod:Dictionary=traps.get(m.id,{})
	var body:Dictionary=guards.get(m.id,{})
	if not body.is_empty() and body.hp>0:return "护花精英  ·  击退或引离花丛\n"
	if not pod.is_empty() and pod.state!="open":return "带刺花萼  ·  触发后离开红圈\n"
	return ""


func defend(d,m:Dictionary)->bool:
	var pod:Dictionary=traps.get(m.id,{})
	if pod.is_empty():return false
	rouse(d,m.id)
	if pod.state=="closed":
		pod.state="primed"
		pod.timer=WINDUP
		pod.x=d.actor.x
		pod.y=d.actor.y
		d.view.ring(d.actor,ROSE,RADIUS,.32)
		d.hud.float_text(m.p+Vector2.UP*14,"荆刺",ROSE)
		Sound.fx("charge")
	if pod.state=="primed":return true
	var body:Dictionary=guards.get(m.id,{})
	if not body.is_empty() and body.hp>0 and body.p.distance_to(m.p)<72 and d.fauna._visible(body.p,m.p):
		if d.hint_time<.1:d.hint("护花精英尚在附近")
		return true
	return false


func tick(d,dt:float)->void:
	for id in traps:
		var pod:Dictionary=traps[id]
		if pod.state!="primed":continue
		pod.timer=maxf(0,pod.timer-dt)
		if pod.timer>0:continue
		pod.state="open"
		var mark:=Vector2(pod.x,pod.y)
		d.view.ring(mark,ROSE,RADIUS,.21)
		d.view.burst(mark,GOLD,12,68)
		Sound.fx("break")
		if d.actor.distance_squared_to(mark)<=RADIUS*RADIUS and d.fauna._visible(d.actor,mark):
			d.hurt(12,mark,"花萼荆刺")


func paint(c:CanvasItem,cam:Vector2,t:float)->void:
	var box:=Rect2(cam-Vector2(28,28),Vector2(536,326))
	for id in guards:
		var m:Dictionary=guards[id]
		if m.hp<=0 or not box.has_point(m.p):continue
		var pos:Vector2=(m.p-cam+Vector2(0,-14+roundf(sin(t*4)))).round()
		var col:=GOLD if m.guard_bloom else MINT
		for side in [-1,1]:
			c.draw_line(pos,pos+Vector2(side*4,-3),Color("102333"),3)
			c.draw_line(pos,pos+Vector2(side*4,-3),col,1.6)
		if m.guard_bloom:c.draw_rect(Rect2(pos-Vector2(1,0)+Vector2.UP*5,Vector2(2,5)),GOLD)
	for id in traps:
		if not _plants.has(id):continue
		var pod:Dictionary=traps[id]
		var m:Dictionary=_plants[id]
		if pod.state=="primed":
			var point:=Vector2(pod.x,pod.y)-cam
			var size:float=RADIUS*pod.timer/WINDUP
			c.draw_circle(point,RADIUS,Color(ROSE,.12))
			c.draw_arc(point,RADIUS,0,TAU,28,ROSE,1.1)
			for n in 12:
				var v:=Vector2.from_angle(TAU*n/12.0)
				c.draw_line(point+v*size,point+v*(size+4),GOLD,1.3)
		if not m.awake or not box.has_point(m.p) or pod.state=="open":continue
		for j in 5:
			var unit:=Vector2.from_angle(TAU*j/5+t*.65)
			c.draw_rect(Rect2((m.p-cam+unit*12).round(),Vector2(1.5,1.5)),ROSE)
