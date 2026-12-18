extends RefCounted
## Deterministic ruin plans. u points away from the surface shaft on either
## side of the map. The frame, doors, brittle masonry, pots and chests occupy
## the same 20px cells as ordinary mining. No second puzzle board exists.
const Habitats = preload("res://game/world/habitats.gd")
const District=preload("res://game/field/district_sites.gd")
const Planet=preload("res://game/field/planet_sites.gd")
const CULTURES := ["古代机械","石雕文明","遗忘部落","不死埋骨地"]
const SOLIDS := {"pot":"site_pot","crate":"site_crate","chest":"site_chest",
	"door":"site_door","wall":"site_wall","floor":"site_wall","beam":"site_wall","column":"site_wall"}
const ACTIONS := {
	"sluice": [5,8,9,10,12,17,29], "weight":[3,7,14,25,28],
	"step":[2,6,11,20,21,24,30], "lamps":[4,13,15,16,18,19,22,23,26,27,31,32],
}
static var _records:Dictionary = {}

var rooms:Array[Dictionary]=[]
var at:Dictionary={}
var _field
var _room:Dictionary
var _claimed:Dictionary={}
var _protected:Dictionary={}
var _legacy:=false
var _trail:Dictionary={}


static func _atlas() -> void:
	if not _records.is_empty():
		return
	var atlas:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/field/atlas.json"))
	for entry in atlas.ruins:
		_records[str(entry.id)] = entry


func build(cave,world: Dictionary, saved:Dictionary) -> void:
	_atlas()
	_field=cave
	var prior:=saved.has("layout")
	_legacy=bool(saved.get("retrofitted",false))
	if not prior:
		# Existing excavations never get patched over by a newly installed
		# ruin. Avoid all occupied cells of a pre-migration save as well.
		_legacy=world.has("strata")
		saved["retrofitted"]=_legacy
		for key in world.get("tunnels",{}):
			_protected[int(key)]=true
		for section in ["pools","solid","loose"]:
			for entry in world.get("strata",{}).get(section,[]):
				_protected[int(entry[0])]=true
		for cache in world.get("caches",[]):
			_protected[int(cache.y)*cave.width+cave.half_width+int(cache.x)]=true
		saved["version"]=1
		saved["progress"]={}
		saved["layout"]=_plans(cave.seed_id)
	District.prepare(cave,world,saved)
	_trail=saved.get("trail",{})
	for plan in saved.layout:
		_install(plan,saved.progress)
	_field=null
	_room={}


func _plans(seed_id:int) -> Array:
	var plans: Array=[]
	_place(plans,1,-4,3,-1,0)
	if _field.mainland != null and not _legacy:
		for hall in _field.mainland.halls:
			_place(plans, hall.id, hall.x, hall.y, hall.side, hall.style)
		return plans
	_place(plans,5,-24,1,-1,0)
	_place(plans,7,24,1,1,0)
	# Paired upper halls supply all four craft traditions. Deeper sites
	# alternate between the flanks. Each planet has a different expedition.
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(seed_id,18891))
	var side: int=1 if rng.randi()%2 else -1
	var groups: Array=[
		[16,side,[4,10,16]], [16,-side,[2,3,6,8,9,11,12]],
		[31,-side,[13,14,23,24]], [31,side,[15,16,21,22]],
		[46,side,[18,19,20,29,30]], [46,-side,[25,26,27,28]],
		[62,side,[17,18,19,22]], [62,-side,[29,30,31,32]]
	]
	for group in groups:
		var choices:Array=group[2].duplicate()
		var dir:int=group[1]
		var x:=dir*rng.randi_range(24,32)
		var y:=int(group[0])+rng.randi_range(0,2)
		var zone:=Habitats.zone_at(x,y+4,seed_id,0)
		var k:=rng.randi_range(0,choices.size()-1)
		if rng.randf()<.62:
			for j in choices.size():
				var jx:=(j+k)%choices.size()
				if (int(choices[jx])+1)/2==zone:
					k=jx
					break
		for j in choices.size():
			var value:int=choices[(k+j)%choices.size()]
			if _claimed.has(value):continue
			_place(plans,value,x,y,dir,rng.randi_range(0,3))
			break
	return plans


func _place(out:Array,id:int,x:int,y:int,dir:int,style:int) -> void:
	var w:=3 if id==1 else 14
	var h:=5 if id==1 else 8
	if _legacy and id in ACTIONS.sluice:
		return
	if not _protected.is_empty():
		for u in w:
			for v in h:
				var i:int=(v+y)*_field.width+_field.half_width+x+u*dir
				if _protected.has(i):
					return
	_claimed[id]=true
	out.append([id,x,y,dir,style])


