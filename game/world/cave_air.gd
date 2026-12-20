extends RefCounted
## Vents and active gas sources live in the planet snapshot. The connected
## air volume is derived, so a freshly dug wall changes the path of a cloud.
const Biomes=preload("res://game/world/habitats.gd")
const Laws=preload("res://game/world/planet_laws.gd")
const Kit=preload("res://game/core/outfit.gd")
const Art=preload("res://game/world/air_art.gd")
const REACH:=33.0
const STEP:=.18
const DIRECTIONS:=[Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]
var vents:Array=[]
var sources:Array=[]
var gas:Dictionary={}
var steam:Dictionary={}
var fish:Array[Dictionary]=[]
var shoals:Dictionary={}
var active:=false
var poisoned:=false
var corrosion:=0
var liquid_contact:=false
var filtering:=false
var filling:=false
var rate:=1.0
var _delay:=0.0
var _dose:=0.0
var _vent_check:=0.0
var _near:Array=[]
var _state:Dictionary={}
var _springs:Dictionary={}
var _frame:=0
var _bank:={}
var _camera:=Vector2i(-999,-999)

func setup(d)->void:
	active=true
	_springs={}
	var world:Dictionary=Game.s.world
	if not world.has("air"):
		world.air={"wells":[],"sources":[],"day":d.cave.day,"dose":0.0}
		if d.cave.continental:_seed_vents(d,world.air.wells)
	_state=world.air
	vents=_state.wells
	sources=_state.sources
	if _state.day!=d.cave.day:
		for v in vents:v.left=v.capacity
		sources.clear()
		_state.day=d.cave.day
		_state.dose=0.0
	if not d.cave.laws.is_empty():
		var stored:Variant=_state.get("springs")
		if not stored is Dictionary or stored.get("day",0)!=d.cave.day:
			_state.springs={"day":d.cave.day}
		_springs=_state.springs
		# Missing per-day caches are safe to regenerate, never touch
		# the persistent collection stamp during a hot reload.
		for part in ["bank","cuts","spills","launch"]:
			if not _springs.get(part) is Dictionary:_springs[part]={}
	_dose=_state.dose
	_rebuild(d.cave)

func _seed_vents(d,output:Array)->void:
	var cave=d.cave
	var taken:={}
	for creature in d.life.actors:taken[creature.home]=true
	for m in d.fauna.mobs:taken[d.tile_at(m.p)]=true
	for p in d.harvest.beds:taken[p]=true
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(1834,cave.seed_id))
	# Stratified sampling keeps oxygen stops spread along each horizontal
	# corridor. Leave the central shafts clear so refuelling takes a detour.
	for row in range(15,cave.depth-2,21):
		for column in range(-cave.half_width+19,cave.half_width,44):
			var x:=clampi(column+rng.randi_range(-8,8),-cave.half_width+4,cave.half_width-4)
			var best:=Vector2i.ZERO
			var score:=999.0
			for j in range(row-7,mini(cave.depth-1,row+9)):
				for i in range(x-13,x+14):
					if absi(i)>cave.half_width-2 or cave.stops.has(i):continue
					var p:=Vector2i(i,j)
					if taken.has(p) or cave.tile(i,j)!="air" or cave.tile(i,j-1)!="air":continue
					if cave.tile(i,j+1) not in ["rock","dense","stone"]:continue
					if cave.solid(i-1,j) and cave.solid(i+1,j):continue
					if absi(i-cave.gate.x)<13 and j>=cave.ceiling-3:continue
					var crowded:=false
					for store in d.shops.sites:
						if absi(i-store.x)<=4 and absi(j-store.y)<=3: crowded=true
					for site in cave.law_sites:
						if absi(i-site.cell.x)<=5 and absi(j-site.cell.y)<=4:crowded=true
					if crowded:continue
					var rank:=absf(j-row)*1.3+absf(i-x)+rng.randf()
					if rank<score:
						score=rank
						best=p
			if best==Vector2i.ZERO:continue
			var capacity:=42+best.y/4
			if cave.laws.get("current",-1)==2:capacity*=2
			output.append({"x":best.x,"y":best.y,"left":capacity,"capacity":capacity})
			taken[best]=true

static func cell(v:Dictionary)->Vector2i:
	return Vector2i(v.x,v.y)

static func usable(cave,v:Dictionary)->bool:
	return cave.tile(v.x,v.y)=="air" and cave.solid(v.x,v.y+1)

