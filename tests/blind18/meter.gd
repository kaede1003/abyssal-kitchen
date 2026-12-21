extends RefCounted
## Write-only telemetry. The policy receives no reference to this object.
const Layers:=preload("res://game/world/habitats.gd")
var bands:=[]
var initial:=PackedByteArray()
var walked:={}
var samples:=[]
var rides:=[]
var prepared:=false
var boss_encounters:=0
var major:=false
var hp:float
var oxygen:float
var min_hp:float
var initial_hp:float
var initial_oxygen:float
var pos:Vector2
var supplies:Dictionary
var damage:=0.
var drain:=0.
var width:=0
var bottom:=0
var previous_mined:=0
var cooldown:=0.
var shot_frames:=0
var attacks:=0
var shot_broken:=0
var up_frames:=0
var up_contact:=0
var up_broken:=0
var peak_rope:=0.
var start_count:=0
var total:Dictionary


func _row()->Dictionary:
	return {"area":0,"new":0,"prior":0,"walked":0,"lo":null,"hi":null,"walk":0.,"straight":0,
		"dig":0,"contact":0,"broken":0,"frames":0,"riding":0,"horizontal_contact":0,"horizontal_broken":0}


func begin(d)->void:
	major=d.major_combat()
	boss_encounters=int(major)
	initial=d.seen.duplicate()
	hp=d.hp
	initial_hp=hp
	min_hp=hp
	oxygen=d.oxygen
	initial_oxygen=oxygen
	supplies=Game.s.consumables.duplicate()
	pos=d.actor
	width=d.cave.width
	bottom=d.cave.depth
	cooldown=d.strike_cooldown
	previous_mined=Game.s.stats.get("mined",0)
	for depth in range(0,bottom,20):
		var row:=_row()
		row.start=depth
		row.end=mini(depth+19,bottom-1)
		bands.append(row)
	total=_row()
	total.lo=pos.x
	total.hi=pos.x
	start_count=initial.slice(width,width*bottom).count(1)
	_snapshot(d)


func _snapshot(d)->void:
	var revealed:int=d.seen.slice(width,width*bottom).count(1)-start_count
	samples.append([total.frames,d.depth,total.straight,total.contact,total.broken,walked.size(),revealed,
		(total.hi-total.lo)/20.,d.hp,d.oxygen,(d.actor.x-d.rope.anchor.x)/20.])


func _log_wind(d,riding:bool)->void:
	var wind=d.get("current")
	if wind==null:return
	# Post-step position, before any mission interaction consumes the aid.
	if wind.get("prepared"):prepared=true
	var active:bool=wind.riding()
	if not riding and not active:return
	var offset:float=(d.actor.x-d.rope.anchor.x)/20.
	var point:=[total.frames,offset,d.depth]
	if not riding:
		rides.append({"enter":point,"exit":[],"max_x":absf(offset)})
	var last:Dictionary=rides.back()
	last.max_x=maxf(last.max_x,absf(offset))
	if not active:last.exit=point


func sample(d,a:Dictionary,riding:bool)->void:
	# Count rising edges of the actual boss-combat flag. The route never
	# presses the summon key. No hostile entity or position is inspected.
	var fighting:bool=d.major_combat()
	if fighting and not major:boss_encounters+=1
	major=fighting
	var band:Dictionary=bands[clampi(d.depth-1,0,bottom-1)/20]
	var cell:Vector2i=d.tile_at(d.actor)
	if cell.y>0 and cell.y<bottom:walked[cell.y*width+cell.x+d.cave.half_width]=true
	damage+=maxf(0.,hp-d.hp)
	drain+=maxf(0.,oxygen-d.oxygen)
	hp=d.hp
	min_hp=minf(min_hp,hp)
	oxygen=d.oxygen
	peak_rope=maxf(peak_rope,d.rope.length/20.)
	# A key held during reload or a dry click isn't a discharge. Only
	# a successful attack sets the cooldown afresh in advance().
	var shot:Vector2=a.get("shot",Vector2.ZERO)
	if not shot.is_zero_approx():
		shot_frames+=1
		if d.strike_cooldown>cooldown:attacks+=1
	cooldown=d.strike_cooldown
	var aim:Vector2=a.get("mine",Vector2.ZERO)
	var mined:int=Game.s.stats.get("mined",0)
	var delta:=mined-previous_mined
	# The fixture uses the hitscan pulse gun. Shooting and drilling
	# are mutually exclusive, so broken walls are charged to one input.
	if not shot.is_zero_approx() and aim.is_zero_approx():shot_broken+=delta
	if aim==Vector2.UP:
		up_frames+=1
		if d.drill_part>0. or delta>0:up_contact+=1
		up_broken+=delta
	previous_mined=mined
	for b in [total,band]:
		b.walk+=absf(pos.x-d.actor.x)/20.
		b.lo=d.actor.x if b.lo==null else minf(d.actor.x,b.lo)
		b.hi=d.actor.x if b.hi==null else maxf(d.actor.x,b.hi)
		b.frames+=1
		if riding:b.riding+=1
		if not aim.is_zero_approx():
			b.dig+=1
			if not a.get("steer",0) and absf(aim.x)<.01 and aim.y>0.:
				b.straight+=1
				if d.drill_part>0. or delta>0:b.contact+=1
				b.broken+=delta
			elif absf(aim.x)>absf(aim.y):
				if d.drill_part>0. or delta>0:b.horizontal_contact+=1
				b.horizontal_broken+=delta
	_log_wind(d,riding)
	pos=d.actor
	if total.frames%30==0:_snapshot(d)


func results(d)->Dictionary:
	if total.frames%30:_snapshot(d)
	# The whole canvas, even unexcavated rock. Exclude only the surface
	# and bottom boundary, as in the M17 foraging survey.
	var habitats:=[]
	for zone in range(1,17):
		habitats.append({"zone":zone,"area":0,"new":0,"prior":0,"walked":0})
	var seed_id:int=Game.cave_seed()
	for y in range(1,bottom):
		var band:Dictionary=bands[y/20]
		for j in width:
			var i:=y*width+j
			var zone:=Layers.zone_at(j-d.cave.half_width,y,seed_id,Game.s.climate)
			for b in [total,band,habitats[zone-1]]:
				b.area+=1
				if initial[i]:b.prior+=1
				elif d.seen[i]:b.new+=1
				if walked.has(i):b.walked+=1
	for b in bands+[total]:
		b.span=0. if b.hi==null else (b.hi-b.lo)/20.
		b.erase("hi")
		b.erase("lo")
	total.merge({"depth":d.depth,"deepest":d.deepest,"hp":d.hp,"min_hp":min_hp,"oxygen":d.oxygen,
		"initial_hp":initial_hp,"initial_oxygen":initial_oxygen,"damage":damage,"drain":drain,
		"rope":d.rope.length/20.,"peak_rope":peak_rope,"rope_limit":d.rope.max_length/20.,
		"med":supplies.med-Game.s.consumables.med,"air":supplies.air-Game.s.consumables.air,
		"up_frames":up_frames,"up_contact":up_contact,"up_broken":up_broken,
		"shot_frames":shot_frames,"attacks":attacks,"shot_broken":shot_broken,"weapon":Game.s.weapon,
		"boss_encounters":boss_encounters,"rides":rides,"prepared":prepared,"bag":Game.s.bag.duplicate(),"bands":bands,"habitats":habitats,"samples":samples})
	return total