func _install(plan:Array,progress:Dictionary) -> void:
	var number:=int(plan[0])
	var key:="R%03d"%number
	if not _records.has(key):return
	var item:Dictionary=_records[key]
	var motor:="lever"
	for what in ACTIONS:
		if number in ACTIONS[what]:
			motor=what
			break
	var region:=Planet.mode(_field._world,_field.biome,number)
	if not region.is_empty():motor=region
	var state: Dictionary=progress.get(key,{})
	if state.is_empty():
		state={"open":false,"looted":false,"lamps":{},"broken":{}}
		progress[key]=state
	var dir:=int(plan[3])
	var origin:=Vector2i(int(plan[1]),int(plan[2]))
	var size:=Vector2i(3,4) if number==1 else Vector2i(14,8)
	var corner:=origin+Vector2i(1-size.x if dir<0 else 0,0)
	_room={"id":key,"origin":origin,"dir":dir,"style":int(plan[4]),"mode":motor,
		"culture":CULTURES.find(item.culture),"title":item.name,"artifact":item.artifact,
		"area":Rect2i(corner,size),"state":state,"doors":[],"parts":[],
		"switches":[],"micro":number==1,"index":rooms.size()}
	if _trail.has(key):
		_room.mode="district"
		_room.station=_trail[key]
	rooms.append(_room)
	if number==1:
		_shrine()
	else:
		_hall()


func _cell(u:int,v:int) -> Vector2i:
	return _room.origin+Vector2i(u*int(_room.dir),v)


func _put(u:int,v:int,kind:String) -> void:
	var p:=_cell(u,v)
	_field._put(p.x,p.y,kind)


func _piece(u:int,v:int,kind:String,role: String="") -> void:
	var cell:=_cell(u,v)
	var actual:String=SOLIDS.get(kind,"")
	if not actual.is_empty():
		_put(u,v,actual)
	var record:Dictionary={"p":cell,"kind":kind,"tile":actual,"role":role,
		"key":str(u)+"."+str(v),"which":_room.index}
	_room.parts.append(record)
	at[cell]=record
	if not role.is_empty():
		_room[role]=cell
	if kind=="door":
		_room.doors.append(cell)
	elif kind=="lever":
		_room.switches.append(cell)


func _shrine() -> void:
	# A pot guards the first control. The three cells west of the nursery
	# never overwrite any of the starter shaft's renewable deposits.
	for u in range(3):
		for v in range(4):
			_put(u,v,"air")
		_piece(u,4,"floor")
	_piece(0,3,"pot","entry")
	_piece(0,2,"lever","lever")
	_piece(1,2,"door")
	_piece(1,3,"door")
	_piece(2,3,"chest","chest")


func _hall() -> void:
	var style:int=_room.style
	# Hand-shaped broken shell. Keep the original cave beyond both ends
	# and at the collapsed sections of the roof above the central relief.
	for u in range(14):
		for v in range(1,7):
			_put(u,v,"air")
		if u<=3 or u>=10 or (u+style)%4==0:
			_piece(u,0,"beam")
		elif _field.solid(_cell(u,0).x,_cell(u,0).y):
			_put(u,0,"rock")
		if u==0 and style==1 or u==8 and style==3:
			_put(u,7,"rock")
		else:
			_piece(u,7,"floor")
		# The piers meet the stratum instead of floating above a flat seam.
		# Never displace pre-existing water or a mineral deposit when adding
		# a dry buttress. Leave the central underside open to exploration.
		var foot:int=[1,2,3,2,1,0,0,1,2,2,3,4,3,2][u]
		for v in range(8,8+foot):
			var cell:=_cell(u,v)
			if _field.tile(cell.x,cell.y)!="air" or _legacy:break
			_put(u,v,"rock")
	for v in range(1,7):
		if v<3 or v>3 or style!=2:
			_piece(13,v,"column" if v in [2,3,4,5] else "wall")
		_piece(10,v,"door" if v>=4 else ("column" if v<3 else "wall"))
	for v in range(1,3+style%2):
		_piece(0,v,"column")
	# The route from ±20 remains an ordinary tunnel. Stagger the broken
	# entry apron and urns while keeping the approach walkable.
	_piece(0,6,"pot","entry")
	_piece(12,6,"chest","chest")
	if style%2==1:_piece(11,3,"beam")
	if style>1 and _room.mode!="step":
		_piece(12,1,"column")
	if _room.mode!="lamps" and style in [1,3]:
		_piece(8,6,"crate","crate")
	else:
		_piece(7,6,"crate","crate")
	if _room.mode=="district":
		District.install(self,_room)
		return
	if _room.mode in Planet.IDS:
		Planet.install(self,_room)
		return
	match _room.mode:
		"sluice":
			# Real finite water. Cutting the plug at u2/v4 lets it fall onto
			# the rotor below. A diverted flow can keep that wheel dry.
			for v in range(1,5):
				_piece(1,v,"column")
				_piece(3,v,"wall")
			for v in range(1,4):_put(2,v,"water")
			_piece(2,4,"wall","plug")
			_piece(2,6,"rotor","rotor")
			if style%2==1:_piece(5,6,"lever","valve")
		"weight":
			# Rear hanging beam, sacrificial toe and a single free keystone.
			for v in range(1,5):_piece(1,v,"column")
			_piece(2,4,"beam")
			_piece(3,4,"wall","plug")
			_put(3,3,"dense")
			_room["weight"]=_cell(3,3)
			_piece(3,6,"plate","plate")
			_piece(1,6,"lever","release")
		"step":
			_piece(4,6,"plate","plate")
			_piece(1,6,"crate")
			_piece(2,5,"tablet","marker")
			for v in range(1,4):_piece(12,v,"beam" if v==3 else "wall")
		"lamps":
			_piece(2,6,"lever","first")
			_piece(8,5,"lever","second")
			_piece(3,5,"tablet","marker")
			_piece(8,6,"wall")
			if style%2==0:
				_piece(2,2,"beam")
				_piece(2,3,"column")