func tip(d,p:Vector2i)->String:
	if not d.cave.laws.is_empty():
		var local:=Laws.tip(d.cave,p)
		if not local.is_empty():return local
	for v in vents:
		if p==cell(v) and usable(d.cave,v):
			return "造氧口  ·  靠近补给   %d / %d"%[ceili(v.left),v.capacity] if v.left>0 else "造氧口  ·  次日恢复"
	return ""

func _fill(d,dt:float)->void:
	filling=false
	_vent_check-=dt
	if _vent_check<=0:
		_near.clear()
		_vent_check=.32
		for v in vents:
			if v.left>0 and d.actor.distance_squared_to(d.center_of(cell(v)))<96*96:_near.append(v)
	for v in _near:
		if v.left<=0 or not usable(d.cave,v):continue
		var pos:Vector2=d.center_of(cell(v))
		if d.actor.distance_to(pos)>REACH or not d.rope.clear(d.actor,pos,Vector2.ONE):continue
		var qty:=minf(22.0*dt,minf(v.left,d.air_max-d.oxygen))
		if qty<=0.0:continue
		d.oxygen+=qty
		v.left=maxf(0.0,v.left-qty)
		filling=true
		break

func remember(home:Vector2i,pos:Vector2,t:float,src:Rect2)->void:
	shoals[home]={"p":pos,"at":t,"src":src}

func _spawn_fish(p:Vector2,texture:Texture2D,src:Rect2,size:Vector2)->void:
	if fish.size()>=32:fish.pop_front()
	fish.append({"p":p,"age":0.0,"size":size,"texture":texture,"src":src})

func _taint(d,p:Vector2i)->void:
	if d.life:
		for i in range(d.life.actors.size()-1,-1,-1):
			var m:Dictionary=d.life.actors[i]
			if m.kind!=5 or m.no==145:continue
			if m.home!=p and (not m.awake or d.tile_at(m.p)!=p):continue
			if not m.slot.get("freshwater",true):continue
			_spawn_fish(m.p if m.awake else d.center_of(p),d.life.Wildlife.ATLAS,m.src,m.size)
			d.life.poisoned(i)
	for q in [p,p+Vector2i.LEFT,p+Vector2i.RIGHT]:
		if not shoals.has(q):continue
		var record:Dictionary=shoals[q]
		if d.elapsed-record.at>.22:continue
		if q==p or d.tile_at(record.p)==p:
			_spawn_fish(record.p,preload("res://game/world/undersky.gd").WING,record.src,Vector2(12,8))
			shoals.erase(q)

func _emit(p:Vector2i,toxic:bool)->void:
	for s in sources:
		if s.toxic==toxic and cell(s).distance_squared_to(p)<=4:
			s.left=48.0 if toxic else 2.8
			return
	if sources.size()>=24:
		var oldest:=0
		for i in sources.size():
			if sources[i].left<sources[oldest].left:oldest=i
		if not toxic and sources[oldest].toxic:return
		sources.remove_at(oldest)
	sources.append({"x":p.x,"y":p.y,"toxic":toxic,"age":0.0,"left":48.0 if toxic else 2.8})
	_delay=0.0

func events(d,list:Array)->void:
	if not active:return
	for e in list:
		if e[0] not in ["taint","fume","steam"]:continue
		var p:=Vector2i(e[1]%d.cave.width-d.cave.half_width,e[1]/d.cave.width)
		if e[0]=="taint":
			_taint(d,p)
			continue
		_emit(p,e[0]=="fume")
		if d.actor.distance_squared_to(d.center_of(p))<175*175:
			d.view.burst(d.center_of(p),Color("caff85") if e[0]=="fume" else Color("c8ecff"),7,43)

func _rebuild(cave)->void:
	gas.clear()
	steam.clear()
	for s in sources:
		var origin:=cell(s)
		var field:=gas if s.toxic else steam
		var limit:=minf(6.4 if s.toxic else 4.8,1.6+s.age*3.8)
		var queue:Array[Vector2i]=[origin]
		var visited:={origin:0}
		var index:=0
		while index<queue.size():
			var p:=queue[index]
			index+=1
			var cost:int=visited[p]
			if cave.tile(p.x,p.y)=="air":
				var density:=minf(1.0,s.left/2.0)*clampf(1.2-cost/(limit+1.0),.13,1.0)
				field[p]=maxf(float(field.get(p,0)),density)
			for delta:Vector2i in DIRECTIONS:
				var q:=p+delta
				if q.y<0 or q.y>=cave.depth or absi(q.x)>=cave.half_width:continue
				if cave.solid(q.x,q.y):continue
				# Gas bubbles through a pool, and only hurts in breathable space.
				if cave.fluid_level(q.x,q.y)>.4 and delta!=Vector2i.UP:continue
				var next:=cost+(3 if delta==Vector2i.DOWN else 1)
				if next>limit or next>=visited.get(q,100):continue
				visited[q]=next
				queue.append(q)

