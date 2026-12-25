extends RefCounted
## Local wind signs. No stored discovery, random draws or replay state.
const Habitats=preload("res://game/world/habitats.gd")
const Current=preload("res://game/world/wind_current.gd")
const FRAME:=Rect2(-12,-12,504,294)
const INK:=Color("102032")
const GOLD:=Color("ffdb84")
const LIGHT:=Color("fff7ce")
const FLUID:={"water":Color("8deeff"),"swamp":Color("d2f476")}
const TONES:=[Color.WHITE,Color("79f5c5"),Color("ffcd94"),Color("ffb871"),
	Color("a5ef89"),Color("87e4f6"),Color("ffa8b1"),Color("e0afff"),Color("b3e5ff"),
	Color("74e5ea"),Color("b8bcff"),Color("fbaaee"),Color("ceea7a"),Color("8fbfff"),
	Color("ffc278"),Color("ff9267"),Color("deacff")]


static func _visible(d,p:Vector2i)->bool:
	if absi(p.x)>d.cave.half_width or p.y<0 or p.y>=d.cave.depth:return false
	var k:int=p.y*d.cave.width+p.x+d.cave.half_width
	return k<d.sight.visible.size() and d.sight.visible[k]


static func _lit(d,p:Vector2i)->bool:
	return _visible(d,p) and d.cave.tile(p.x,p.y) in Current.PASSABLE


static func _tone(d,p:Vector2i)->Color:
	return TONES[Habitats.zone_at(p.x,p.y,d.cave.seed_id,Game.s.climate)]


# Wind-current auto-glide is disabled; never show directional key prompts or tooltips.
static func prompt(_d)->Dictionary:
	return {}


static func tip(_d,_world:Vector2)->String:
	return ""


static func paint(_d,_c:CanvasItem,_cam:Vector2,_t:float)->void:
	return
