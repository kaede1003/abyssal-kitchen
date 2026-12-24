extends Node
## A passive instrument. The planet owns time, including during replay.
## The service day, launch rules and menu selection never depend on this HUD.
const UI=preload("res://game/ui/ui.gd")
const B=preload("res://game/ui/breeze.gd")
const PlanetSky=preload("res://game/core/planet_sky.gd")
const PALETTE:=[Color("1f5d7a"),Color("9a520d"),Color("24577d"),Color("256873"),
	Color("16695e"),Color("673b82"),Color("45681c"),Color("a83b24")]
# Highlight / body / shadow runs for the eight quieter fronts.
# The moon above still tells the time when a night sky clears.
const QUIET:=[
	".........hhh/........hh.hh/...........hh/..hhhhhhhhh/............./mmmmmmmmmmmmmm/.............mm/....mmmmmm...mm/.........mm.mm/.......dmm",
	".........hh/........hmhh/.......hmmmmm/.....hhmmmmdmm/....hmmmmmm.ddm/..hhmmmmmm....dm/.hmmmddmm/mmmdd..mmmmmm/.......ddmmmmmm",
	"............hh/........hhhmhh/......hhmmmmhh/.....hmmmhmmhh/.....mmmhmmmm/.....mmhmmmm/.....dhmmmd/..mmmhmdd/....mh/..mm.mm/.mm...d",
	".......h/...h...h...h/...hh.hhh.hh/....h..h..h/.....m.h.m/..mmmmhhhmmmm/.....m.h.m/....m..h..m/...mm.mmm.mm/...m...m...m/.......m",
	".........hhh/.......hh...hh/..hhh.hh.....hh/.h..hhh........h/............./.....mmmm/..mmm...mmm...m/.m........mmmm",
	"..........h/..........h/...m.....hhh/..mmm..hhhhh.hh/...m.....hhh/..........h/......m...h/....mmmmm/.....mmm/......m",
	".........hhh/.......hm...h/...hh.hh...hh/..h..h...hmmm/.....mm.mmd/..mmmmmmmmmmm/.m...........m/.....ddddddd/..ddd.......d",
	".......h/......hh/.....hmm/.....hmmm...h/...h.hhhhmm.hh/..hmhh....hmmh/..hmh..h..hmmd/.dmhh.hhh.hmd/...mmhhhhmmd/....dddddd"]
const EDGE:=Color("2b1b0e")
const RIM:=Color("7d5830")
var conditions:=""
var stamp:=""
var observed:Dictionary={}
var minute:=-1
var twilight:=""
var gust:=0
var level:=0
var delay:=0.
var _last_ticks:=-1


func _ready()->void:
	refresh()


func _process(dt:float)->void:
	if not get_parent().is_visible_in_tree():return
	var now_ticks:=PlanetSky.ticks(Game.s)
	delay-=dt
	if now_ticks!=_last_ticks or delay<=0.:
		_last_ticks=now_ticks
		delay=.125
		refresh()


func refresh()->void:
	_last_ticks=PlanetSky.ticks(Game.s)
	display(PlanetSky.sample(Game.s))


static func _light(sky:Dictionary)->String:
	if sky.dawn>.35:return "黎明"
	if sky.sunset>.35:return "黄昏"
	return "夜晚" if sky.night>=.5 else "白昼"


func display(sky:Dictionary)->void:
	var next_minute:=posmod(floori(float(sky.phase)*1440.+.000001),1440)
	var light:=_light(sky)
	var wind:=roundi(float(sky.wind)*3.)
	var intensity:int=PlanetSky.WEATHER[sky.id].find(sky.weather)
	var changed:bool=twilight!=light or wind!=gust or observed.get("weather")!=sky.weather or observed.get("id")!=sky.id
	if minute==next_minute and not changed and level==intensity:return
	observed=sky
	minute=next_minute
	stamp="%02d:%02d"%[minute/60,minute%60]
	twilight=light
	gust=wind
	level=intensity
	var ctrl:Control=get_parent()
	ctrl.queue_redraw()
	if not changed:return
	var breeze:="风向东" if gust>0 else "风向西" if gust<0 else "静风"
	var line:="当地时间  %s  %s  %s"%[twilight,str(sky.weather),breeze]
	ctrl.accessibility_name=line
	UI.tip(ctrl,line+"\n"+conditions)


