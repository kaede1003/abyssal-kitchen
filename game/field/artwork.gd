extends RefCounted
## Shared native pixel sheets. Regions are reused across pins, inventories and field entries.
const SOURCES := {
	"C":[preload("res://game/field/images/creatures.png"),16,128,112,0,160],
	"B":[preload("res://game/field/images/bosses.png"),4,128,112,0,16],
	"D":[preload("res://game/field/images/drops.png"),16,64,64,0,160],
	"P":[preload("res://game/field/images/products.png"),16,64,64,0,160],
	"O":[preload("res://game/field/images/relics.png"),16,64,64,0,48],
	"A":[preload("res://game/field/images/relics.png"),16,64,64,48,32],
	"K":[preload("res://game/field/images/icons.png"),8,64,64,0,16],
	"X":[preload("res://game/field/images/icons.png"),8,64,64,16,16],
	"W":[preload("res://game/field/images/icons.png"),8,64,64,32,8]
}
const MonsterLive2D = preload("res://game/art/monster_live2d.gd")

# Active combat species and Stratum Mid-Bosses mapped directly to their live
# commercial MonsterLive2D rigs so Bestiary illustrations match in-game 100%.
const LIVE_RIG_SPECIES := {
	"C005": "gecko",
	"C008": "crab",
	"C013": "bat",
	"C015": "mole",
	"C052": "slime",
	"C108": "hound",
	"C149": "golem",
	"C016": "tortoise",
	"C068": "jelly",
	"C152": "chronomoth",
	"C066": "arachnid",
}
const WARDEN_TONES := [
	"ffffff", "e2ff72", "ff9866", "ffc675", "fc8871", "77eaff", "64ffdf", "ec9aff",
	"9adfff", "4ebdff", "cd9aff", "f086d8", "7af6b7", "70d8ff", "ffb056", "ff772d", "ffba61",
]
const RIG_DISPLAY_SPECS := {
	"bat":        {"tier": "small",   "label": "小型",       "height": 64.0,  "world_h": 24.0,  "hover": 16.0, "width_ratio": 1.48, "foot_off": 0.0},
	"gecko":      {"tier": "small",   "label": "小型",       "height": 64.0,  "world_h": 24.0,  "hover": 0.0,  "width_ratio": 1.42, "foot_off": -2.0},
	"crab":       {"tier": "small",   "label": "小型",       "height": 74.0,  "world_h": 27.0,  "hover": 0.0,  "width_ratio": 1.24, "foot_off": -2.0},
	"slime":      {"tier": "medium",  "label": "中型",       "height": 96.0,  "world_h": 32.0,  "hover": 0.0,  "width_ratio": 0.92, "foot_off": -1.0},
	"mole":       {"tier": "medium",  "label": "中型",       "height": 102.0, "world_h": 34.0,  "hover": 0.0,  "width_ratio": 1.12, "foot_off": -2.0},
	"hound":      {"tier": "medium",  "label": "中型",       "height": 108.0, "world_h": 36.0,  "hover": 0.0,  "width_ratio": 1.26, "foot_off": -2.0},
	"golem":      {"tier": "large",   "label": "大型",       "height": 138.0, "world_h": 46.0,  "hover": 0.0,  "width_ratio": 1.16, "foot_off": -6.0},
	"tortoise":   {"tier": "midboss", "label": "巨型首领",   "height": 156.0, "world_h": 72.0,  "hover": 0.0,  "width_ratio": 1.32, "foot_off": -5.0},
	"chronomoth": {"tier": "midboss", "label": "巨型首领",   "height": 160.0, "world_h": 76.0,  "hover": 14.0, "width_ratio": 1.38, "foot_off": 0.0},
	"jelly":      {"tier": "midboss", "label": "巨型首领",   "height": 164.0, "world_h": 78.0,  "hover": 10.0, "width_ratio": 1.04, "foot_off": 0.0},
	"arachnid":   {"tier": "midboss", "label": "巨型首领",   "height": 168.0, "world_h": 84.0,  "hover": 0.0,  "width_ratio": 1.36, "foot_off": -4.0},
	"boss":       {"tier": "boss",    "label": "超巨型首领", "height": 188.0, "world_h": 132.0, "hover": 0.0,  "width_ratio": 1.06, "foot_off": -3.0},
}
static var _cache:Dictionary={}
static var _portrait_cache:Dictionary={}


