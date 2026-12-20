extends RefCounted
## The old gate sealed a 17x8 box under the drill shaft. A collector in
## the threshold now intercepts the downpipe. Scuppers at the chamber's
## spill level return the overflow to the rear aquifer. This is a finite
## mass sink at specific cells, never a canvas effect or region wipe.
var id:=0
var liquid:="air"
var rows:=0
var drains:Array[Vector2i]=[]
var discharged:=[0,0,0]
var spent_heat:=0
var old_room:=false
var _indices:=PackedInt32Array()
var _prime:=[]
var _retrofit:=false

# Each run is [left, right, row, optional hard face]. Coordinates relative
# to the sealed top lintel. Five cells below the entry, both reflectors and
# the two possible home/drop cells (+/-4,7) stay accessible. Hood, cornice
# and dais pieces are part of the ordinary support graph, not decorations.
const LEDGES:=[
	[],
	[[-8,-6,3],[-8,-8,2],[5,8,5],[7,8,6],[-7,-5,8],[-6,-6,7,1]], # lamp overhang
	[[-8,-7,8],[-7,-6,7,1],[-8,-7,6],[5,8,8],[7,8,7,1],[8,8,6]], # rolling ramps
	[[-8,-6,8],[-8,-7,7],[-8,-8,6],[5,8,8],[6,8,7],[7,8,6],[8,8,5]], # dunes
	[[-8,-8,3],[-8,-5,4],[-6,-6,5],[6,8,2],[7,7,3],[6,8,8],[6,6,7]], # hanging crowns
	[[-8,-5,1,1],[-6,-6,2],[-6,-6,3],[6,8,1],[7,7,2],[5,7,8],[6,6,7]], # drip teeth
	[[-8,-6,6],[-8,-7,7],[-8,-8,8],[5,8,4],[7,8,5]], # shallow tide
	[[-8,-5,2],[-8,-7,3],[6,8,4],[5,8,5],[-8,-6,6],[-8,-8,7]], # cloud stairs
	[[-7,-7,8,1],[-7,-7,7],[-8,-6,6,1],[5,7,8,1],[6,6,7],[6,6,6],[6,8,5,1]], # mirrors
	[[-8,-5,5],[-8,-7,6],[-8,-8,7],[6,8,3],[8,8,4],[7,8,8,1]], # deep quay
	[[-8,-6,1],[-8,-7,2],[-8,-8,3],[-8,-5,6,1],[6,8,2,1],[5,8,8],[7,8,7]], # wing prisms
	[[-8,-5,3],[-8,-8,4],[5,8,3],[8,8,4],[-8,-6,8],[6,8,8]], # twin galleries
	[[-8,-6,7],[-8,-7,8],[7,8,8],[5,8,7],[8,8,6],[6,8,2]], # ferry piers
	[[-8,-5,1,1],[-5,-5,2],[-5,-5,3],[5,5,6],[5,5,7],[5,8,8,1]], # polarity gap
	[], # B014 needs the full turning bay
	[[-5,-5,7,1],[-5,-5,8,1],[5,5,7,1],[5,5,8,1],[-8,-7,4],[7,8,4]], # melt plugs
	[[-8,-5,2],[-8,-8,3],[5,8,2],[8,8,3],[-8,-7,6],[7,8,6],[-8,-7,7],[7,8,7],[-8,-6,8],[6,8,8]]
]


func _used(cave,state:Dictionary)->bool:
	if state.has("guardian_hp") or state.get("fractured_doors",false):return true
	var save:Dictionary=state.get("strata",{})
	if save.get("released",false):return true
	for key in state.get("tunnels",{}):
		var i:=int(key)
		if absi(i%cave.width-cave.half_width-cave.gate.x)<=8 and i/cave.width in range(cave.ceiling,cave.ceiling+9):return true
	for group in ["pools","loose","solid","glass"]:
		for entry in save.get(group,[]):
			var i:=int(entry[0])
			if absi(i%cave.width-cave.half_width-cave.gate.x)<=8 and i/cave.width in range(cave.ceiling,cave.ceiling+9):return true
	for cache in state.get("caches",[]):
		if absi(cache.x-cave.gate.x)<=8 and cache.y in range(cave.ceiling,cave.ceiling+9):return true
	return false


