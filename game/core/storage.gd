extends RefCounted
## Crash-safe rotation. The previous healthy file is kept until the next
## validated write. Moving to a different campaign clears the old backup.
const VERSION := 1
const PHASES := ["intro","base","dive","dinner","credits","space","ending","landing"]
const Catalog = preload("res://game/core/catalog.gd")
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
func _ledger_valid(value: Dictionary) -> bool:
	if not Freight.valid(value):return false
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
	if value.get("hull",0) not in range(5) or value.get("look",0) not in range(96) or value.get("climate",0) not in range(8):
		return false
	if value.fuel<0 or value.fuel>int([12,12,14,11,14][value.get("hull",0)]):
		return false
	if not value.get("protection",{}) is Dictionary:return false
	for part in value.get("protection",{}):
		var tier:Variant=value.protection[part]
		if not tier is int or tier<0 or tier>(8 if part=="bit" else 3):return false
	var plan:Variant=value.world.get("continent",{})
	if not plan is Dictionary:return false
	if value.world.has("continent") and (plan.get("version")!=1 or not plan.get("story") is bool):return false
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
		if not value.gear.get(key) in range(1,5):
			return false
	for key in Catalog.SHOP:
		if not value.shop.get(key) in range(0,3):
			return false
	for k in ["bag","stock","consumables"]:
		for id in value[k]:
			if not value[k][id] is int or value[k][id]<0:
				return false
	return value.get("planet") is String and value.get("log") is Array and Arsenal.valid(value) and _ledger_valid(value)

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