static func live_rig_kind(id: String) -> String:
	if LIVE_RIG_SPECIES.has(id):
		return LIVE_RIG_SPECIES[id]
	# B001..B013, B015, B016 are rendered in-game by warden_rig.gd via MonsterLive2D "boss".
	# B014 (断层吞掘者) is rendered in-game by wyrm.gd using keepers/B014.png.
	if id.length() == 4 and id[0] == "B" and id != "B014":
		var no := int(id.substr(1))
		if no >= 1 and no <= 16 and "B%03d" % no == id:
			return "boss"
	return ""


static func uses_smooth_art(id: String) -> bool:
	if id.is_empty():
		return false
	return id[0] == "B" or not live_rig_kind(id).is_empty()


static func rig_tint(id: String) -> Color:
	if id.length() == 4 and id[0] == "B" and id != "B014":
		var no := clampi(int(id.substr(1)), 0, WARDEN_TONES.size() - 1)
		return Color.WHITE.lerp(Color(WARDEN_TONES[no]), 0.24)
	return Color.WHITE


static func size_profile(e: Dictionary) -> Dictionary:
	var id := str(e.get("id", ""))
	var rig := live_rig_kind(id)
	if not rig.is_empty() and RIG_DISPLAY_SPECS.has(rig):
		return RIG_DISPLAY_SPECS[rig]
	if id.length() == 4 and id[0] == "B":
		return {"tier": "boss", "label": "超巨型首领", "height": 182.0, "world_h": 132.0, "hover": 28.0, "width_ratio": 1.60, "foot_off": 0.0}
	var body := str(e.get("body", ""))
	var grade := str(e.get("grade", ""))
	var hover := 10.0 if body in ["漂浮", "水生"] else 0.0
	if id == "C001" or grade == "常见":
		var h := 66.0 if body in ["植物", "漂浮", "攀壁"] else 72.0
		return {"tier": "small", "label": "小型", "height": h, "world_h": 24.0, "hover": hover, "width_ratio": 1.08}
	if grade == "少见":
		var h := 94.0 if body in ["植物", "攀壁"] else 100.0
		return {"tier": "medium", "label": "中型", "height": h, "world_h": 34.0, "hover": hover, "width_ratio": 1.12}
	if grade == "珍奇":
		return {"tier": "large", "label": "大型", "height": 132.0, "world_h": 46.0, "hover": hover, "width_ratio": 1.16}
	# 稀有
	var rh := 106.0 if body in ["植物", "漂浮", "攀壁"] else 128.0
	var rtier := "medium" if rh < 120.0 else "large"
	var rlabel := "中型" if rtier == "medium" else "大型"
	return {"tier": rtier, "label": rlabel, "height": rh, "world_h": 36.0 if rtier == "medium" else 44.0, "hover": hover, "width_ratio": 1.14}


static func texture(id:String)->Texture2D:
	if _cache.has(id):
		return _cache[id]
	if id.length()!=4 or not SOURCES.has(id[0]):
		return null
	var sub:Array=SOURCES[id[0]]
	var no:=int(id.substr(1))-1
	if no<0 or no>=sub[5]:
		return null
	if id[0]=="B" and "B%03d"%(no+1)==id:
		# Preserve the 128 × 112 inventory slot while fitting narrow, tall
		# and horizontal bodies to it with their original proportions.
		var sprite:Texture2D=load("res://game/art/keepers/"+id+".png")
		var source:=sprite.get_image()
		if source.is_compressed():source.decompress()
		var image:=source.get_region(source.get_used_rect())
		var factor:=minf(128./image.get_width(),112./image.get_height())
		var extent:=Vector2i((Vector2(image.get_size())*factor).round())
		image.resize(extent.x,extent.y,Image.INTERPOLATE_LANCZOS)
		var tile:=Image.create(128,112,false,image.get_format())
		tile.blit_rect(image,Rect2i(Vector2i.ZERO,extent),(tile.get_size()-extent)/2)
		_cache[id]=ImageTexture.create_from_image(tile)
		return _cache[id]
	no+=int(sub[4])
	var tex:=AtlasTexture.new()
	tex.atlas=sub[0]
	tex.region=Rect2((no%int(sub[1]))*int(sub[2]),(no/int(sub[1]))*int(sub[3]),sub[2],sub[3])
	tex.filter_clip=true
	_cache[id]=tex
	return tex

