extends RefCounted
## Imported movies can start in the middle of a live scene. Check shapes
## used directly by the scene constructors, then apply the campaign codec's
## own rules. This validator never creates a scene, takes a save slot or
## mutates the current playthrough.
const Nav=preload("res://game/core/navigation.gd")
const FOES:=["crab","bat","mole","slime","golem","sun_tail","fruit_ape","skater","hound","hunt","boss"]


static func _number(v:Variant)->bool:
	return (v is int or v is float) and is_finite(v) and absf(v)<1.e9


static func _point(v:Variant)->bool:
	if not v is Array or v.size()!=2:return false
	return _number(v[0]) and _number(v[1]) and absf(v[0])<1.e5 and absf(v[1])<1.e5


static func _dive(d:Dictionary)->bool:
	for key in ["elapsed","hp","air","safe","fall","starved","deepest","vx","vy","reload","siphon","repair_wait","interval"]:
		if not _number(d.get(key,0)):return false
	if d.get("facing",1) not in [-1,1] or not d.get("death","") is String:return false
	for key in ["projectiles","rhythm","support","reflector","field_kit","convoy","chapters","reef","wilds","hearth","symbiont","hidden","trials","lifeboat","field_build","depth_events"]:
		if not d.get(key,{}) is Dictionary:return false
	var shots:Dictionary=d.get("projectiles",{})
	if not shots.get("modes",[]) is Array or not shots.get("flying",[]) is Array:return false
	if shots.get("flying",[]).size()>512:return false
	for row in shots.get("flying",[]):
		if not row is Array or row.size()!=7 or row[0] not in ["scatter","pulse"] or not row[6] is bool:return false
		for i in range(1,6):
			if not _number(row[i]):return false
	if not d.get("rope",[]) is Array or d.get("rope",[]).size()>8192:return false
	for p in d.get("rope",[]):
		if not _point(p):return false
	if not d.get("foes",[]) is Array or d.get("foes",[]).size()>4096:return false
	for m in d.get("foes",[]):
		if not m is Dictionary or m.get("kind") not in FOES:return false
		for key in ["p","target","home","vel"]:
			if not _point(m.get(key)):return false
		for key in ["hp","total","cool","timer","facing"]:
			if not _number(m.get(key)):return false
		if not m.get("state") is String or m.get("elite",0) not in [0,26,58,92]:return false
		if m.has("plates"):
			if not m.plates is Array or m.plates.size()!=6:return false
			for hp in m.plates:
				if not _number(hp):return false
		for point in m.get("track",[]) if m.get("track",[]) is Array else []:
			if not _point(point):return false
	if d.has("bombs"):
		if not d.bombs is Array or d.bombs.size() > 64:return false
		for b in d.bombs:
			if not b is Array or b.size() != 6:return false
			for bi in 6:
				if not _number(b[bi]):return false
	return true


static func _field(world:Dictionary)->bool:
	for key in ["atlas","continent","strata","tunnels","life","sites","flora","elites","elite_hp","sluice","air","shops"]:
		if not world.get(key,{}) is Dictionary:return false
	if not world.get("seen","") is String or world.get("seen","").length()>1024*1024:return false
	if not world.get("caches",[]) is Array:return false
	for cache in world.get("caches",[]):
		if not cache is Dictionary or not cache.get("kind") is String or not _number(cache.get("x")) or not _number(cache.get("y")):return false
		if not cache.get("items",{}) is Dictionary:return false
	var layers:Dictionary=world.get("strata",{})
	for key in ["tick","remain"]:
		if not _number(layers.get(key,0)):return false
	for key in ["solid","loose","pools","glass","tempered"]:
		if not layers.get(key,[]) is Array:return false
		var size:=6 if key=="loose" else (3 if key=="pools" else 2)
		for row in layers.get(key,[]):
			if not row is Array or row.size()!=size or not row[0] is int or row[0]<0 or row[0]>1000000:return false
			for i in range(1,size):
				if i==1 and key in ["solid","loose"]:
					if not row[i] is String:return false
				elif not _number(row[i]):return false
	for key in ["dirty","awake"]:
		if not layers.get(key,[]) is Array:return false
		for idx in layers.get(key,[]):
			if not idx is int:return false
	var atlas:Dictionary=world.get("atlas",{})
	if not atlas.get("hold",{}) is Dictionary:return false
	var decoded:=0
	for entry in atlas.get("hold",{}).values():
		if not entry is Dictionary or not entry.get("size") is int or entry.size<=0 or entry.size>12*1024*1024:return false
		if not entry.get("data") is String or entry.data.is_empty() or entry.data.length()>18*1024*1024:return false
		decoded+=entry.size
		if decoded>128*1024*1024:return false
	return true


static func _kitchen(d:Dictionary)->bool:
	if d.is_empty():return true
	if d.get("stage") not in ["prep","service","report"] or not d.get("report") is Dictionary:return false
	if not d.get("queue") is Array or d.queue.size()>512 or not d.get("slots") is Array:return false
	if d.slots.is_empty() or d.slots.size()>32 or not d.get("special") is String:return false
	if not d.get("index") is int or d.index<0 or d.index>d.queue.size():return false
	if not d.get("ticket") is int or d.ticket< -1 or d.ticket>=d.slots.size():return false
	for row in d.queue:
		if not row is Dictionary or not row.get("kind") is String or not _number(row.get("limit")):return false
	for guest in d.slots:
		if not guest is Dictionary:return false
		if not guest.is_empty() and (not guest.get("kind") is String or not guest.get("state") is String):return false
	return true


static func valid(s:Dictionary)->bool:
	for key in ["dive","world","dinner","solar","flight","landing","book","debrief"]:
		if not s.get(key) is Dictionary:return false
	for key in ["routes","modules","log","news","contracts"]:
		if not s.get(key) is Array:return false
	for key in ["hull","look","climate","site_x","day","seed_id","total_days","credits","rep","intro_page"]:
		if not s.get(key) is int or not _number(s[key]):return false
	if s.site_x< -1024 or s.site_x>1024 or not _field(s.world) or not _dive(s.dive) or not _kitchen(s.dinner):return false
	if not s.solar.get("archive",{}) is Dictionary or s.solar.get("archive",{}).size()>Nav.ORBITS:return false
	for archive in s.solar.get("archive",{}).values():
		if not archive is Dictionary or not archive.get("world") is Dictionary or not _field(archive.world):return false
	if s.routes.size()>Nav.ORBITS:return false
	for route in s.routes:
		if not route is Dictionary or not route.get("seed_id") is int or not route.get("planet") is String:return false
		if route.get("biome") not in [0,1,2] or not _number(route.get("phase_mrad")):return false
	if not s.flight.is_empty():
		if not s.flight.get("at") is int or not s.flight.get("target") is int:return false
		if s.flight.at< -1 or s.flight.at>=Nav.ORBITS or s.flight.target< -1 or s.flight.target>Nav.GATE:return false
		for key in ["elapsed","duration","spent","legs"]:
			if not _number(s.flight.get(key)):return false
	return true
