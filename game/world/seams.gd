extends RefCounted
## Procedural seams in the *playable* slice. Plan after voids, shrines and
## waterways have been cut. A lens may colour existing solid rock, never
## fill a hollow or replace a lock. Each orebody occupies a connected patch.
##
## Early supplies are attached to the roots and shoulders of the same
## formations as ordinary minerals. A ration is a member of a seam, not a
## second randomly placed cell. The winch column itself never regrows.
const AXES:=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
const STOPS:=[-20,-10,0,10,20]
const CUP:=Rect2i(3,3,6,12)
const MATERIALS:=["stone","ore","crystal","cap","spice","eel","chip","relic"]
const FIELDS:=[
	# Number of starts, upper/lower horizon, min/max area, radial spread,
	# renewal interval. Richer rocks are found deeper.
	["ore",34,8,75,7,17,.37,0],["stone",28,8,75,7,16,.4,0],
	["crystal",27,15,78,6,14,.36,0],["cap",16,10,37,4,7,.24,0],
	["spice",11,12,40,3,6,.20,0],["eel",11,13,68,3,5,.14,0],
	["chip",8,25,75,2,3,.11,0],["relic",9,24,76,2,4,.18,0]
]
# Relative abundance, first depth (5m/tile in continental mode), area range and preferred host biomes.
# Birth depth is absolute so a shuffled upper biome cannot grant late ore.
const STRATUM_DEPTH_FLOORS := {
	"stone": 20, "ore": 20, "cap": 20,
	"spice": 120, "eel": 300,
	"crystal": 340, "chip": 800, "relic": 1200,
}
# [kind, abundance, min_row, max_row, min_area, max_area, preferred host biomes]
const DISTRICTS:=[
	["crystal",22,68,350,5,13,[5,8,10,13,16]],
	["chip",14,160,385,2,4,[10,13,14,15]],
	["relic",13,240,392,2,4,[9,11,14,16]],
	["eel",10,60,190,3,5,[5,6,9]],
	["spice",12,24,160,3,6,[3,4,7,15]],
	["cap",14,4,80,3,7,[1,4,7,12]],
	["ore",24,4,300,6,14,[2,3,13,15]],
	["stone",20,4,220,6,14,[1,2,5,8,14]]
]
var mine
var rng:=RandomNumberGenerator.new()
var strata:=FastNoiseLite.new()
var blocks:Dictionary={}
var margin:Dictionary={}

func generate(field)->void:
	mine=field
	margin.clear()
	var seed_key:int=mine.relief_seed if mine.relief_seed>0 else mine.seed_id
	rng.seed=hash(Vector2i(seed_key,56539))
	strata.seed=absi(seed_key%2147483629)
	strata.frequency=.038
	strata.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	strata.fractal_octaves=2
	mine._gardens.clear()
	# The old stop and lake builders reserve solid ledges. Re-use their
	# real profiles without inheriting the old single-cell decorations.
	for i in mine._grid.size():
		if mine._grid[i] in MATERIALS:mine._grid[i]="rock"
	if field.continental and field.relief_seed>0:
		_regional()
		mine=null
		return
	for j in mine.stops.size():
		var origin:int=mine.stops[j]
		var quay:Vector2i=mine._nurseries[j]
		_port(origin,quay.y+1)
	_foundry()
	for j in mine.stops.size():
		var origin:int=mine.stops[j]
		var quay:Vector2i=mine._nurseries[j]
		_provisions(origin,quay.y+1)
	for strand in FIELDS:
		if not field.continental:
			_range(strand)
		else:
			var size:float=float(field.width*field.depth)/(97.0*80.0)
			var band:Array=strand.duplicate()
			band[1]=roundi(float(strand[1])*size*.74)
			band[3]=mini(field.depth-2,roundi(float(strand[3])*field.depth/80.0))
			_range(band)
	mine=null

func _index(p:Vector2i)->int:
	return p.y*mine.width+mine.half_width+p.x

func _rock(p:Vector2i,soft:=false)->bool:
	if absi(p.x)>=mine.half_width-1 or p.y<1 or p.y>=mine.depth or CUP.has_point(p):return false
	var matter:String=mine._grid[_index(p)]
	return matter=="rock" or (soft and matter=="dense")

func _stamp(p:Vector2i,type:String,renew:int)->void:
	var i:=_index(p)
	mine._grid[i]=type
	if renew>0 and (not p.x in mine.stops or p.y>40):mine._gardens[i]=renew
	for d in AXES:margin[p+d]=true

func _vein_tile(x:int,y:int,type:String,renew:int)->bool:
	var p:=Vector2i(x,y)
	if not _rock(p,true):return false
	_stamp(p,type,renew)
	return true

