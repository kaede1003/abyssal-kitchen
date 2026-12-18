extends RefCounted
## Habitat selection for the moving fauna and the harvestable flora. This
## module never edits a living planet. New ponds are part of its seeded
## geology before the solver starts, and can subsequently drain or be buried.
const Zones=preload("res://game/world/habitats.gd")
const Records=preload("res://game/field/records.gd")
const BODIES:=["植物","地行","漂浮","攀壁","遁地","水生","机械"]
const SURVEY:=[1,11,18,21,31,41,51,72]
const WELLS:=[
	# zone, x, deepest occupied row, fluid. Avoid the five winches, starter
	# gardens and all three introductory monuments.
	[4,40,4,"water"], [5,-5,13,"water"], [6,-16,13,"water"], [8,16,13,"water"],
	[11,16,26,"swamp"], [12,5,26,"swamp"], [10,-4,36,"water"],
	[15,-16,37,"lava"], [9,5,63,"water"], [16,-5,73,"water"], [16,5,73,"water"]
]
const APPROACH:=[0,-10,10,-20,20]


static func nurseries(cave,state:Dictionary) -> void:
	if cave.mainland != null:
		cave.mainland.nurseries(cave)
		return
	# Recreate only springs recorded when this planet was born. Existing
	# saves never receive a fabricated refill or lose an excavated tunnel.
	if not state.has("wild_springs"):
		var springs:Array=[]
		if not state.has("strata") and state.get("tunnels",{}).is_empty():
			for i in range(WELLS.size()):
				var w:Array=WELLS[i]
				# At 73 m the winch has only eleven more tiles available.
				# Keep the last spring on the side clear of the guardian shell.
				if w[0]==16 and signi(w[1])==signi(cave.gate.x):continue
				var natural:=0
				for x in range(w[1]-2,w[1]+3):
					for y in range(w[2]-2,w[2]+1):
						if cave.tile(x,y)==w[3]:natural+=1
				if natural<3:springs.append(i)
			springs.append(-1)
		state["wild_springs"]=springs
	for idx in state.wild_springs:
		if int(idx)<0:
			_underpass(cave)
			continue
		if int(idx)>=WELLS.size():continue
		var w:Array=WELLS[int(idx)]
		_spring(cave,w[1],w[2],w[3])
	# Some seeds flood an entire band. Keep one bank for non-swimmers in
	# each such band. The ledges become normal mineable ground and do not
	# regrow after cutting. A saved plan reproduces the identical formation.
	if not state.has("wild_banks"):
		var banks:Array=[]
		if not state.has("strata") and state.get("tunnels",{}).is_empty():
			var side: int=-signi(cave.gate.x)
			for p in [[-16,17],[16,17],[-15,22],[15,22],[-5,23],[5,34],[16,34],[side*16,48],[-5,60],[side*6,70]]:
				if not _has_bank(cave,p[0],p[1]):
					banks.append(p)
		state["wild_banks"]=banks
	for bank in state.wild_banks:
		var x:=int(bank[0])
		var y:=int(bank[1])
		for u in range(x-1,x+2):
			cave._put(u,y-1,"air")
			cave._put(u,y,"air")
			if not cave.solid(u,y+1):
				cave._put(u,y+1,"rock")
		if not cave.solid(x-2,y):
			cave._put(x-2,y,"rock")


static func _has_bank(cave,x:int,y:int) -> bool:
	var floor_ok:=0
	var wall_ok:=false
	for v in range(y-1,y+3):
		for u in range(x-2,x+3):
			if cave.tile(u,v)!="air":
				continue
			if cave.hardness(u,v+1)>0:floor_ok+=1
			if cave.solid(u-1,v) or cave.solid(u+1,v) or cave.solid(u,v-1):wall_ok=true
			if floor_ok>=2 and wall_ok:return true
	return false


static func _spring(cave,x:int,y:int,kind:String) -> void:
	for dx in range(-2,3):
		var xx:=x+dx
		if absi(dx)<2:
			cave._put(xx,y-2,"air")
			cave._put(xx,y-1,kind)
			cave._put(xx,y,kind)
			if not cave.solid(xx,y+1):cave._put(xx,y+1,"rock")
		else:
			for yy in range(y-1,y+2):
				if not cave.solid(xx,yy):cave._put(xx,yy,"rock")


