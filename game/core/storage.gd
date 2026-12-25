extends RefCounted
## Crash-safe rotation. The previous healthy file is kept until the next
## validated write. Moving to a different campaign clears the old backup.
const VERSION := 1
const PHASES := ["intro","base","dive","dinner","credits","space","ending","landing"]
const Catalog = preload("res://game/core/catalog.gd")
const Inlays = preload("res://game/core/inlays.gd")
const Outfit = preload("res://game/core/outfit.gd")
const Freight = preload("res://game/core/freight.gd")
const Arsenal = preload("res://game/world/arsenal.gd")
var folder: String = "user://"
var previous: String = ""
var recovered: bool = false

func _path(slot: int) -> String:
	return folder.path_join("voyage-%d.sav" % slot)

func _as_ints(value: Variant) -> Variant:
	# Godot's JSON parser returns all numbers as doubles. Restore exact integers
	# for grid indices, counts and levels, preserving fractional simulation time.
	if value is float and absf(value) <= 9007199254740991.0 and floorf(value) == value:
		return int(value)
	if value is Dictionary or value is Array:
		for k in (value.keys() if value is Dictionary else range(value.size())):
			value[k] = _as_ints(value[k])
	return value

# A checksum alone cannot tell if an incomplete transaction is playable.
# Validate only fields that have shipped. Older saves can omit them.
func _field_ledger(world:Dictionary)->bool:
	if not world.has("atlas"):return true
	var atlas:Variant=world.atlas
	if not atlas is Dictionary or atlas.get("v")!=1 or not atlas.get("required") is bool:return false
	if not world.get("district") is int or not world.district in range(24):return false
	if not world.get("theme") is int or not world.theme in range(1,17):return false
	for group in ["hold","stars","done","pages"]:
		if not atlas.get(group) is Dictionary:return false
		for station in atlas[group]:
			if not station is String or not station.is_valid_int():return false
			if int(station) not in range(24) or station!=str(int(station)):return false
			var record:Variant=atlas[group][station]
			match group:
				"hold":
					if not record is Dictionary or not record.get("size") is int:return false
					if record.size<=0 or record.size>12*1024*1024 or not record.get("data") is String:return false
					if record.data.is_empty() or int(station)==world.district:return false
				"stars":
					if not record is int or record not in [1,2,3]:return false
				"done":
					if not record is int or record<=0:return false
				"pages":
					if not record is Dictionary:return false
	if not world.get("hearths",{}) is Dictionary:return false
	for room in world.get("hearths",{}):
		if not room is String or room.length()!=4 or not room.begins_with("R"):return false
		var code:=int(room.substr(1))
		if code not in range(1,33) or room!="R%03d"%code:return false
		if not world.hearths[room] is int or world.hearths[room] not in range(5):return false
	if not atlas.get("letters",{}) is Dictionary:return false
	for entry in atlas.get("letters",{}):
		if not entry is String or entry!=str(int(entry)) or int(entry) not in range(24):return false
		if not atlas.letters[entry] is int or atlas.letters[entry] not in range(1,5):return false
	if atlas.has("kitchen"):
		var kitchen:Variant=atlas.kitchen
		if not kitchen is Dictionary or not kitchen.get("stamps") is Dictionary or not kitchen.get("layers") is Dictionary:return false
		if not kitchen.get("count") is int or kitchen.count<0 or kitchen.count>768:return false
		if not kitchen.get("pages") is int or kitchen.pages<0 or kitchen.pages>96:return false
		for mask in kitchen.stamps.values():
			if not mask is int or mask<0 or mask>4294967295:return false
		for n in kitchen.layers.values():
			if not n is int or n<0 or n>48:return false
	return true


func _ledger_valid(value: Dictionary) -> bool:
	if not _field_ledger(value.world):return false
	if value.has("research"):
		var book:Variant=value.research
		if not book is Dictionary or not book.get("stars",{}) is Dictionary or not book.get("levels",{}) is Dictionary:return false
		for n in book.get("stars",{}).values():
			if not n is int or n<0 or n>24:return false
		for n in book.get("levels",{}).values():
			if not n is int or n<0 or n>8:return false
	if not Freight.valid(value):return false
	if not preload("res://game/core/keepsakes.gd").valid(value):return false
	if not preload("res://game/world/chapters.gd").valid(value):return false
	if not preload("res://game/world/biosphere.gd").valid(value):return false
	if not preload("res://game/world/reef.gd").valid(value):return false
	if not preload("res://game/core/life_support.gd").valid(value):return false
	if not preload("res://game/world/convoy.gd").valid(value):return false
	if not preload("res://game/food/wild_tasting.gd").valid(value):return false
	if not preload("res://game/food/convoy_bento.gd").valid(value):return false
	if not preload("res://game/world/gate_reflector.gd").valid(value):return false
	if not preload("res://game/world/hidden_cache.gd").valid(value):return false
	if not preload("res://game/world/abyss_trials.gd").valid(value):return false
	if not preload("res://game/core/planet_stories.gd").valid(value):return false
	if not preload("res://game/world/lifeboats.gd").valid(value):return false
	if not preload("res://game/core/commissions.gd").valid(value):return false
	if not preload("res://game/core/journey.gd").valid(value):return false
	if not preload("res://game/core/deep_chef.gd").valid(value):return false
	if not preload("res://game/core/field_builds.gd").valid(value):return false
	var guests:Variant=value.get("regulars",{})
	if not guests is Dictionary or value.get("invited","") not in ["","moss","mole","slug"]:return false
	for guest in guests:
		var row:Variant=guests[guest]
		if guest not in ["moss","mole","slug"] or not row is Dictionary:return false
		if not row.get("visits") is int or row.visits<1 or row.get("last_dish") not in Catalog.RECIPES:return false
		if not row.get("chapter",0) is int or row.get("chapter",0) not in range(4):return false
	var catch:Variant=value.world.get("landing_catch",{})
	if not catch is Dictionary:return false
	if not catch.is_empty():
		if not catch.get("day") is int or not catch.get("food") is Dictionary:return false
		for id in catch.food:
			if not id is String or not catch.food[id] is int or catch.food[id]<0:return false
	var solar:Variant=value.get("solar",{})
	if not solar is Dictionary or not solar.get("contacts",{}) is Dictionary:return false
	for code in solar.get("contacts",{}):
		if not code is String or solar.contacts[code] not in [0,1,2]:return false
	if value.has("surface") and not value.surface is Dictionary:return false
	if value.has("rover") and not value.rover is Dictionary:return false
	return true


