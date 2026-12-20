extends RefCounted
## Only the visible part of a liquid can contain a bubble. The physics
## fill is flat at tile centres, but the renderer slopes it at the banks.
const Surface=preload("res://game/world/cavern_art.gd")
const TILE:=20.
const LIQUIDS:=["water","swamp","lava"]
const RIM:=[Vector2(0,-3),Vector2(-2,-2),Vector2(2,-2),Vector2(-3,0),Vector2(3,0),
	Vector2(-2,2),Vector2(2,2),Vector2(0,3)]
var sample:=Surface.Block.new()


func _covered(cave,p:Vector2,fluid:String)->bool:
	if cave.fluid_at(p)!=fluid:return false
	var x:=floori(p.x/TILE)
	var y:=floori(p.y/TILE)
	if cave.tile(x,y)!=fluid:return false
	var at:=p-Vector2(x,y)*TILE
	var stream=cave.physics.stream(y*cave.width+cave.half_width+x)
	if stream and stream.touches(at.x,at.y):return true
	var height:=roundi(cave.fluid_level(x,y)*TILE)
	if height<=2:return false
	if stream or cave.tile(x,y-1)!=fluid or cave.fluid_level(x,y-1)<=.10:
		sample.cell=Vector2i(x,y)
		sample.kind=fluid
		sample.height=height
		sample.above=true
		Surface._profile(cave,sample)
		if not sample.section.is_empty():height=sample.section[floori(at.x/2.)]
	return at.y>=TILE-height


func fits(cave,p:Vector2,fluid:String)->bool:
	if fluid not in LIQUIDS:return false
	var center:=p.round()
	if not _covered(cave,center,fluid):return false
	for offset:Vector2 in RIM:
		if not _covered(cave,center+offset,fluid):return false
	return true
