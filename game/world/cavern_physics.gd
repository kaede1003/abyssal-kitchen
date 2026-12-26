extends RefCounted
## Grid solver for the playable XY slice. All changes are committed on fixed
## 60 Hz ticks. A unit of liquid is exactly 1/240 tile, and each moving rock
## has an integer displacement in twelfths of an art pixel. Saving halfway
## through a fall or pour does not round the world to the next tile.

const Cascade=preload("res://game/world/cascade.gd")
const Contact=preload("res://game/world/liquid_contact.gd")
var reaction:=Contact.new()
const FULL := 240
const SUB := 12
const TILE := 20
const FLUID := ["water", "swamp", "lava"]
const VOID := ["air", "water", "swamp", "lava"]
# Maximum downward/lateral transfer per liquid tick, in units of FULL.
const GRAVITY := {"water": 150, "swamp": 67, "lava": 45}
const SIDE := {"water": 63, "swamp": 22, "lava": 15}
const FALL_DELAY := 8
## Largest unsupported rock fragment that breaks loose (cells).
const MAX_SLAB := 28
var falling: Dictionary = {}
# Rebuilt from the active escort on load. Removing the net releases
# the same blocks, with their mass and arrangement intact.
var canopy:Dictionary={}
var placed: Dictionary = {}
var liquid: Dictionary = {}
var _falls: Dictionary = {}
var released := false
var mount: Dictionary = {}
var _width: int
var _grid: PackedStringArray
var _sides: PackedInt32Array
var _dirty: Dictionary = {}
var _awake: Dictionary = {}
var _frame := 0
var _partial := 0.0
var _events: Array = []
var _visit := PackedInt32Array()
var _turn := 0
var _parent := PackedInt32Array()


func native_roots(field) -> void:
	# Random passages can isolate pieces before the first dive. Rivet only
	# such native formations to the rear vein. These sockets are visible and
	# drillable. They are never assigned to a fragment created by digging.
	_width = field.width
	_grid = field._grid
	_sides = PackedInt32Array([_width, -1, 1, -_width])
	_parent.resize(_grid.size())
	_parent.fill(-1)
	var roots: Array[int] = []
	for i in range(_grid.size()):
		# The chest disappears when opened. Rivet the original plinth too,
		# otherwise a door and chest can be the last two supports of an
		# entire hall. This single anchor remains drillable by the player.
		if _grid[i]=="site_chest" and i+_width<_grid.size() and _grid[i+_width]=="site_wall":
			mount[i+_width]=true
		if _fixed(i):
			_parent[i] = i
			roots.append(i)
	_flood_supports(roots)
	for i in range(_grid.size()):
		if _parent[i] >= 0 or _grid[i] in VOID:
			continue
		var cluster: Array[int] = [i]
		_parent[i] = i
		_flood_supports(cluster)
		var sockets := {}
		var stride := 11 if cluster.size() > 72 else _width
		for tile in cluster:
			_parent[tile] = -1
			var key := tile / _width / stride * _width + tile % _width / stride
			if not sockets.has(key) or _grid[tile] == "rock":
				sockets[key] = tile
		var bolts: Array[int] = []
		for tile in sockets.values():
			mount[tile] = true
			_parent[tile] = tile
			bolts.append(tile)
		_flood_supports(bolts)


func _flood_supports(queue: Array[int]) -> void:
	var read := 0
	while read < queue.size():
		var index := queue[read]
		read += 1
		for offset in _sides:
			var n: int = index + offset
			if n < 0 or n >= _grid.size() or _parent[n] != -1 or _grid[n] in VOID:
				continue
			_parent[n] = index
			queue.append(n)


func _intact(i: int) -> bool:
	# A precomputed route is only a positive proof. A broken route still
	# requires the real flood search, which may find an alternative bridge.
	while not _parent.is_empty() and _parent[i] >= 0:
		if _grid[i] in VOID or placed.has(i):
			return false
		if _parent[i] == i:
			return _fixed(i)
		i = _parent[i]
	return false


func protected_cells(save: Dictionary) -> Dictionary:
	# A regrowing vein waits if its cell is occupied by water or a rock.
	var blocked := {}
	for section in ["pools", "solid", "loose", "glass"]:
		for record in save.get(section, []):
			blocked[int(record[0])] = true
	return blocked


