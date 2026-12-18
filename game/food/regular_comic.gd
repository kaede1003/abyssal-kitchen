extends Control
## Three memories of the night shift. The caller handles pause, unlocking and
## replay. No items or affinity are touched by this player.
const UI = preload("res://game/ui/ui.gd")
const Opening = preload("res://game/art/opening.gd")
const Ink = preload("res://game/art/opening_ink.gd")
const Cast = preload("res://game/art/cast.gd")
const Art = preload("res://game/food/counter.gd")
const Vista = preload("res://game/art/vista.gd")
const Bay = preload("res://game/art/robot/bay.png")
const Caves = preload("res://game/art/horizons/biomes-1.png")
const Grotto = preload("res://game/art/horizons/biomes-2.png")
const Dawn = preload("res://game/art/vista/land1.png")
const Cosmos = preload("res://game/space/cosmos.gd")
const DURATION := 8.4
const START := [0.0,2.15,4.45]
const SOUNDS := {
	"moss":["serve","bubble","tea"],
	"mole":["dig","dig","clue"],
	"slug":["pickup","thruster","bell"],
}
signal closed

var frames:Array[Polygon2D]=[]
var ink:=Opening.Strokes.new()
var skip:Button
var kind:=""
var at:=0.0
var done:=false
var calm:=false

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	size=Vector2(1440,810)
	mouse_filter=Control.MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 3:
		var frame:=Polygon2D.new()
		frame.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
		var panel:=StripArt.new()
		panel.index=i
		frame.add_child(panel)
		add_child(frame)
		frames.append(frame)
	add_child(ink)
	skip=UI.button(self,"跳过",Rect2(1295,42,102,49),finish,"quiet",22)
	skip.focus_mode=Control.FOCUS_NONE
	skip.add_theme_stylebox_override("normal",UI.box(Color("141328da"),Ink.PAPER,3,2))
	skip.add_theme_stylebox_override("hover",UI.box(Color("aa442b"),Ink.PAPER,3,2))
	UI.tip(skip,"跳过漫画  ·  Esc / 空格 / Enter")

func play(who:String)->void:
	if done:return
	if not SOUNDS.has(who):
		finish()
		return
	kind=who
	calm=not Game.settings.motion
	at=0.0
	_compose()
	Sound.fx("open")

func _process(dt:float)->void:
	if done or kind.is_empty():return
	var previous:=at
	at+=dt
	if at>=DURATION:
		finish()
		return
	for i in 3:
		var start:float=START[i]
		if i>0 and previous<start and at>=start:Sound.fx("whoosh")
		if previous<start+.53 and at>=start+.53:Sound.fx(SOUNDS[kind][i])
	_compose()

func finish()->void:
	if done:return
	done=true
	closed.emit()
	queue_free()

func _input(event:InputEvent)->void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		finish()

func _draw()->void:
	draw_rect(UI.RECT,Ink.PAPER)
	draw_rect(Rect2(6,6,1428,798),Color("c9845f"),false,2)
	for i in 44:
		draw_rect(Rect2(i*33+7,11,3,3),Color("cc6f477f"))
		draw_rect(Rect2(i*33+7,796,3,3),Color("cc6f477f"))

func _compose()->void:
	# Two slanting gutters fold into place. All panels remain alive, with
	# a held composition after the last speech bubble.
	var split:=float(at>=START[1]) if calm else smoothstep(START[1],START[1]+.43,at)
	var sweep:=float(at>=START[2]) if calm else smoothstep(START[2],START[2]+.51,at)
	var a:=Vector2(24,24)
	var b:=Vector2(1416,24)
	var c:=Vector2(1416,786)
	var d:=Vector2(24,786)
	var l:=d.lerp(Vector2(24,426),split)
	var u:=b.lerp(Vector2(679,24),sweep)
	var v:=c.lerp(Vector2(552,786),sweep)
	var m:=v.lerp(u,split*lerpf(.64,.562,sweep))
	ink.frames.clear()
	_panel(0,PackedVector2Array([a,u,m,l]))
	_panel(1,PackedVector2Array([l,m,v,d]))
	_panel(2,PackedVector2Array([u,b,c,v]))
	ink.queue_redraw()