func _valid(value: Variant) -> bool:
	if not value is Dictionary or value.get("schema") != VERSION:
		return false
	if not value.get("phase") in PHASES or not value.get("mode") in ["story","endless"]:
		return false
	for k in ["gear","shop","bag","stock","stats","dive","world","dinner","report","consumables","quest","achievements"]:
		if not value.get(k) is Dictionary:
			return false
	for k in ["biome","seed_id","day","total_days","visited","fuel","rep","clues","repaired","credits","site_x"]:
		if not value.get(k) is int:
			return false
	if value.day < 1 or value.biome not in range(3) or value.clues not in range(4) or value.repaired not in range(4):
		return false
	if value.get("tide_shell",0) not in range(4) or value.get("tide_target",1) not in range(1,17):return false
	if not preload("res://game/world/weapon_fracture.gd").valid(value.dive.get("fractures",[])):return false
	if value.dive.has("prepared"):
		if not is_same(value.dive.prepared,true) or not value.world.get("atlas") is Dictionary:return false
		if not is_same(value.world.atlas.get("gulf"),true) or value.world.get("district") not in [13,15,18,23]:return false
	if value.dive.has("wind"):
		var wind:Variant=value.dive.wind
		if not wind is Dictionary or not value.world.get("atlas") is Dictionary or not is_same(value.world.atlas.get("gulf"),true):return false
		var pause:Variant=wind.get("brace",0.)
		if not (pause is float or pause is int) or not is_finite(pause) or pause<0. or pause>.6:return false
		for axis in ["x","y","next"]:
			if not wind.get(axis) is int or wind[axis]<(-512 if axis=="x" else 0) or wind[axis]>1024:return false
	var trail:Variant=value.dive.get("guard_trail",{})
	if not trail is Dictionary:return false
	var rest:Variant=trail.get("rest",0.)
	if not (rest is int or rest is float) or not is_finite(rest) or rest>86.:return false
	if value.get("hull",0) not in range(5) or value.get("look",0) not in range(96) or value.get("climate",0) not in range(8):
		return false
	if value.fuel<0 or value.fuel>int([12,12,14,11,14][value.get("hull",0)]):
		return false
	for field in ["jet","jet_delay"]:
		var reading:Variant=value.dive.get(field,0.)
		if not (reading is float or reading is int) or not is_finite(reading):return false
		if reading<0. or (field=="jet_delay" and reading>.38):return false
	if not value.get("protection",{}) is Dictionary:return false
	for part in value.get("protection",{}):
		var tier:Variant=value.protection[part]
		if not tier is int or tier<0 or tier>(8 if part=="bit" else 3):return false
	var plan:Variant=value.world.get("continent",{})
	if not plan is Dictionary:return false
	if value.world.has("continent") and (plan.get("version")!=1 or not plan.get("story") is bool):return false
	if not preload("res://game/world/planet_routes.gd").valid_relief(plan):return false
	if plan.has("routes") and (plan.routes!=2 or plan.get("story",false)):return false
	for k in ["book","field_stock","guards","charted","harvest"]:
		if not value.get(k,{}) is Dictionary:
			return false
	for k in ["seen","stars","fleet","earned"]:
		if not value.get("book",{}).get(k,{}) is Dictionary:return false
	for id in value.get("field_stock",{}):
		if not value.field_stock[id] is int or value.field_stock[id]<0:return false
	var guard:Variant=value.get("warden","B014")
	if not guard is String or guard.length()!=4 or not guard.begins_with("B") or not guard.substr(1).is_valid_int() or int(guard.substr(1)) not in range(1,17):
		return false
	for key in Catalog.GEAR:
		if not value.gear.get(key) in range(1,6):
			return false
	for key in Catalog.SHOP:
		if not value.shop.get(key) in range(0,3):
			return false
	for k in ["bag","stock","consumables"]:
		for id in value[k]:
			if not value[k][id] is int or value[k][id]<0:
				return false
	if not value.get("planet") is String or not value.get("log") is Array:return false
	if not Arsenal.valid(value) or not _ledger_valid(value):return false
	# Early saves had a fixed 1.5 s tank. Only the validated ratchet inlay
	# can exceed that amount, up to the same limit used when diving.
	var grade:=Outfit.level(value,"jet") if Outfit.enabled(value) else 3
	return value.dive.get("jet",0.)<=maxf(1.9,Inlays.jet_capacity(value,Outfit.JET[grade]+0.40))