func setup(field, save: Dictionary) -> void:
	canopy.clear()
	_width = field.width
	_grid = field._grid
	_sides = PackedInt32Array([_width, -1, 1, -_width])
	_visit.resize(_grid.size())
	var initial := not save.has("pools")
	for i in range(_grid.size()):
		if _grid[i] in FLUID:
			if initial:
				liquid[i] = FULL
			else:
				_grid[i] = "air"
	if initial:
		# Most seeded lakes are already at rest. Run one local check also
		# for saves predating finite liquids and for unusual generated seams.
		for i in liquid:
			_awake[i] = true
		return
	reaction.restore(field,self,save)
	released = save.get("released", false)
	_frame = int(save.get("tick", 0))
	_partial = float(save.get("remain", 0))
	for record in save.get("solid", []):
		var i := int(record[0])
		if _open(i) and record[1] in ["rock", "dense", "sand"]:
			install(field, i, record[1])
	for record in save.get("loose", []):
		var i := int(record[0])
		if _open(i) and record[1] in ["rock", "dense", "sand", "icicle", "spire"]:
			falling[i] = {"kind": record[1], "offset": int(record[2]),
				"speed": int(record[3]), "delay": int(record[4]),
				"from": int(record[5]) if record.size() > 5 else i}
	for record in save.pools:
		var i := int(record[0])
		var type := int(record[1])
		if not _open(i) or type < 0 or type >= FLUID.size():
			continue
		_grid[i] = FLUID[type]
		liquid[i] = clampi(int(record[2]), 1, FULL)
	_awake.clear()
	for i in save.get("awake", []):
		if liquid.has(int(i)):
			_awake[int(i)] = true
	for i in liquid:
		var idx := int(i)
		var down := idx + _width
		if _inside(down) and _grid[down] == "air" and not falling.has(down):
			_awake[idx] = true
	for i in save.get("dirty", []):
		if _inside(int(i)):
			_dirty[int(i)] = true


func packed() -> Dictionary:
	var pools := []
	var solid := []
	var loose := []
	for i in liquid:
		pools.append([i, FLUID.find(_grid[i]), liquid[i]])
	for i in placed:
		solid.append([i, placed[i]])
	for i in falling:
		var a: Dictionary = falling[i]
		loose.append([i, a.kind, a.offset, a.speed, a.delay, a.from])
	return {"version": 1, "tick": _frame, "remain": _partial, "released": released,
		"pools": pools, "solid": solid, "loose": loose, "glass": reaction.packed(),
		"tempered": reaction.packed(reaction.tempered), "converted":reaction.measures.duplicate(),
		"dirty": _dirty.keys(), "awake": _awake.keys()}


func level(i: int) -> float:
	return int(liquid.get(i, 0)) / float(FULL)


# A full but falling column must not act as solid ground for the row
# above. Only an unbroken stack bottoming on a real floor supports a pool.
func airborne(i:int) -> bool:
	var kind:=_grid[i]
	var below:=i+_width
	while _inside(below) and _grid[below]==kind and int(liquid.get(below,0))==FULL:
		below+=_width
	if falling.has(below):
		var stone:Dictionary=falling[below]
		return stone.delay==0 and stone.speed>0
	return _accepts(below,kind)


# At the top of a drain, two wet banks still enclose a water table.
# Only the outflow beneath the banks becomes a falling ribbon.
func _reservoir(i:int)->bool:
	if i%_width==0 or i%_width==_width-1 or int(liquid[i])<36:return false
	var kind:=_grid[i]
	var left:=_grid[i-1]==kind and (not airborne(i-1) or int(liquid.get(i-1+_width,0))>=FULL-45)
	var right:=_grid[i+1]==kind and (not airborne(i+1) or int(liquid.get(i+1+_width,0))>=FULL-45)
	return (left and right) or ((left or right) and int(liquid[i])>GRAVITY[kind])


func _jet(i:int) -> bool:
	if not airborne(i) or _reservoir(i):return false
	# The free surface slopes over tiny pressure differences. The upstream
	# pool must not turn into a waterfall over a one-pixel vacancy.
	var next:=i+_width
	if int(liquid.get(next,0))>=FULL-45 and (not airborne(next) or _reservoir(next)):
		return false
	return true


func stream(i:int) -> Cascade:
	if not liquid.has(i):return null
	if _falls.has(i):return _falls[i]
	var moving:=_jet(i)
	var above:=i-_width
	if not moving and (int(liquid[i])==FULL or above<0 or _grid[above]!=_grid[i] or not _jet(above)):
		_falls[i]=null
		return null
	var fall:=Cascade.new()
	fall.fit(self,i,moving,_frame+_partial)
	_falls[i]=fall
	return fall


func _inside(i: int) -> bool:
	return i >= 0 and i < _grid.size()


func _open(i: int) -> bool:
	return _inside(i) and _grid[i] in VOID and not falling.has(i)