func _port(x:int,bed:int)->void:
	# A low copper lens sits in the shoulder of the winch, opposite a
	# mycelium mat. The entry hole exposes the flank of both deposits.
	var hand:=1 if rng.randf()<.5 else -1
	if x==0:hand=-1
	if x==10:hand=1
	_vein_tile(x,1,"cap",0)
	_vein_tile(x,2,"ore",0)
	for i in [1,2]:
		_vein_tile(x+i*hand,1,"ore",1)
		_vein_tile(x+i*hand,2,"ore",1)
		_vein_tile(x-i*hand,1,"cap",1)
	var skirt:=rng.randf()
	if skirt<.84:_vein_tile(x+3*hand,1,"ore",1)
	if skirt>.29:_vein_tile(x+3*hand,2,"ore",1)
	var shoot:=rng.randi_range(1,2)
	_vein_tile(x-hand*shoot,2,"cap",1)
	if x!=0 and x!=10 and rng.randf()<.42:_vein_tile(x-hand*3,1,"cap",1)
	# A thick, faceted slab rather than a horizontal necklace.
	var lean:=-hand if rng.randf()<.42 else hand
	if x==0:lean=-1
	if x==10:lean=1
	_vein_tile(x,bed,"stone",0)
	_vein_tile(x+lean,bed,"stone",1)
	_vein_tile(x+lean*2,bed,"stone",1)
	_vein_tile(x+lean,bed+1,"stone",1)
	if rng.randf()<.65:_vein_tile(x+lean*2,bed+1,"stone",1)
	if rng.randf()<.37:_vein_tile(x-lean,bed,"stone",1)

func _foundry()->void:
	# Three different grades of maintenance metal in the sealed chamber's
	# lower access tunnel. Leave the spring and the guardian floor intact.
	for j in 3:
		for k in 3:
			var dx:int=[-7,-3,6][j]+k
			_vein_tile(mine.gate.x+signi(mine.gate.x)*dx,mine.ceiling+11,["ore","stone","crystal"][j],2)

# An irregular, tilted ellipse is the potential field of a deposit.
# A second softer centre pulls a lobe off the main body. Each expansion
# chooses the best exposed rock *around the entire cluster*, so successive
# layers fill in pockets rather than drawing long right-angle corridors.
func _lens(start:Vector2i,axis:Vector2,n:int,rect:Rect2i,strict:bool,girth:float)->Array[Vector2i]:
	var used:Dictionary={start:true}
	var patch:Array[Vector2i]=[start]
	var frontier:Dictionary={}
	var side:=axis.orthogonal()
	var ratio:=rng.randf_range(.39,.64)+girth*.46
	var center:=Vector2(start)+axis*rng.randf_range(-.3,.6)+side*rng.randf_range(-.3,.3)
	var bulge:=Vector2(rng.randf_range(.8,1.7),rng.randf_range(-1.25,1.25))
	var cell:=start
	for step in range(1,n):
		for d:Vector2i in AXES:
			var q:=cell+d
			if used.has(q):continue
			if frontier.has(q):
				frontier[q]-=.62
				continue
			if not rect.has_point(q) or (strict and margin.has(q)) or not _rock(q):continue
			var r:=Vector2(q)-center
			var uv:=Vector2(r.dot(axis)*ratio,r.dot(side))
			var potential:=minf(uv.length_squared(),(uv-bulge).length_squared()+1.42)
			var noise:=strata.get_noise_2d(q.x*5.1,q.y*5.1)
			frontier[q]=potential+noise*.72+rng.randf_range(-.38,.38)
		if frontier.is_empty():break
		var least:=INF
		var next:=cell
		for q:Vector2i in frontier:
			if frontier[q]<least:
				least=frontier[q]
				next=q
		if least>n*.78+1.0:break
		cell=next
		patch.append(cell)
		used[cell]=true
		frontier.erase(cell)
	return patch

