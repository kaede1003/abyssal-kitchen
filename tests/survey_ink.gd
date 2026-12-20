extends Node
## Exercise the same raster used by the pocket glass and the survey panel.
## Deliberately track terrain reads. A pixel comparison alone would miss a
## hidden cell being sampled to shade a neighbouring mineral.
const Ink = preload("res://game/world/survey_ink.gd")
const Journal = preload("res://game/world/dive_journal.gd")
const CLIP := Rect2i(-2,0,5,3)
var checks:=0
var failed:=0


class Field:
	var width:=97
	var half_width:=48
	var seed_id:=42
	var gate:=Vector2i(1,1)
	var sites=null
	var reads:={}
	var sample:={}
	var level:=1.0

	func tile(x:int,y:int)->String:
		var p:=Vector2i(x,y)
		reads[p]=true
		return sample.get(p,"rock")

	func fluid_level(x:int,y:int)->float:
		reads[Vector2i(x,y)]=true
		return level


class Survey:
	var cave:=Field.new()
	var seen:=PackedByteArray()
	var sight:={"visible":PackedByteArray(),"_revision":0}
	var elapsed:=0.0
	var caches:=[]
	var ORE_COLORS:={"ore":"ffa575","crystal":"57ecff"}

	func _init()->void:
		seen.resize(97*81)
		sight.visible.resize(97*81)

	func cell(p:Vector2i,key:String,fog:int)->void:
		cave.sample[p]=key
		seen[p.y*97+p.x+48]=int(fog>0)
		sight.visible[p.y*97+p.x+48]=int(fog>1)
		sight._revision+=1


func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(msg)


func _ready()->void:
	Game.test_mode=true
	Game.new_scenario("story",42)
	var remote:={"rope":{"anchor":Vector2(-190,-9)},"TILE":20}
	check(Journal.Legend.shaft(remote)==Vector2i(-10,0),"Remote winch follows the attachment")
	check(Journal.Legend.berth(remote)==Vector2i(6,0),"Crashed ship stays east of the central shaft")
	Game.s.world.district=1
	check(Journal.Legend.berth(remote).y<0,"No duplicate hull on another chart")
	Game.s.mode="endless"
	check(Journal.Legend.berth(remote)==Journal.Legend.shaft(remote),"Free-flight ship tracks the selected dock")
	Game.s.mode="story"
	Game.s.world.district=0
	var ink:=Ink.new()
	var field:=Survey.new()
	var copper:=Vector2i(0,1)
	var secret:=copper+Vector2i.RIGHT
	field.cell(copper,"ore",2)
	field.cell(secret,"ore",0)
	field.caches.append({"x":1,"y":1,"kind":"lost","items":{"ore":1}})
	check(ink.nearby(field,CLIP,7),"First survey must paint")
	check(not ink.nearby(field,CLIP,7),"Reuse stationary backing")
	check(ink.known(copper) and not ink.known(secret),"Read only surveyed tiles")
	var before:=ink._paper.get_data()
	check(ink._paper.get_pixel(21,10).a==0.,"No ink extends beyond the survey")
	var info:=Journal.Legend.read(field,ink.cells(),CLIP)
	check(info.pins.is_empty() and info.losses.is_empty(),"Unseen cache and gate must remain secret")
	for kind in ["lava","air","crystal","ore"]:
		field.cell(secret,kind,0)
		check(not ink.nearby(field,CLIP,7),"Hidden change does not repaint")
		check(not field.cave.reads.has(secret) and ink._paper.get_data()==before,"No hidden neighbour joins")
	field.cell(secret,"ore",2)
	check(ink.nearby(field,CLIP,7),"Discovered neighbour repaints")
	info=Journal.Legend.read(field,ink.cells(),CLIP)
	check(info.pins.size()==2 and info.losses==[secret],"Recovered both signals")
	var edge:=ink._paper.get_pixel(20,10)
	check(edge.is_equal_approx(ink._paper.get_pixel(21,10)) and edge.r>edge.b,"Seam joined across tile boundary")
	field.cell(secret,"crystal",2)
	ink.nearby(field,CLIP,7)
	check(ink._paper.get_pixel(20,10)!=edge,"Unlike ores stay separate")
	var live:=ink._paper.get_pixel(16,10)
	field.cell(copper,"ore",1)
	ink.nearby(field,CLIP,7)
	var dim:=ink._paper.get_pixel(16,10)
	check(dim.a>0.99 and dim.s<live.s,"Memory remains surveyed in muted colour")
	field.cell(copper,"water",2)
	ink.nearby(field,CLIP,7)
	var full:=ink._paper.get_pixel(17,9)
	field.cave.level=.4
	field.elapsed+=.12
	check(ink.nearby(field,CLIP,7) and ink._paper.get_pixel(17,9)!=full,"Fluid level changes without breaking a wall")
	for size in [2,3,4,6,7,12,19,24,36,42]:
		check(ink.nearby(field,CLIP,size),"Resize %d"%size)
		check(ink._paper.get_size()==CLIP.size*size and ink._paper.get_pixel(0,0).a==0.,"No overdraw %d"%size)
	check(not ink.nearby(field,CLIP,42),"Cache handles the highest zoom")
	# Compare every pixel to a fresh image while scrolling, uncovering
	# mineral seams, breaking their support and changing water levels.
	for x in range(-12,13):
		for y in 12:
			field.cell(Vector2i(x,y),["air","rock","ore","water","crystal"][(x+2*y+15)%5],2)
	var window:=Rect2i(-4,2,8,6)
	var cache:=Ink.new()
	for i in 24:
		window.position=Vector2i(i%12-7,(i/3)%5)
		var p:=window.position+Vector2i(4,2)
		field.cell(p,"water" if i%3==0 else "air",i%3)
		field.cave.level=(i%8+1)/8.
		for chart in [false,true]:
			var fresh:=Ink.new()
			if chart:
				cache._refresh(field,window,7,field.cave.sample)
				fresh._refresh(field,window,7,field.cave.sample)
			else:
				ink.nearby(field,window,7)
				fresh.nearby(field,window,7)
			var painted:=cache if chart else ink
			check(painted._paper.get_data()==fresh._paper.get_data(),"Stale pixels at step "+str(i))
	await Sound.shutdown()
	print("SURVEY INK · %d checks | %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))