static func _underpass(cave) -> void:
	# Zone 14 mostly coincides with the sealed guardian room. Keep the
	# wildlife in a maintenance crawlspace below its *intact* bedrock floor.
	var gate:int=cave.gate.x
	var side:=signi(gate)
	for u in range(-8,10):
		var x:=gate+side*u
		cave._put(x,54,"air")
		if u in [3,4,5]:
			cave._put(x,55,"water")
			if not cave.solid(x,56):cave._put(x,56,"rock")
		elif not cave.solid(x,55):
			cave._put(x,55,"rock")


var bins:Array=[]
var avoid:Dictionary={}
var occupied:Array[Vector2i]=[]
var threats:Array[Vector2i]=[]
var seed_id:int
var climate:int
var day:int
var known:Dictionary
var _field
var _native:=0


func reserve(cave,mobs:Array,sky:int,identified:Dictionary,local:=0) -> Array:
	_native=local
	seed_id=cave.seed_id
	climate=sky
	day=cave.day
	known=identified
	_field=cave
	for z in range(17):bins.append([[],[],[],[],[],[],[]])
	if cave.sites:
		for room in cave.sites.rooms:
			var region:Rect2i=room.area
			for x in range(region.position.x,region.end.x):
				for y in range(region.position.y,region.end.y+1):
					avoid[Vector2i(x,y)]=true
	for m in mobs:
		threats.append(Vector2i((m.p/20).floor()))
	var first:int=3-cave.half_width
	var last:int=cave.half_width-2
	var costs:=PackedInt32Array()
	var bypass:=PackedInt32Array()
	for x in range(first,last):
		var shortest:=1000
		var clear:=1000
		for stop:int in cave.stops:
			shortest=mini(shortest,absi(stop-x))
			if absi(stop-cave.gate.x)>9:clear=mini(clear,absi(stop-x))
			elif cave.continental:
				for side in [-10,10]:
					var edge:int=cave.gate.x+side
					clear=mini(clear,absi(stop-edge)+absi(x-edge))
		costs.append(shortest)
		bypass.append(clear)
	for y in range(2,cave.depth):
		for x in range(first,last):
			if cave.solid(x,y):continue
			var p:=Vector2i(x,y)
			if avoid.has(p):continue
			if y>=cave.ceiling and y<=cave.ceiling+9 and absi(x-cave.gate.x)<=9:continue
			if y<=9 and x in cave.stops:continue
			if y<10 and x in [3,4,7,8]:continue
			if cave.continental and y==6 and x in [1,2]:continue
			var left:=costs[x-first]
			if y>cave.ceiling+9 and absi(x-cave.gate.x)<=9:
				left=bypass[x-first]
			if y+left>(cave.depth+22 if cave.continental else 82):continue
			var zone:=Zones.zone_at(x,y,seed_id,climate)
			var kind:String=cave.tile(x,y)
			if kind!="air":
				if cave.fluid_level(x,y)>.55 and (kind!="lava" or zone==15):
					bins[zone][5].append(p)
				continue
			var floor_ok:bool=cave.solid(x,y+1) and not cave.tile(x,y+1).begins_with("site_")
			var sides:bool=cave.solid(x-1,y) or cave.solid(x+1,y)
			if floor_ok:
				bins[zone][0].append(p)
				bins[zone][1].append(p)
				if cave.hardness(x,y+1)>0:
					bins[zone][4].append(p)
			if sides or cave.solid(x,y-1):bins[zone][3].append(p)
			if not floor_ok or not sides:bins[zone][2].append(p)
			if floor_ok or sides or cave.solid(x,y-1):bins[zone][6].append(p)
	var result:Array=[]
	for zone in range(1,17):
		_stock(zone,result)
	_field=null
	return result


func _rank(number:int) -> int:
	var id:="C%03d"%number
	var bonus:=0 if known.has(id) else -60
	if day==1 and number in SURVEY:bonus-=180
	if number==_native:bonus-=250
	# Stagger the rare bloom across four layers. Only one species receives
	# this daily nudge, so other plants still rotate through the same slots.
	if _field.continental and number==[100,150,30,20][posmod(day-1,4)]:bonus-=110
	# First arrival and then every third day favour a hound den. Other
	# residents can still rotate into the six slots of the corruption layer.
	if _field.continental and number==108 and (day-1)%3==0:bonus-=120
	if number==31 and not known.has("P031"):bonus-=120
	# Cycle through all ten inhabitants even if the player never gathers
	# the first species. Seeing one moves its unobserved neighbours forward.
	return bonus+posmod(number-1-(day-1)*3,10)