func _panel(i:int,poly:PackedVector2Array)->void:
	var f:=frames[i]
	var area:=Rect2(poly[0],Vector2.ZERO)
	for p in poly:area=area.expand(p)
	f.visible=area.size.x>10 and area.size.y>10
	if not f.visible:return
	ink.frames.append(poly)
	f.polygon=poly
	var pic:StripArt=f.get_child(0)
	pic.kind=kind
	pic.time=at-START[i]
	pic.calm=calm
	pic.t=.71 if calm else pic.time
	pic.box=area.size
	if i==1:pic.box.y=maxf(433,pic.box.y)
	if i==2:pic.box.x=864
	pic.position=area.position.round()
	pic.queue_redraw()


class StripArt extends Node2D:
	var kind:String
	var index:int
	var box:Vector2
	var time:float
	var t:float
	var calm:bool

	func _draw()->void:
		match kind:
			"moss":_moss()
			"mole":_mole()
			"slug":_slug()

	func _cover(tex:Texture2D,region:Rect2,tint:=Color.WHITE)->void:
		var scale_factor:=maxf(box.x/region.size.x,box.y/region.size.y)
		var crop:=box/scale_factor
		draw_texture_rect_region(tex,Rect2(Vector2.ZERO,box),Rect2(region.get_center()-crop*.5,crop),tint)

	func _glow(p:Vector2,r:float,color:Color,power:float)->void:
		Art.glow(self,p,Vector2.ONE*r,Color(color,power))

	func _dust(tone:Color,count:=38)->void:
		for i in count:
			var p:=box*Vector2(fposmod(i*.378+.017*sin(i*31+t),1),fposmod(i*.197-t*(.018+i%6*.003),1))
			var r:=2.0+sin(t*2+i*5.13)
			if i%7==0:Ink.star(self,p,r*2.9,tone)
			else:draw_rect(Rect2(p.round(),Vector2.ONE*r),tone)

	func _bay()->void:
		_cover(Bay,Rect2(75,40,1500,800),Color("ffded1"))
		draw_rect(Rect2(Vector2.ZERO,box),Color("35133761"))
		_glow(box*.6,box.y*.82,Color("fc9252"),.35)
		_dust(Color("ffd6699a"))

	func _bar(y:float)->void:
		draw_rect(Rect2(0,y,box.x,box.y-y+5),Color("3a192a"))
		draw_rect(Rect2(0,y+4,box.x,37),Color("a24938"))
		draw_rect(Rect2(0,y+7,box.x,21),Color("f7ab62"))
		draw_rect(Rect2(0,y+13,box.x,3),Color("ffe4a1"))
		for j in 38:
			draw_rect(Rect2((j*196)%1412,y+16+j%5*3,42+j*3,3),Color("8d282c57"))
		for x in range(0,int(box.x),139):
			draw_rect(Rect2(x+5,y+49,130,90),Color("6b2b32"))
			draw_rect(Rect2(x+15,y+58,110,76),Color("4c2331"))
			draw_circle(Vector2(x+70,y+69),6,Ink.GOLD)

	func _steam(p:Vector2,r:float)->void:
		_glow(p,r,Color("ffae47"),.47)
		for j in 3:
			for i in 8:
				var a:=fposmod(t*.56+i*.125+j*.31,1)
				var q:=p+r*Vector2(.19*(j-1)+a*.1*sin(7*a+t*3+j),-.25-.67*a)
				draw_circle(q,3+r*.07*a,Color(1,.94,.7,.65*(1-a)))

	func _say(p:Vector2,tail:Vector2,words:String,factor:=.82)->void:
		Ink.dialogue(self,box*p,box*tail,[words],time-.48,factor,calm)

	func _moss()->void:
		var r:=minf(box.y/400,box.x/600)
		if index==0:
			_bay()
			Cast.chef(self,box*Vector2(.28,1.06),t,1,"serve","none",r*12)
			Cast.guest(self,box*Vector2(.717,.98),t,"moss",-1,"sit",r*14)
			_bar(box.y*.765)
			var soup:=box*Vector2(.46,.687)
			_steam(soup,119*r)
			Cast.item(self,soup,"soup",11*r)
			Ink.lettering(self,box*Vector2(.515,.22),"咦？",50,-.11,time-.42,calm)
		elif index==1:
			_cover(Grotto,Rect2(6,480,822,451),Color("ffe3da"))
			_glow(box*Vector2(.41,.62),360,Color("ffa85e"),.43)
			_dust(Color("ffc865c1"))
			# A little leaf and a grown one, at the mushroom grove back home.
			var run:=1.0 if calm else smoothstep(.4,1.95,time)
			Cast.guest(self,box*Vector2(.22+.078*run,.91),t,"moss",1,"walk" if run<1 else "idle",r*6.7)
			Cast.guest(self,box*Vector2(.663,.92),t+.8,"moss",-1,"idle",r*10)
			Cast.item(self,box*Vector2(.522,.78),"soup",r*6.4)
			for j in 5:
				Cast.item(self,box*Vector2(.044+j*.219,1.01),"cap",r*(8+j%2*3))
			_say(Vector2(.42,.34),Vector2(.59,.525),"小青，开饭啦！")
		else:
			_bay()
			Ink.rays(self,box*.51,750,348,t,Color("ffdc7a59"),52)
			Cast.guest(self,box*Vector2(.573,.991),t,"moss",-1,"eat",26)
			_bar(box.y*.824)
			var bowl:=box*Vector2(.384,.774)
			_steam(bowl,193)
			Cast.item(self,bowl,"soup",17)
			Cast.item(self,box*Vector2(.684,.81),"cap",8)
			for j in 6:
				Ink.star(self,box*Vector2(.28+j%2*.565,.34+.148*(j/2)),13+8*sin(t*4+j),Ink.GOLD)
			_say(Vector2(.51,.164),Vector2(.46,.367),"和妈妈做的一样！",1.01)

	func _tracks()->void:
		var y:=box.y*.88
		draw_rect(Rect2(0,y,box.x,box.y-y+8),Ink.KEY)
		for j in range(0,int(box.x),88):
			draw_rect(Rect2(j,y+3,78,24),Color("813f39"))
			draw_rect(Rect2(j+4,y+6,69,4),Color("e58a5a"))
		for h in [0,24]:
			draw_rect(Rect2(0,y+h,box.x,11),Color("453553"))
			draw_rect(Rect2(0,y+h,box.x,3),Color("d7a479"))
			for j in range(14,int(box.x),44):draw_circle(Vector2(j,y+h+6),2.8,Ink.KEY)
		for k in 4:
			Cast.item(self,box*Vector2(.02+.044*k,1.0-.047*sin(k)), "ore",4.5+k)

	const SCARF := [
		"............####...........",
		"..##########ooRR#..........",
		".#LRRRRRRRllRRoR#####......",
		".#rRlllllLllrr#RRlllR##....",
		"..#orrRRRRRo#rr#rRRRRll##..",
		"...###rrr###Ro#.#oorrRRRR##",
		".....####.#rr#...###orr##..",
		".........#Ro#.......##o#...",
		".........###..........##...",
	]

	func _scarf(foot:Vector2,unit:float)->void:
		# The companion answers from the colder tunnel. Keep the same red
		# scarf under his lamp when the two arrive in the amber light.
		var p:=foot-Vector2(4.34,8.95-.4*sin(t*3.2))*unit
		draw_set_transform(p.round(),0,Vector2.ONE*unit*.48)
		for y in SCARF.size():
			for x in SCARF[y].length():
				var code:String=SCARF[y][x]
				if code==".":continue
				var flutter:=roundf(.12*(x-16)*sin(t*4)) if x>16 else 0.0
				draw_rect(Rect2(x,y+flutter,1,1),Cast.Rig.COLORS[code])
		draw_set_transform(Vector2.ZERO)

	func _mole()->void:
		var r:=minf(box.y/400,box.x/600)
		var tint:=Color("ffd090") if index!=1 else Color("7ec9fb")
		_cover(Caves,Rect2(845,9,816,447) if index!=1 else Rect2(7,477,822,452),tint)
		draw_rect(Rect2(Vector2.ZERO,box),Color("160f2355"))
		_dust(Color(tint,.62))
		_tracks()
		if index<2:
			var second:=index==1
			var foot:=box*Vector2(.65 if second else .314,.885)
			var face:=1 if not second else -1
			var lamp:=foot+Vector2(32*face,-181)*r
			var beam:=box*Vector2(.1 if second else .875,.49+.09*sin(t*2))
			Ink.polygon(self,PackedVector2Array([lamp,beam-Vector2(0,box.y*.255),beam+Vector2(0,box.y*.255)]),Color("ffe9ab39"))
			_glow(beam,box.y*.5,Ink.GOLD,.36)
			Cast.guest(self,foot,t,"mole",face,"idle",r*11.0)
			if second:_scarf(foot,r*11)
			_glow(lamp,84*r,Ink.GOLD,.61)
			Ink.star(self,lamp,13*r,Ink.WHITE)
			if second:
				var spark:=box*Vector2(.241,.53)
				_glow(spark,68+26*sin(t*6),Ink.GOLD,.8)
				Ink.star(self,spark,27+9*sin(t*6),Ink.WHITE)
				Ink.lettering(self,box*Vector2(.225,.41),"叮！",41,-.14,time-.47,calm)
				_say(Vector2(.518,.255),Vector2(.492,.552),"阿砾！")
			else:
				_say(Vector2(.682,.301),Vector2(.435,.503),"有人吗——",.95)
		else:
			_glow(box*.524,540,Color("ff8d38"),.45)
			Ink.rays(self,box*Vector2(.586,.58),720,302,t,Color("ffeeaa50"),49)
			var arrive:=1.0 if calm else smoothstep(.19,1.58,time)
			var a:=box*Vector2(.25+.14*arrive,.89)
			var b:=box*Vector2(.88-.12*arrive,.89)
			for who in 2:
				var foot:=a if who==0 else b
				Cast.guest(self,foot,t,"mole",1-2*who,"walk" if arrive<1 else "idle",18.7)
				if who==1:_scarf(foot,18.7)
				var light:=foot+Vector2(51-102*who,-303)
				_glow(light,92,Ink.GOLD,.57)
				Ink.star(self,light,22,Ink.WHITE)
			var meal:=a+Vector2(137,-97)
			_steam(meal,108)
			Cast.item(self,meal,"grill",11)
			_say(Vector2(.497,.204),Vector2(.571,.541),"还热着，分你一半。",.98)

	func _lunch(p:Vector2,r:float,n:int)->void:
		var corner:=p-Vector2(56,n*31)*r
		for j in n:
			var q:=corner+Vector2(0,31*j)*r
			draw_rect(Rect2(q,Vector2(112,35)*r),Ink.KEY)
			draw_rect(Rect2(q+Vector2(5,4)*r,Vector2(102,27)*r),Color("982630"))
			draw_rect(Rect2(q+Vector2(5,5)*r,Vector2(102,11)*r),Color("f35439"))
			draw_rect(Rect2(q+Vector2(9,6)*r,Vector2(88,4)*r),Color("ffbf67"))
			draw_rect(Rect2(q+Vector2(48,0)*r,Vector2(14,31)*r),Color("ffea9a"))
			draw_rect(Rect2(q+Vector2(9,18)*r,Vector2(26,6)*r),Color("ed933d"))
		for j in [-1,1]:
			var a:=p-Vector2(0,n*31)*r
			var b:=a+Vector2(j*23,-10)*r
			var c:=b+Vector2(-j*4,-13)*r
			draw_polyline(PackedVector2Array([a,b,c,a]),Ink.KEY,11*r)
			draw_polyline(PackedVector2Array([a,b,c,a]),Color("ffdc82"),5*r)

	func _slug()->void:
		var r:=minf(box.y/400,box.x/600)
		if index==0:
			_bay()
			Cast.guest(self,box*Vector2(.38,.784),t,"slug",1,"idle",13*r)
			_bar(box.y*.77)
			var full:=calm or time>.52
			_lunch(box*Vector2(.682,.83),r*1.38,3 if full else 2)
			if full:Ink.lettering(self,box*Vector2(.688,.287),"第三盒！",46,.12,time-.52,calm)
		elif index==1:
			_cover(Dawn,Rect2(5,982,465,194))
			_dust(Color("ffdea1ba"))
			_glow(box*Vector2(.56,.65),207,Color("ff9546"),.61)
			var p:=box*Vector2(.609,.502)
			var dock:=p+Vector2(-24,63)*r
			draw_rect(Rect2(dock,Vector2(box.x-dock.x,box.y-dock.y)),Color("252039"))
			for j in range(0,int(box.x-dock.x),84):
				var vent:=dock+Vector2(j+4,18)
				draw_rect(Rect2(vent,Vector2(76,box.y-vent.y)),Color("100e23"))
				for k in 4:draw_rect(Rect2(vent+Vector2(13+k*14,11),Vector2(5,16)),Color("973f31"))
			draw_rect(Rect2(dock,Vector2(box.x-dock.x,8)),Color("ce7d5a"))
			draw_rect(Rect2(dock,Vector2(box.x-dock.x,3)),Ink.GOLD)
			Vista.shuttle(self,p,t,1,0,r*9.4,1)
			var a:=box*Vector2(.32,.864)
			var b:=p+Vector2(-51,45)*r
			draw_rect(Rect2(b-Vector2(25,65)*r,Vector2(50,65)*r),Ink.KEY)
			draw_rect(Rect2(b-Vector2(20,60)*r,Vector2(40,57)*r),Color("ffb759"))
			draw_rect(Rect2(b-Vector2(17,53)*r,Vector2(34,50)*r),Color("723449"))
			_glow(b-Vector2(0,46)*r,66,Ink.GOLD,.36)
			draw_line(a,b,Ink.KEY,31*r)
			draw_line(a,b,Color("764857"),21*r)
			draw_line(a,b,Ink.GOLD,4*r)
			for k in 9:
				var pt:=a.lerp(b,k/9.0)
				draw_rect(Rect2(pt-Vector2(11,6)*r,Vector2(22,6)*r),Color("ffe58a"))
			draw_rect(Rect2(0,a.y,box.x,box.y-a.y+5),Color("151533"))
			draw_rect(Rect2(0,a.y,box.x,6),Color("e19b77"))
			var climb:=.50 if calm else smoothstep(.32,2.12,time)*.50
			var q:=a.lerp(b,climb)
			Cast.guest(self,q,t,"slug",1,"walk",4.6*r)
			_lunch(q+Vector2(-15,-51)*r,.33*r,3)
			Cast.chef(self,box*Vector2(.165,.866),t,1,"serve","none",6.8*r)
			_say(Vector2(.372,.295),Vector2(.237,.515),"一路顺风！")
		else:
			Cosmos.stars(self,t,t*2.1)
			Ink.speed(self,box,t*.59,-.17,Color("a8edff57"),30)
			var planet:=box*Vector2(.683,.422)
			_glow(planet,223,Color("6bbdff"),.53)
			draw_texture_rect_region(Dawn,Rect2(planet-Vector2(194,151),Vector2(389,302)),Rect2(491,981,189,147))
			draw_arc(box*Vector2(.586,.397),423,0,TAU,64,Ink.KEY,100)
			draw_arc(box*Vector2(.586,.397),394,0,TAU,64,Color("45647e"),49)
			draw_arc(box*Vector2(.586,.397),374,0,TAU,64,Color("f5b578"),9)
			_bar(box.y*.89)
			Cast.guest(self,box*Vector2(.392,.885),t,"slug",1,"idle",18)
			_lunch(box*Vector2(.743,.905),1.38,3)
			for j in 6:
				Ink.star(self,box*Vector2(.384+j%2*.47,.32+.184*(j/2)),9+6*sin(t*4+j),Ink.BLUE)
			_say(Vector2(.485,.157),Vector2(.46,.417),"星星，真近啊。",1.04)