func draw_meter(b:Control)->void:
	if observed.is_empty():return
	b.draw_line(Vector2(0,11),Vector2(0,77),Color("7d583058"),1.)
	var hue:Color=PALETTE[observed.id]
	var sunlight:=twilight in ["黎明","黄昏"]
	var moon:=twilight=="夜晚"
	var color:=Color("2e4a70") if moon else Color("9a520d") if sunlight else B.White
	UI.Cast.item(b,Vector2(27,24),"moon" if moon else "sun",2.45)
	if sunlight:
		b.draw_rect(Rect2(10,27,34,11),Color("f3e5c7"))
		b.draw_rect(Rect2(11,27,32,2),Color("c97b28"))
		b.draw_rect(Rect2(17,31,18,2),Color("b45828"))
		b.draw_rect(Rect2(26,35,11,2),Color("9e3d28"))
	B.text(b,Vector2(49,33),stamp,25,color,83)
	_windsock(b,hue)
	_symbol(b,int(observed.id),hue)
	B.text(b,Vector2(49,72),observed.weather,21,hue,b.size.x-56)


func _windsock(b:Control,col:Color)->void:
	var right:=gust>=0
	var p:=Vector2(139 if right else 162,17)
	var sign_x:=1 if right else -1
	var bright:=col if gust!=0 else RIM
	b.draw_rect(Rect2(p,Vector2(2,17)),RIM)
	b.draw_rect(Rect2(p-Vector2(1,2),Vector2(4,3)),B.Fog)
	b.draw_rect(Rect2(p+Vector2(-3,17),Vector2(8,2)),RIM)
	var count:=absi(gust)+1
	for k in count:
		var x:=p.x+sign_x*(k*5+4)-2
		var y:=p.y+1+k*(4-count)
		var h:=maxi(3,9-2*k)
		b.draw_rect(Rect2(x,y,5,h),bright if k%2==0 else Color("faf1dc"))


# Paint a small native-pixel glyph rather than shrinking a whole sky plate.
func _symbol(b:Control,id:int,col:Color)->void:
	var p:=Vector2(11,51)
	var light:=col.lightened(.40)
	var dark:=col.lerp(EDGE,.39)
	if level==0:
		var lines:PackedStringArray=QUIET[id].split("/")
		for y in lines.size():
			for x in lines[y].length():
				var k:=lines[y][x]
				if k==".":continue
				var tint:=light if k=="h" else dark if k=="d" else col
				b.draw_rect(Rect2(p+Vector2(x*2,y*2+1),Vector2(2,2)),tint)
		return
	if id in [1,4,6]:
		for k in range(1+level):
			var y:=p.y+3+7*k
			var x:=p.x+absi(1-k)*5
			if id==4:
				for u in 3:
					b.draw_rect(Rect2(x+8*u,y+(u%2)*2,8,3),light if k==0 else col)
			else:
				b.draw_rect(Rect2(x,y,25-3*k,3),light if k==0 else col)
				b.draw_rect(Rect2(x+26-3*k,y,3,3),dark)
		if id==1:
			b.draw_rect(Rect2(p.x,p.y,4,4),light)
			b.draw_rect(Rect2(p.x+26,p.y+16,5,5),col)
		if id==6 and level==2:b.draw_rect(Rect2(p.x+5,p.y+22,16,2),dark)
		return
	if id==0 and level==1:p.y+=3
	b.draw_rect(Rect2(p+Vector2(3,9),Vector2(28,6)),dark)
	b.draw_rect(Rect2(p+Vector2(1,8),Vector2(31,5)),col)
	b.draw_rect(Rect2(p+Vector2(4,5),Vector2(23,7)),col)
	b.draw_rect(Rect2(p+Vector2(10,1),Vector2(12,9)),col)
	b.draw_rect(Rect2(p+Vector2(11,1),Vector2(8,3)),light)
	b.draw_rect(Rect2(p+Vector2(4,5),Vector2(6,3)),light)
	if id==0 and level==1:return
	if id==7:
		for i in range(level+1):
			var q:=p+Vector2(5+i*11,16+i%2)
			if level==1:
				b.draw_rect(Rect2(q,Vector2(4,3)),light)
				b.draw_rect(Rect2(q+Vector2(5,4),Vector2(3,2)),col)
			else:
				b.draw_rect(Rect2(q,Vector2(4,7)),Color("ff6740"))
				b.draw_rect(Rect2(q+Vector2(1,3),Vector2(2,3)),B.Gold)
		return
	if id==5 and level==2:
		for i in 3:
			b.draw_rect(Rect2(p+Vector2(15-i*2,12+2*i),Vector2(6,3)),B.Gold)
			b.draw_rect(Rect2(p+Vector2(17-i*2,17+2*i),Vector2(5,3)),B.Gold)
		b.draw_rect(Rect2(p+Vector2(11,17),Vector2(11,2)),B.White)
	elif id!=5:
		for i in range(level+1):
			var q:=p+Vector2(6+i*10,17+(i%2)*2)
			if id==3:
				b.draw_rect(Rect2(q+Vector2(-2,2),Vector2(6,2)),light)
				b.draw_rect(Rect2(q,Vector2(2,6)),light)
			else:
				b.draw_rect(Rect2(q,Vector2(3,4)),col)
				b.draw_rect(Rect2(q+Vector2(-2,3),Vector2(3,3)),light)