static func portrait(id:String)->Texture2D:
	if id.length()==4 and id[0]=="B":
		if _portrait_cache.has(id):
			return _portrait_cache[id]
		var no:=int(id.substr(1))-1
		if no<0 or no>=int(SOURCES["B"][5]) or "B%03d"%(no+1)!=id:
			return null
		var sprite:Texture2D=load("res://game/art/keepers/"+id+".png")
		var source:=sprite.get_image()
		if source.is_compressed():source.decompress()
		var image:=source.get_region(source.get_used_rect())
		var factor:=minf(320./image.get_width(),280./image.get_height())
		if factor<1.0:
			var extent:=Vector2i((Vector2(image.get_size())*factor).round())
			image.resize(extent.x,extent.y,Image.INTERPOLATE_LANCZOS)
		_portrait_cache[id]=ImageTexture.create_from_image(image)
		return _portrait_cache[id]
	return texture(id)


const MEDAL_ATLAS_PATH := "res://game/art/v38/medals/medals_v38_atlas.png"
const MEDAL_ATLAS_COLS := 16
const MEDAL_ATLAS_TILE := 128
const MEDAL_ICON_SLOTS := {
	"C005": 0, "P001": 1, "A001": 2, "K001": 3, "C015": 4, "P011": 5, "A003": 6, "K002": 7,
	"C025": 8, "P021": 9, "A005": 10, "K003": 11, "C035": 12, "P031": 13, "A007": 14, "K004": 15,
	"C045": 16, "P041": 17, "A009": 18, "K005": 19, "C055": 20, "P051": 21, "A011": 22, "K006": 23,
	"C065": 24, "P061": 25, "A013": 26, "K007": 27, "C075": 28, "P071": 29, "A015": 30, "K008": 31,
	"C085": 32, "P081": 33, "A017": 34, "K009": 35, "C095": 36, "P091": 37, "A019": 38, "K010": 39,
	"C105": 40, "P101": 41, "A021": 42, "K011": 43, "C115": 44, "P111": 45, "A023": 46, "K012": 47,
	"C125": 48, "P121": 49, "A025": 50, "K013": 51, "C135": 52, "P132": 53, "A027": 54, "K014": 55,
	"C145": 56, "P141": 57, "A029": 58, "K015": 59, "C155": 60, "P151": 61, "A031": 62, "K016": 63,
	"C001": 64, "C031": 65, "D067": 66, "C068": 67, "C160": 68, "P002": 69, "P034": 70, "P050": 71,
	"D073": 72, "P142": 73, "P015": 74, "P133": 75, "P135": 76, "P147": 77, "X006": 78, "X014": 79,
	"X004": 80, "X016": 81, "W002": 82, "W003": 83, "W004": 84, "W005": 85, "W006": 86, "W007": 87,
	"W008": 88, "A012": 89, "A018": 90, "A020": 91, "A032": 92, "O028": 93, "O041": 94, "D096": 95,
}
static var _medal_atlas: Texture2D = null
static var _medal_cache: Dictionary = {}


static func _load_medal_atlas() -> Texture2D:
	if _medal_atlas != null:
		return _medal_atlas
	if ResourceLoader.exists(MEDAL_ATLAS_PATH):
		var res := ResourceLoader.load(MEDAL_ATLAS_PATH)
		if res is Texture2D:
			_medal_atlas = res
			return _medal_atlas
	var img := Image.new()
	var abs_path := ProjectSettings.globalize_path(MEDAL_ATLAS_PATH)
	if img.load(abs_path) == OK and not img.is_empty():
		img.generate_mipmaps()
		_medal_atlas = ImageTexture.create_from_image(img)
	return _medal_atlas


static func medal_texture(icon_id: String, medal_id: String = "") -> Texture2D:
	var cache_key := icon_id if not icon_id.is_empty() else medal_id
	if _medal_cache.has(cache_key):
		return _medal_cache[cache_key]
	var slot := -1
	if MEDAL_ICON_SLOTS.has(icon_id):
		slot = int(MEDAL_ICON_SLOTS[icon_id])
	elif medal_id.length() == 4 and medal_id[0] == "M":
		var idx := int(medal_id.substr(1)) - 1
		if idx >= 0 and idx < 96 and "M%03d" % (idx + 1) == medal_id:
			slot = idx
	if slot >= 0:
		var sheet := _load_medal_atlas()
		if sheet != null:
			var tex := AtlasTexture.new()
			tex.atlas = sheet
			tex.region = Rect2(
				(slot % MEDAL_ATLAS_COLS) * MEDAL_ATLAS_TILE,
				(slot / MEDAL_ATLAS_COLS) * MEDAL_ATLAS_TILE,
				MEDAL_ATLAS_TILE,
				MEDAL_ATLAS_TILE
			)
			tex.filter_clip = true
			_medal_cache[cache_key] = tex
			return tex
	return texture(icon_id)

