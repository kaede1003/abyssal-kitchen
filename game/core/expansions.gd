extends RefCounted
## Small, declarative DLC boundary. No pack scripts or filesystem references.
const Catalog = preload("res://game/core/catalog.gd")

var packs: Array[String] = []
var errors: Array[String] = []
var contracts: Array[Dictionary] = []
var names: Dictionary = {0:[],1:[],2:[]}

func scan() -> void:
	packs.clear()
	errors.clear()
	contracts.clear()
	names = {0:[],1:[],2:[]}
	for folder in ["res://extensions", "user://packs"]:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		var files := DirAccess.get_files_at(folder)
		files.sort()
		for file in files:
			if not file.ends_with(".kitchen.json"):
				continue
			var f := FileAccess.open(folder.path_join(file), FileAccess.READ)
			if f == null or f.get_length() > 262144 or not install(JSON.parse_string(f.get_as_text())):
				errors.append(file)

func _number(v: Variant, low: int, high: int) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and v == int(v) and v >= low and v <= high

func _name(v: Variant, width: int) -> bool:
	return v is String and v.strip_edges().length() > 0 and v.length() <= width and v.validate_filename() == v and not "\n" in v

func install(data: Variant) -> bool:
	if not data is Dictionary or data.get("api") != 1 or not _name(data.get("id"), 36):
		return false
	if data.id in packs or not data.id.is_valid_ascii_identifier():
		return false
	var qs: Variant = data.get("contracts", [])
	var ns: Variant = data.get("planets", [])
	if not qs is Array or not ns is Array or qs.size() + ns.size() > 128 or qs.size()+ns.size()==0:
		return false
	for q in qs:
		if not q is Dictionary or not _name(q.get("client"), 7) or not q.get("item") in Catalog.ITEMS:
			return false
		if Catalog.ITEMS[q.item][3] == 0 or not _number(q.get("qty"),1,8) or not _number(q.get("reward"),1,500):
			return false
	for n in ns:
		if not n is Dictionary or not _number(n.get("biome"),0,2) or not _name(n.get("prefix"), 4):
			return false
	for q in qs:
		contracts.append({"client":q.client, "item":q.item, "qty":int(q.qty), "reward":int(q.reward)})
	for n in ns:
		names[int(n.biome)].append(n.prefix)
	packs.append(data.id)
	return true