func cut(i: int) -> void:
	_falls.clear()
	placed.erase(i)
	reaction.stone.erase(i)
	_dirty[i] = true
	_wake(i)


func install(field, i: int, kind: String) -> void:
	_falls.clear()
	placed[i] = kind
	_grid[i] = kind
	field.volume.place(i)
	field._changed(i)
	_wake(i)


func step(field, dt: float) -> Array:
	_falls.clear()
	_events = []
	_partial += dt * 60.0
	while _partial + 0.0000001 >= 1.0:
		_partial = maxf(0.0, _partial - 1.0)
		_frame += 1
		if not _dirty.is_empty():
			_support(field)
		if not falling.is_empty():
			_drop(field)
		if _frame%3==0 and "sluice" in field and field.sluice.id:
			field.sluice.drain(field,self)
		if _frame % 3 == 0 and not _awake.is_empty():
			_flow(field)
			if _awake.is_empty() and falling.is_empty():
				_pressure(field)
	return _events


func _fixed(i: int) -> bool:
	# Door frames and treasure niches are bolted to the rear of the ruin.
	# A wall can drop out from beneath them without destroying a unique find.
	return _grid[i] in ["obsidian", "bedrock", "gate", "site_door", "site_chest"] or mount.has(i)


func _support(field) -> void:
	# A bomb opens many faces on a single tick. Search the resulting topology
	# once, so drilling order cannot change the result or award detached ore.
	_turn += 1
	var edges := _dirty
	_dirty = {}
	for hole in edges:
		# Sand bears vertically. A ledge at its side cannot support grains.
		# Pendants hang by the single root directly over their tip.
		var col:int=hole-_width
		if _grid[hole] in VOID:
			while col>=0 and _grid[col]=="sand":
				_detach(field,col)
				col-=_width
			var root:int=hole+_width
			if _inside(root) and _grid[root] in ["icicle","spire"]:
				_detach(field,root)
		for offset in _sides:
			var start: int = hole + offset
			if not _inside(start) or _visit[start] == _turn or _grid[start] in VOID:
				continue
			if placed.has(start) or _fixed(start) or _intact(start):
				continue
			_prove_or_drop(field, start)
	# Previously landed stones are unbonded. A vertical stack rests on its
	# real base, never on incidental contact with an adjacent cavern wall.
	if not placed.is_empty():
		var cells := placed.keys()
		cells.sort()
		cells.reverse()
		for i in cells:
			if _grid[i + _width] in VOID:
				_detach(field, i)


func _prove_or_drop(field, start: int) -> void:
	# A cell explored earlier on this tick has already been proved to be
	# rooted, or has already left the grid. Negative marks are local to
	# the current component. Cached positive marks allow multiple cut faces
	# to terminate at the first common path to a real anchor.
	var region: Array[int] = [start]
	_visit[start] = -_turn
	var read := 0
	var grounded := false
	while read < region.size() and not grounded:
		# Rock masses wedge against the cavern: only loose fragments small
		# enough to break free actually fall. A large detached slab used to
		# drop dozens of tiles at once (lag spikes, endless rock hits).
		if region.size() > MAX_SLAB:
			grounded = true
			break
		var i: int = region[read]
		read += 1
		for offset in _sides:
			var n: int = i + offset
			if n < 0 or n >= _grid.size() or _visit[n] == -_turn:
				continue
			if _grid[n] in VOID or placed.has(n):
				continue
			if _visit[n] == _turn or _fixed(n):
				grounded = true
				break
			_visit[n] = -_turn
			region.append(n)
	if grounded:
		for i in region:
			_visit[i] = _turn
	else:
		for i in region:
			_detach(field, i)


func _detach(field, i: int) -> void:
	var kind := _grid[i] if _grid[i] in ["dense","sand","icicle","spire"] else "rock"
	placed.erase(i)
	field._release(i)
	falling[i] = {"kind": kind, "offset": 0, "speed": 0, "delay": FALL_DELAY, "from": i}
	_events.append(["crack", i, kind, 0.0])
	_wake(i)