func _stock(zone:int,out:Array) -> void:
	var order:=range(zone*10-9,zone*10+1)
	order.sort_custom(func(a:int,b:int):return _rank(a)<_rank(b))
	var count:=0
	var budget:=2 if zone in [1,2,3,4,14] else 3
	if _field.continental:
		budget=6
	var chosen:Dictionary={}
	for fallback in range(2):
		for num in order:
			if count>=budget:return
			if chosen.has(num):continue
			var record:Dictionary=Records.db().monsters[num-1]
			var role:=BODIES.find(record.body)
			if role<0:continue
			var cells:Array=bins[zone][role]
			if cells.is_empty():continue
			var best:=Vector2i(-999,0)
			var best_cost:=INF
			var focus:=Zones.anchor(zone,seed_id,climate)
			if _field.continental and count>0:
				var span:int=_field.half_width-18
				focus.x=roundi(float((count+zone)%5-2)*span*.48)
			match num if not _field.continental or num in [1,18] else 0:
				1:focus=Vector2i(-2,6)
				11:focus=Vector2i(11,6)
				18:focus=Vector2i(5,4)
				21:focus=Vector2i(-18,5)
				31:focus=Vector2i(18,6)
				41:focus=Vector2i(-5,13)
				51:focus=Vector2i(-16,13)
				72:focus=Vector2i(16,13)
			# Every penalty in _score is nonnegative. Candidates beyond
			# this lower bound cannot beat the nearest valid platform.
			var priority:bool=(num in SURVEY and day==1) or (num==31 and not known.has("P031"))
			var weight:=.99 if priority else .47
			var bound:=INF
			for p:Vector2i in cells:
				if p.distance_squared_to(focus)>=bound:
					continue
				if _field.continental and num==1 and day==1 and p==Vector2i(-2,6):
					best=p
					break
				var score:=_score(p,focus,num,role,fallback>0)
				if score<best_cost:
					best=p
					best_cost=score
					bound=(score/weight)*(score/weight)
			if best.x==-999:continue
			chosen[num]=true
			var side:=0
			if role==3:
				side=-1 if _field.solid(best.x-1,best.y) else (1 if _field.solid(best.x+1,best.y) else 2)
			var variant:=absi(hash(Vector3i(num,seed_id,day)))%10000
			out.append({"id":record.id,"x":best.x,"y":best.y,"side":side,"phase":variant})
			occupied.append(best)
			count+=1


func _score(p:Vector2i,focus:Vector2i,num:int,role:int,relaxed:bool) -> float:
	if role==5 and (num==145)!=(_field.tile(p.x,p.y)=="lava"):return INF
	var priority:bool=(num in SURVEY and day==1) or (num==31 and not known.has("P031"))
	var score:=p.distance_to(focus)*(.99 if priority else .47)
	score+=absi(hash(Vector3i(p.x,p.y,seed_id+num*931+day*53)))%1024*(.00058 if priority else .0037)
	if p.x in _field.stops:score+=5.2
	if num==_native:
		# Keep the day-one workbench and its escape paths safe. Favour a
		# broad open shelf well clear of the winches and elite chambers.
		if p.y<14:return INF
		for shaft in _field.stops:
			if absi(shaft-p.x)<5:score+=24.0
		for den in _field.mainland.elites:
			if den.distance_squared_to(p)<81:score+=35.0
		for side in [-1,1]:
			for step in [1,2]:
				var x:int=p.x+side*step
				if _field.solid(x,p.y):score+=8.0
				if num==78 and not _field.solid(x,p.y+1):score+=15.0
		if num==39 and _field.solid(p.x,p.y-1):score+=14.0
	if num==108 and _field.continental:
		for shaft in _field.stops:
			if absi(p.x-shaft)<4:score+=13.0
		for side in [-1,1]:
			for step in [1,2]:
				var x:int=p.x+side*step
				if _field.solid(x,p.y) or not _field.solid(x,p.y+1):score+=6.0
	if role==3 and not _field.solid(p.x-1,p.y) and not _field.solid(p.x+1,p.y):score+=1.9
	if role==2 and _field.solid(p.x,p.y+1):score+=1.6
	if role in [1,4,6] and _field.solid(p.x-1,p.y) and _field.solid(p.x+1,p.y):score+=2.9
	for q in occupied:
		var dist:=p.distance_squared_to(q)
		if dist<(9 if relaxed else 24):return INF
		if dist<36:score+=1.3
	for q in threats:
		if absi(q.y-p.y)>3 or absi(q.x-p.x)>3:continue
		var dist:=p.distance_squared_to(q)
		if dist==0 and not relaxed:return INF
		if dist==0:score+=7.0
		elif dist<=2:score+=.5 if priority else 3.0
		elif dist<8:score+=.77
	return score