func _local(x:int,kind:String,low:int,high:int,n:int,cycle:int)->Array[Vector2i]:
	# Search a solid native strip near this winch. Prefer wall contact for
	# organisms and interior rock for mineral deposits. Never build bridges.
	var roots:Array[Vector2i]=[]
	var center:=rng.randi_range(low,high)
	for y in range(low,high+1):
		for xx in range(x-3,x+4):
			var at:=Vector2i(xx,y)
			# Start off the central shaft, so the first tile is a
			# renewable bud even when the rest of the vein crosses it.
			if xx!=x and _rock(at):roots.append(at)
	var scored:Array=[]
	var organic:=kind in ["spice","eel","cap"]
	for cell in roots:
		var near:bool=margin.has(cell)
		var edge:=0.0
		for v:Vector2i in AXES:
			var value:String=mine.tile(cell.x+v.x,cell.y+v.y)
			if value in ["water","swamp"] and kind=="eel":edge+=5
			elif value=="air" and organic:edge+=.7
		var rank:=edge-absf(cell.y-center)*.18+rng.randf()
		if near:rank-=.78
		scored.append([rank,cell])
	scored.sort_custom(func(a,b):return a[0]>b[0])
	var best:Array[Vector2i]=[]
	var bounds:=Rect2i(x-4,maxi(4,low-2),9,high-maxi(4,low-2)+4)
	for j in mini(14,scored.size()):
		var p:Vector2i=scored[j][1]
		var angle:=rng.randf_range(-.62,.62)
		if p.x>x:angle+=PI
		var path:=_lens(p,Vector2.from_angle(angle),n,bounds,false,.29)
		if path.size()>=maxi(2,n-1):
			best=path
			break
		if path.size()>best.size():best=path
	if best.size()<2:
		# Some fissures are wider than a whole side pocket. Widen only the
		# search in depth, never the outline of the host rock. Rank pairs
		# by distance from the intended horizon to avoid random flecks.
		best.clear()
		var cost:=1e6
		for y in range(5,19 if kind!="chip" else 28):
			for dx in [-2,2,-1,1,-3,3]:
				var p:=Vector2i(x+dx,y)
				if not _rock(p,true):continue
				for a:Vector2i in AXES:
					if not _rock(p+a,true):continue
					var rank:=absf(y-center)+float(margin.has(p))*.6+float(p.x+a.x==x)*.7
					if rank<cost:
						best=[p,p+a]
						cost=rank
	for p in best:_stamp(p,kind,cycle)
	return best

func _provisions(x:int,bed:int)->void:
	var crop:=_local(x,"spice",bed+1,13,rng.randi_range(3,5),1)
	var crystal:=_local(x,"crystal",bed+1,17,rng.randi_range(4,6),2)
	var veins:=[crop,crystal]
	for spec in [["eel",10,18,3,2],["relic",12,18,2,3],["chip",19,27,2,3]]:
		var pair:=_local(x,spec[0],spec[1],spec[2],spec[3],spec[4])
		if pair.is_empty():
			# A wide fissure sometimes leaves room for only a thin seam.
			# Trim the outer layers, preserving a connected pair at the
			# root. Only plain rock was used for the outer layers.
			for vein in veins:
				while vein.size()>2:
					var p:Vector2i=vein.pop_back()
					mine._grid[_index(p)]="rock"
					mine._gardens.erase(_index(p))
			pair=_local(x,spec[0],spec[1],spec[2],2,spec[4])
		veins.append(pair)

func _range(spec:Array)->void:
	var mat:String=spec[0]
	var edge:int=mine.half_width-1
	var all:=Rect2i(-edge,maxi(4,int(spec[2])-3),edge*2+1,mini(mine.depth-1,int(spec[3])+5)-maxi(4,int(spec[2])-3)+1)
	for j in int(spec[1]):
		var size:=rng.randi_range(int(spec[4]),int(spec[5]))
		for k in 10:
			var p:=Vector2i(rng.randi_range(1-edge,edge-1),rng.randi_range(spec[2],spec[3]))
			if p.y<30 and absi(p.x)<24:continue
			if not _rock(p) or margin.has(p):continue
			var strike:float=strata.get_noise_2d(p.x*.5,p.y*.5)*1.41
			if rng.randf()<.20:strike+=1.2
			if rng.randf()<.5:strike+=PI
			var cluster:=_lens(p,Vector2.from_angle(strike),size,all,true,float(spec[6]))
			if cluster.size()<int(spec[4]):continue
			for q in cluster:_stamp(q,mat,spec[7])
			break

# A crystal outcrop or ancient part is valuable enough to leave the rope
# for. Restrict the complete lens to one side of the nearest well. Leave
# the occasional common material in the drilling path to invite a detour.
func _regional()->void:
	var home:int=mine.stops.find(0)
	_port(0,mine._nurseries[home].y+1)
	_foundry()
	# A first glimpse below the nursery. Later blue outcrops follow widely
	# spaced contacts with independent depth and direction along each bank.
	_blue_contact(0,true)
	for side:int in [-1,1]:
		var x:=rng.randi_range(26,47)
		while x<mine.half_width-3:
			_blue_contact(side*x,false)
			x+=rng.randi_range(33,56)
	var scale:float=float(mine.width*mine.depth)/(97.*80.)
	for spec in DISTRICTS:
		var count:=roundi(float(spec[1])*scale)
		for j in count:
			_prospect(spec)