func _drop(field) -> void:
	# A connected roof leaves as a single silhouette. Lower cells advance
	# first, keeping the column rigid until it actually meets an obstacle.
	var moving := falling.keys()
	moving.sort()
	moving.reverse()
	for i in moving:
		var b: Dictionary = falling[i]
		if canopy.has(i) and b.kind in ["rock","dense"]:
			b.speed=0
			continue
		if b.delay > 0:
			b.delay -= 1
			continue
		var index: int = i
		var below := index + _width
		if _grid[below] in VOID:
			b.speed = mini(54, int(b.speed) + 2)
			b.offset += b.speed
			if falling.has(below):
				var leader: Dictionary = falling[below]
				if b.offset > leader.offset:
					b.offset = leader.offset
					b.speed = leader.speed
				continue
			if b.offset < TILE * SUB:
				continue
			b.offset -= TILE * SUB
			falling.erase(index)
			falling[below] = b
			# A stone takes exactly the occupied volume of its destination
			# with it upwards, into its just-vacated cell. No flood-fill or
			# teleport through a separating wall is needed for displacement.
			if liquid.has(below):
				if reaction.tempered.has(below):
					reaction.tempered[index]=reaction.tempered[below]
					reaction.tempered.erase(below)
				liquid[index] = liquid[below]
				liquid.erase(below)
				_grid[index] = _grid[below]
				_grid[below] = "air"
				field._changed(index)
				field._changed(below)
				Contact.displace(field,self,index,b.speed)
			_wake(index)
			_wake(below)
			index = below
			below += _width
			_events.append(["fall", index, b.kind, float(b.speed) * 60.0 / SUB])
			if _grid[below] in VOID:
				continue
		# Sand piles back up under gravity. Broken sediment leaves no
		# item, no crate and no harvest callback, even if it once held a vein.
		falling.erase(index)
		if b.kind in ["dense","sand"]:
			install(field, index, b.kind)
		_wake(index)
		_events.append(["land", index, b.kind, float(b.speed) * 60.0 / SUB])


func _wake(i: int) -> void:
	if liquid.has(i):
		_awake[i] = true
	else:
		# A source may empty later in the same sweep that a neighbour
		# queued it. Do not keep a stale, dry work item across a save.
		_awake.erase(i)
	for off in _sides:
		if liquid.has(i + off):
			_awake[i + off] = true


func _accepts(i: int, kind: String) -> bool:
	return i >= 0 and i < _grid.size() and not falling.has(i) and (_grid[i] == "air" or _grid[i] == kind)


func _transfer(field, a: int, b: int, units: int) -> void:
	if units <= 0:
		return
	var kind := _grid[a]
	var remains := int(liquid[a]) - units
	if remains == 0:
		if reaction.tempered.has(a):
			reaction.tempered[b]=int(reaction.tempered.get(b,0))+int(reaction.tempered[a])
			reaction.tempered.erase(a)
		_grid[a] = "air"
		liquid.erase(a)
		field._changed(a)
	else:
		liquid[a] = remains
	if not liquid.has(b):
		_grid[b] = kind
		liquid[b] = units
		field._changed(b)
	else:
		liquid[b] += units
	_wake(a)
	_wake(b)