func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()>32*1024*1024:
		return {}
	var digest := file.get_line()
	var body := file.get_buffer(file.get_length()-file.get_position()).get_string_from_utf8()
	if body.sha256_text()!=digest:
		return {}
	var value: Variant = _as_ints(JSON.parse_string(body))
	if not _valid(value):
		return {}
	value.play_seconds = float(value.get("play_seconds",0.0))
	# Early voyages stored just the active blade or gun.
	if not value.has("modules"):value.modules=[]
	if not value.has("gems"):value.gems=Arsenal.Gems.fresh()
	if not value.has("magazines"):value.magazines=Arsenal.Magazines.fresh()
	value.sidearm=Arsenal.spare(value)
	if not value.get("solar",{}).is_empty():
		value.solar.time=float(value.solar.get("time",0.0))
	if not value.get("flight",{}).is_empty():
		value.flight.elapsed=float(value.flight.get("elapsed",0.0))
		value.flight.duration=float(value.flight.get("duration",0.0))
	return value


func validate_bytes(raw: PackedByteArray) -> bool:
	if raw.is_empty() or raw.size() > 32 * 1024 * 1024:
		return false
	var text := raw.get_string_from_utf8()
	var nl := text.find("\n")
	if nl <= 0:
		return false
	var digest := text.substr(0, nl).strip_edges()
	var body := text.substr(nl + 1)
	if body.sha256_text() != digest:
		return false
	var value: Variant = _as_ints(JSON.parse_string(body))
	return _valid(value)

func load_slot(slot: int) -> Dictionary:
	recovered = false
	var path := _path(slot)
	for ext in ["", ".tmp", ".bak"]:
		var value := _read_file(path+ext)
		if not value.is_empty():
			recovered = not ext.is_empty()
			return value
	# An interrupted first migration can leave an invalid temporary file.
	# Never let it hide a readable legacy slot. A committed local campaign
	# always takes precedence over the old installation.
	if not previous.is_empty() and not FileAccess.file_exists(path) and not FileAccess.file_exists(path+".bak"):
		var old:=previous.path_join("voyage-%d.sav"%slot)
		for ext in ["",".tmp",".bak"]:
			var carried:=_read_file(old+ext)
			if not carried.is_empty():
				recovered=not ext.is_empty()
				return carried
	return {}

func exists(slot: int) -> bool:
	if _local_exists(slot):return true
	return not previous.is_empty() and not load_slot(slot).is_empty()

func _local_exists(slot:int)->bool:
	return FileAccess.file_exists(_path(slot)) or FileAccess.file_exists(_path(slot)+".bak") or FileAccess.file_exists(_path(slot)+".tmp")

func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

func delete_slot(slot: int) -> bool:
	if slot < 1 or slot > 3:
		return false
	var path := _path(slot)
	var had := _local_exists(slot)
	for ext in ["", ".bak", ".tmp"]:
		_remove(path + ext)
	if not previous.is_empty():
		var old := previous.path_join("voyage-%d.sav" % slot)
		for ext in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(old + ext):
				had = true
				_remove(old + ext)
	return had and not exists(slot)

func write(slot: int, value: Dictionary, replace: bool = false) -> bool:
	if slot < 1 or slot > 3 or not _valid(value):
		return false
	var path := _path(slot)
	# A power loss between validation and commit can leave the only valid
	# snapshot in .tmp. Preserve it before truncating that file.
	if FileAccess.file_exists(path+".tmp") and not _read_file(path+".tmp").is_empty() \
			and _read_file(path).is_empty() and _read_file(path+".bak").is_empty():
		_remove(path+".bak")
		if DirAccess.rename_absolute(path+".tmp",path+".bak")!=OK:
			return false
	var body := JSON.stringify(value, "", false, true)
	var file := FileAccess.open(path+".tmp", FileAccess.WRITE)
	if not file:
		return false
	file.store_line(body.sha256_text())
	file.store_string(body)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok or _read_file(path+".tmp").is_empty():
		_remove(path+".tmp")
		return false
	if FileAccess.file_exists(path):
		if not _read_file(path).is_empty():
			_remove(path+".bak")
			if DirAccess.rename_absolute(path, path+".bak") != OK:
				return false
		else:
			_remove(path)
	if DirAccess.rename_absolute(path+".tmp",path)!=OK:
		return false
	if replace:
		_remove(path+".bak")
	return true