func _bank(p:Vector2i,bounds:Rect2i)->Rect2i:
	var left:=bounds.position.x
	var right:=bounds.end.x
	for well:int in mine.stops:
		if well<p.x:left=maxi(left,well+2)
		else:
			right=mini(right,well-1)
			break
	return Rect2i(left,bounds.position.y,right-left,bounds.size.y)


func _blue_contact(center:int,first:bool)->void:
	if first:
		var seed_key:int=mine.relief_seed if mine.relief_seed>0 else mine.seed_id
		var side:=-1 if (seed_key%2)!=0 else 1
		center=side*clampi(absi(center) if absi(center)>=26 else 32,26,44)
	var min_depth:=48 if first else rng.randi_range(68,92)
	var span:=10
	var bounds:=Rect2i(maxi(center-9,1-mine.half_width),min_depth,19,span)
	var options:Array[Vector2i]=[]
	var exposed:Array[Vector2i]=[]
	for x in range(bounds.position.x,mini(bounds.end.x,mine.half_width)):
		if x in mine.stops or x-1 in mine.stops or x+1 in mine.stops:continue
		for y in range(min_depth,bounds.end.y):
			var p:=Vector2i(x,y)
			if not _rock(p) or margin.has(p):continue
			options.append(p)
			if mine.tile(x,y-1) in ["air","water"]:exposed.append(p)
	var best:Array[Vector2i]=[]
	for trial in mini(36,options.size()):
		var pool:=exposed if trial<6 and exposed.size()>0 else options
		var origin:=pool[rng.randi_range(0,pool.size()-1)]
		var axis:=Vector2.from_angle(rng.randf_range(-.58,.58))
		var patch:=_lens(origin,axis,rng.randi_range(5,9),_bank(origin,bounds),true,.33)
		if patch.size()>best.size():best=patch
		if best.size()>=5:break
	if best.size()>=3:
		for p in best:_stamp(p,"crystal",0)


func _prospect(spec:Array)->void:
	var kind:String=spec[0]
	var precious:=kind in ["crystal","chip","relic"]
	var crop:=kind in ["cap","spice","eel"]
	var min_row:int=clampi(int(spec[2]),1,maxi(1,mine.depth-2))
	var max_row:int=clampi(int(spec[3]),min_row+1,mine.depth-1)
	var min_area:int=int(spec[4])
	var max_area:int=int(spec[5])
	var biomes:Array=spec[6]
	var bounds:=Rect2i(1-mine.half_width,min_row,mine.width-2,maxi(1,max_row-min_row))
	# Several candidate host rocks compete. Water or exposed cave walls
	# favour living roots. A broad noise field divides rich and barren banks.
	var best:=-INF
	var origin:=Vector2i.ZERO
	var viable:=0
	for probe in 52:
		var p:=Vector2i(rng.randi_range(bounds.position.x,bounds.end.x-1),
				rng.randi_range(bounds.position.y,bounds.end.y-1))
		if margin.has(p) or not _rock(p):continue
		if p.x in mine.stops:continue
		var abs_x:=absi(p.x)
		if kind=="crystal" and abs_x<18:continue
		if kind=="chip" and abs_x<26:continue
		if kind=="relic" and abs_x<30:continue
		var distance:=10-absi(posmod(p.x+10,20)-10)
		if abs_x<20:distance=5-absi(posmod(p.x+5,10)-5)
		if precious and distance<3:continue
		var zone:int=mine.mainland.zones[mine.mainland._band(p.y)]
		var score:=rng.randf()+strata.get_noise_2d(p.x*.66,p.y+min_row*3)*1.35
		if zone in biomes:score+=1.18
		if crop and kind!="eel":score-=.007*p.y
		if distance>=4:score+=.2
		if precious:
			if abs_x>=48:score+=1.6
			elif abs_x>=34:score+=1.2
		for step:Vector2i in AXES:
			var tile:String=mine.tile(p.x+step.x,p.y+step.y)
			if tile=="water" and kind=="eel":score+=3.
			elif tile=="air":score+=.5 if crop else .18
		if score>best:
			best=score
			origin=p
		viable+=1
		if viable==6:break
	if viable==0:return
	bounds=_bank(origin,bounds)
	var strike:=strata.get_noise_2d(origin.x,origin.y)*1.32
	var area:=rng.randi_range(min_area,max_area)
	var patch:=_lens(origin,Vector2.from_angle(strike),area,bounds,true,.27)
	if patch.size()<maxi(2,min_area-2):return
	for p in patch:_stamp(p,kind,3 if crop else 0)