func _flow(field) -> void:
	# In-place finite volumes. Descending rows prevent a parcel crossing a
	# whole shaft on one tick. A reaction front consumes only face contacts.
	var active := _awake.keys()
	_awake = {}
	active.sort()
	active.reverse()
	reaction.step(field,self,active)
	var strikes:={}
	for i:int in active:
		if not liquid.has(i):continue
		var kind:=_grid[i]
		var down:=i+_width
		if not _accepts(down,kind):continue
		var space:=FULL-int(liquid.get(down,0))
		if space<=0:continue
		var amount:=mini(mini(space,int(liquid[i])),int(GRAVITY[kind]))
		if amount<=0:continue
		_transfer(field,i,down,amount)
		strikes[down]=amount
	# Spread *after* gravity. Previously a newly landed jet stood as a
	# square plug for a whole tick before it could spill to either side.
	var surface:=_awake.duplicate()
	for i in active:surface[i]=true
	var cells:=surface.keys()
	cells.sort()
	if _frame%2:cells.reverse()
	for i:int in cells:
		if not liquid.has(i):continue
		var kind:=_grid[i]
		var is_falling:=_jet(i)
		# A thick or pressurized falling column spills outward into open air
		# instead of freezing as a vertical plug; thin ribbons stay clean.
		if is_falling and int(liquid[i]) < FULL - 30:
			continue
		var dx:=1 if (_frame+i)%2 else -1
		var edges:=0
		var sides:=PackedInt32Array()
		for n:int in [i+dx,i-dx]:
			if n/_width!=i/_width or not _accepts(n,kind):continue
			sides.append(n)
			if _accepts(n+_width,kind) and int(liquid.get(n+_width,0))<FULL:
				edges+=1
		if sides.is_empty():continue
		var incoming:int=strikes.get(i,0)
		# Local normal momentum is turned outwards at a cliff. Divide
		# the sheet symmetrically between the open edges before levelling.
		if incoming>0 and edges>0 and not _accepts(i+_width,kind):
			var budget:=maxi(0,int(liquid[i])-mini(26,2+incoming/6))
			var per_edge:=budget/edges
			for n:int in sides:
				if not _accepts(n+_width,kind) or int(liquid.get(n+_width,0))>=FULL:continue
				_transfer(field,i,n,mini(per_edge,FULL-int(liquid.get(n,0))))
		# Distribute excess symmetrically across both open sides to avoid
		# alternating left-right surface flickering under continuous pouring.
		var cur:=int(liquid.get(i,0))
		if cur<=0:continue
		var cap:=mini(int(SIDE[kind]),cur)
		if incoming>0:
			cap=maxi(cap,mini(cur,roundi(float(SIDE[kind])*1.35)))
		if is_falling:
			cap=mini(cap,maxi(0,cur-int(GRAVITY[kind])))
			if cap<=0:continue
		var wants:Array[int]=[]
		var total_want:=0
		var open_sides:Array[int]=[]
		for n:int in sides:
			var n_amt:=int(liquid.get(n,0))
			var diff:=cur-n_amt
			if diff==1 and not liquid.has(n) and _accepts(n+_width,kind) and int(liquid.get(n+_width,0))<FULL:
				open_sides.append(n)
				wants.append(1)
				total_want+=1
				continue
			if diff<2:continue
			var share:=diff/2
			if liquid.has(n) and _jet(n):
				share=mini(share,maxi(0,int(GRAVITY[kind])-n_amt))
			if share>0:
				open_sides.append(n)
				wants.append(share)
				total_want+=share
		if total_want<=0:continue
		var count:=open_sides.size()
		var share_scale:=minf(1.0,float(cap if count==1 else maxi(cap,total_want/count*2))/float(total_want))
		for k in count:
			if not liquid.has(i):break
			var n:int=open_sides[k]
			var amt:=maxi(1 if wants[k]==1 and not liquid.has(n) else 0, mini(wants[k], floori(wants[k]*share_scale)))
			amt=mini(amt,mini(int(liquid[i]),FULL-int(liquid.get(n,0))))
			if amt<=0 and wants[k]>=1 and int(liquid[i])>int(liquid.get(n,0))+1:
				amt=1
			if amt>0:
				_transfer(field,i,n,amt)
	# Heal any transient empty pockets trapped beneath same-kind liquid during
	# large surges so continuous waterfalls never render horizontal black holes.
	var heal:=_awake.keys()
	heal.sort()
	for i:int in heal:
		if not liquid.has(i):continue
		var kind:=_grid[i]
		var down:=i+_width
		if down>=_grid.size() or _grid[down]!="air" or falling.has(down):continue
		var below2:=down+_width
		if below2<_grid.size() and (_grid[below2]==kind or _grid[down-1 if down%_width>0 else down]==kind or _grid[down+1 if down%_width<_width-1 else down]==kind):
			var drop:=mini(int(liquid[i]),int(GRAVITY[kind]))
			if drop>0:_transfer(field,i,down,drop)


func _pressure(field) -> void:
	# A U bend cannot equalise by lateral transfer alone. Only a chain of
	# *full*, same-kind, face-adjacent cells can transmit hydraulic head.
	# Once ordinary runoff pauses, move a bounded quantity between the two
	# free surfaces. A sealed roof, another liquid or a plug breaks the path.
	var seen := {}
	for first in liquid.keys():
		if seen.has(first) or int(liquid.get(first, 0)) < FULL:
			continue
		var kind := _grid[first]
		var pool: Array[int] = [first]
		seen[first] = true
		var source := -1
		var target := -1
		var high := 0x7fffffff
		var low := -1
		var read := 0
		while read < pool.size():
			var i := pool[read]
			read += 1
			for off in _sides:
				var n: int = i + off
				if absi(off)==1 and n/_width!=i/_width:
					continue
				if seen.has(n) or int(liquid.get(n, 0)) < FULL or _grid[n] != kind:
					continue
				seen[n] = true
				pool.append(n)
			var top := i - _width
			if not _accepts(top, kind):
				# Liquid under a roof can be a donor but the roof cannot
				# accept a packet travelling in the opposite direction.
				if i / _width * FULL < high:
					high = i / _width * FULL
					source = i
				continue
			var amount := int(liquid.get(top, 0))
			if amount == FULL:
				continue
			var head := (i / _width) * FULL - amount
			if head < high:
				high = head
				source = top if amount > 0 else i
			if head > low:
				low = head
				target = top
		if source < 0 or target < 0 or low - high <= 1:
			continue
		var units := mini((low - high) / 2, int(SIDE[kind]))
		units = mini(units, mini(int(liquid[source]), FULL - int(liquid.get(target, 0))))
		_transfer(field, source, target, units)
