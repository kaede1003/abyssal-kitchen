extends RefCounted
## Crash-safe rotation. The previous healthy file is kept until the next
## validated write. Moving to a different campaign clears the old backup.
const VERSION := 1
const PHASES := ["intro","base","dive","dinner","credits","space","ending","landing"]
const Catalog = preload("res://game/core/catalog.gd")
var folder: String = "user://"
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
	if value.day < 1 or value.biome not in range(3) or value.fuel not in range(13) or value.clues not in range(4) or value.repaired not in range(4):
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
	return value.get("planet") is String and value.get("log") is Array and value.get("weapon") in ["pulse","blade"]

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
	return {}

func exists(slot: int) -> bool:
	return FileAccess.file_exists(_path(slot)) or FileAccess.file_exists(_path(slot)+".bak") or FileAccess.file_exists(_path(slot)+".tmp")

func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

func write(slot: int, value: Dictionary, replace: bool = false) -> bool:
	if slot < 1 or slot > 3 or not _valid(value):
		return false
	var path := _path(slot)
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