func configure(cave,state:Dictionary,warden:String)->void:
	if not cave.continental:return
	var prior:Dictionary=state.get("sluice",{})
	var code:=14 if warden.is_empty() else int(warden.trim_prefix("B"))
	id=clampi(int(prior.get("id",code)),1,16)
	if prior.is_empty():
		# Never place new terrain through a live pilot, a damaged boss, a
		# cache or a pre-existing stream when upgrading a visited field.
		old_room=_used(cave,state)
		_retrofit=not old_room and state.get("strata",{}).has("pools")
	else:
		old_room=prior.get("legacy",false)
		var amounts:Array=prior.get("out",[])
		for i in mini(amounts.size(),discharged.size()):
			discharged[i]=maxi(0,int(amounts[i]))
		spent_heat=maxi(0,int(prior.get("heat",0)))
	if not old_room:
		match id:
			6,9:
				liquid="water"
				rows=1 if id==6 else 3
			12:
				liquid="swamp"
				rows=1
			15:
				liquid="lava"
				rows=2
	for x in range(-5,6):
		drains.append(cave.gate+Vector2i(x,-1))
	for x in range(-8,9):
		var floor_row:=8-rows
		if id==15 and absi(x)<5:floor_row=8
		drains.append(cave.gate+Vector2i(x,floor_row))
	for p in drains:_indices.append(p.y*cave.width+cave.half_width+p.x)


func shape(cave)->void:
	if id<=0 or old_room:return
	for run in LEDGES[id]:
		for x in range(run[0],run[1]+1):
			var kind:="dense" if run.size()>3 else "rock"
			# A vitrified sill keeps a reserve for the smelter after it
			# smashes the breakable upper dam. A drill can still empty it.
			if id==15 and x==5 and run[2]==8:kind="obsidian"
			cave._put(cave.gate.x+x,cave.ceiling+run[2],kind)
	for y in range(9-rows,9):
		for x in range(-8,9):
			if id==15 and absi(x)<6:continue
			var p:Vector2i=cave.gate+Vector2i(x,y)
			if cave.tile(p.x,p.y)!="air":continue
			cave._put(p.x,p.y,liquid)
			if _retrofit:_prime.append(p.y*cave.width+cave.half_width+p.x)


func prime(cave)->void:
	# A pre-existing pool snapshot suppresses *all* map seeds. Supply only
	# the new, unopened chamber once; after that even an empty pool stays dry.
	for i:int in _prime:
		if cave._grid[i]!="air":continue
		cave._grid[i]=liquid
		cave.physics.liquid[i]=cave.physics.FULL
		cave.physics._wake(i)
	_prime.clear()


func packed()->Dictionary:
	return {"id":id,"legacy":old_room,"out":discharged.duplicate(),"heat":spent_heat}


func drain(field,s)->void:
	for i in _indices:
		if not s.liquid.has(i) or s.falling.has(i):continue
		# A grate has the capacity of one stream of its material. A tide
		# above that rate can overrun it. Fallen stone blocks the intake.
		var kind:String=s._grid[i]
		var volume:int=s.liquid[i]
		var flux:=mini(volume,s.GRAVITY[kind])
		discharged[s.FLUID.find(kind)]+=flux
		if volume==flux:
			if s.reaction.tempered.has(i):
				spent_heat+=int(s.reaction.tempered[i])
				s.reaction.tempered.erase(i)
			s.liquid.erase(i)
			s._grid[i]="air"
			field._changed(i)
		else:
			s.liquid[i]=volume-flux
		s._wake(i)
