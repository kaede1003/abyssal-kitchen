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
static var _cache:Dictionary={}
static func texture(id:String)->Texture2D:
	if _cache.has(id):
		return _cache[id]
	if id.length()!=4 or not SOURCES.has(id[0]):
		return null
	var sub:Array=SOURCES[id[0]]
	var no:=int(id.substr(1))-1
	if no<0 or no>=sub[5]:
		return null
	no+=int(sub[4])
	var tex:=AtlasTexture.new()
	tex.atlas=sub[0]
	tex.region=Rect2((no%int(sub[1]))*int(sub[2]),(no/int(sub[1]))*int(sub[3]),sub[2],sub[3])
	tex.filter_clip=true
	_cache[id]=tex
	return tex
