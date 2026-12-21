extends RefCounted
## Contacts are sampled synchronously on the finite-volume grid. A travelling
## poison front advances one contact per step. Solidification consumes a
## measured parcel of coolant. No unreacted neighbour can be overwritten.
var stone:Dictionary={}
# Heat already lost at a slowly dripping interface (in coolant units).
var tempered:Dictionary={}
var measures:={"cooled":0,"boiled":0,"toxic_vapour":0,"tainted":0}

func restore(field,solver,save:Dictionary)->void:
	for key in measures:
		measures[key]=int(save.get("converted",{}).get(key,0))
	for entry in save.get("tempered",[]):
		tempered[int(entry[0])]=int(entry[1])
	for entry in save.get("glass",[]):
		var i:=int(entry[0])
		if solver._open(i):
			stone[i]=int(entry[1])
			solver._grid[i]="obsidian"
			field.volume.place(i)
			field._changed(i)

func packed(table:Variant=null)->Array:
	if table==null:table=stone
	var result:=[]
	for i in table:result.append([i,table[i]])
	return result

static func _wet(s, a:int, b:int)->bool:
	if absi(a-b)==1:
		if a/s._width!=b/s._width:return false
		# Two neighbouring free falls do not touch merely because their
		# bounding cells do. A mixing front lives inside the pool or where
		# a substantial falling stream shears directly past a standing bank.
		var jet_a:bool=s._jet(a)
		var jet_b:bool=s._jet(b)
		if jet_a and jet_b:return false
		if jet_a:return int(s.liquid.get(a,0))>=36
		if jet_b:return int(s.liquid.get(b,0))>=36
		return true
	# Vertical neighbours collide at the free surface under the jet.
	return true

func step(field,s,active:Array)->void:
	var taint:Dictionary={}
	var cool:Dictionary={}
	for i:int in active:
		if not s.liquid.has(i):continue
		var material:String=s._grid[i]
		for delta in s._sides:
			var j:int=i+delta
			if not s.liquid.has(j) or material==s._grid[j]:continue
			if not _wet(s,i,j):continue
			if material=="lava" or s._grid[j]=="lava":
				var hot:int=i if material=="lava" else j
				var wet:int=j if hot==i else i
				if not cool.has(hot) or s._grid[wet]=="swamp":cool[hot]=wet
			else:
				taint[i if material=="water" else j]=true
	for i:int in taint:
		measures.tainted+=int(s.liquid[i])
		s._grid[i]="swamp"
		field._changed(i)
		s._wake(i)
		s._events.append(["taint",i,"swamp",float(s.liquid[i])/s.FULL])
	for i:int in cool:
		var j:int=cool[i]
		if not s.liquid.has(j):continue
		var coolant:String=s._grid[j]
		var volume:int=s.liquid[i]
		var vapour:=mini(int(s.liquid[j]),ceili(volume*.25))
		# A thin skimming dose flashes to vapour. A larger glob can
		# solidify. A dusting of molten spray never makes a tile wall.
		var crust:bool=volume>=s.FULL/10
		if vapour==s.liquid[j]:
			s.liquid.erase(j)
			s._grid[j]="air"
			field._changed(j)
		else:
			s.liquid[j]-=vapour
		if coolant=="swamp":measures.toxic_vapour+=vapour
		else:measures.boiled+=vapour
		var spent:=int(tempered.get(i,0))+vapour
		if spent*8<volume:
			tempered[i]=spent
			# A drop flashes on a large magma lake without freezing it.
			s._wake(i)
			s._wake(j)
			s._events.append(["fume" if coolant=="swamp" else "steam",i,coolant,float(vapour)/s.FULL])
			continue
		tempered.erase(i)
		measures.cooled+=volume
		s.liquid.erase(i)
		if crust:
			s._grid[i]="obsidian"
			stone[i]=volume
			field.volume.place(i)
		else:
			s._grid[i]="air"
		field._changed(i)
		s._wake(i)
		s._wake(j)
		s._events.append(["fume" if coolant=="swamp" else "steam",i,coolant,float(volume)/s.FULL])

## The displaced volume originates in the vacated cell above the falling
## rock. A lateral surge reaches the adjoining free surfaces without moving
## water through a wall, a second stone, a dry rise or another liquid.
static func displace(field,s,i:int,speed:int)->void:
	var volume:int=s.liquid[i]
	var kind:String=s._grid[i]
	var top:=i
	while top>=s._width and s._grid[top-s._width]==kind:
		top-=s._width
	# Announce the first splash at the pool surface. Underwater rocks
	# displace water too but do not repeatedly throw up a surface plume.
	if i!=top:return
	s._events.append(["splash",i,kind,float(volume)/s.FULL])
	if speed<6:return
	var share:=floori(volume*clampf(speed/120.0,.12,.38))
	for n:int in [i-1,i+1]:
		if n/s._width!=i/s._width or not s._accepts(n,kind):continue
		var amount:=mini(share,s.FULL-int(s.liquid.get(n,0)))
		s._transfer(field,i,n,amount)