func _advance(d,dt:float)->void:
	for i in range(fish.size()-1,-1,-1):
		var f:=fish[i]
		f.age+=dt
		if f.age>4.0:
			fish.remove_at(i)
			continue
		var pos:Vector2=f.p
		if d.cave.fluid_at(pos+Vector2.UP*3.0) in ["water","swamp"]:
			f.p.y-=dt*10.0
		elif d.cave.fluid_at(pos)=="air" and not d.cave.solid(floori(pos.x/20),floori((pos.y+3)/20)):
			f.p.y+=dt*38.0
	for i in range(sources.size()-1,-1,-1):
		var s:Dictionary=sources[i]
		s.left-=dt
		s.age+=dt
		if s.left<=0:sources.remove_at(i)
	_delay-=dt
	if _delay<=0:
		_delay=STEP
		_rebuild(d.cave)
	_frame+=1
	if _frame%120==0:
		for q in shoals.keys():
			if d.elapsed-shoals[q].at>.3:shoals.erase(q)

func tick(d,dt:float)->void:
	if not active or d.recovering or d.hp<=0:return
	_advance(d,dt)
	_fill(d,dt)
	if not _springs.is_empty():Laws.tick(d,self,dt,_springs,Kit.level(Game.s,"rod")>0)
	var cell_at:Vector2i=d.tile_at(d.actor-Vector2(0,3))
	var ambient:=false
	if d.field_kit and not d.fauna.boss_active:
		ambient=Kit.danger(Biomes.zone_at(cell_at.x,cell_at.y,d.cave.seed_id,Game.s.climate),cell_at.y)=="mask"
	liquid_contact=d.cave.continental and (d.intake=="swamp" or d.exposure=="swamp")
	var cloud:bool=not d.submerged and gas.has(cell_at)
	poisoned=liquid_contact or (not d.submerged and (cloud or ambient))
	var rank:=Kit.level(Game.s,"mask")
	filtering=poisoned and rank>0
	corrosion=0
	if liquid_contact:
		corrosion=Kit.POISON[rank]
		if d.intake!="swamp":corrosion=ceili(.5*corrosion)
	if cloud:corrosion=maxi(corrosion,Kit.FUME[rank])
	elif ambient and not d.submerged and rank==0:corrosion=maxi(corrosion,6)
	if corrosion>0:
		_dose+=dt
		if _dose>=1.0:
			_dose-=1.0
			d.corrosion(corrosion,"毒水侵蚀" if liquid_contact else "毒雾侵蚀")
	else:
		_dose=maxf(0.0,_dose-dt*.45)
	_state.dose=_dose

func paint(c:CanvasItem,d,cam:Vector2,t:float)->void:
	if not active:return
	if not _springs.is_empty():Laws.paint(c,d,cam,t,_springs,gas)
	for v in vents:
		var p:Vector2=d.center_of(cell(v))-cam
		if not Rect2(-24,-36,528,344).has_point(p) or not usable(d.cave,v):continue
		Art.vent(c,p.round(),t,float(v.left)/v.capacity if v.left>0 else 0.0)
	for f in fish:Art.corpse(c,f.p-cam,f)
	# Restrict ambient mist to open cells in the actual toxic habitat.
	var origin:=Vector2i((cam/20).floor())
	if d.field_kit and not d.fauna.boss_active:
		if origin!=_camera:
			_bank.clear()
			_camera=origin
			for y in range(maxi(20,origin.y-1),mini(d.cave.depth,origin.y+16)):
				for x in range(origin.x-1,origin.x+26):
					if Kit.danger(Biomes.zone_at(x,y,d.cave.seed_id,Game.s.climate),y)=="mask":
						_bank[Vector2i(x,y)]=.41
		Art.mist(c,d.cave,cam,t,_bank,true)
	Art.mist(c,d.cave,cam,t,gas,true)
	Art.mist(c,d.cave,cam,t,steam,false)
