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
static var _portrait_cache:Dictionary={}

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
