extends Node2D
## Six comic illustrations. The first three share a star field and a landing
## craft, then daylight, the galley and the live unfolding animation take over.
const Ink = preload("res://game/art/opening_ink.gd")
const Hulls = preload("res://game/art/hulls.gd")
const Cosmos = preload("res://game/space/cosmos.gd")
const Planet = preload("res://game/space/pixel_planet.gd")
const Vista = preload("res://game/art/vista.gd")
const Robot = preload("res://game/art/robot.gd")
const Cast = preload("res://game/art/cast.gd")
const Interior = preload("res://game/food/interior.gd")
const Flight = preload("res://game/art/flight.gd")
const GALLEY: Texture2D = preload("res://game/art/robot/bay.png")
const CRASH := 4.12
const KEY := Ink.KEY
const GOLD := Ink.GOLD
const WHITE := Ink.WHITE
const PAPER := Ink.PAPER
const RED := Ink.RED


class Stars extends Node2D:
	var area := Vector2.ONE
	var t := 0.0

	func _draw() -> void:
		draw_texture_rect(Cosmos.nebula(),Rect2(Vector2.ZERO,area),false)
		for i in 340:
			var x := area.x*fposmod(i*.8792+cos(i*16.26)*.11-t*(19+i%83)*.00084,1.0)
			var y := area.y*fposmod(.03+i*.23278+sin(i*87.32)*.22,1.0)
			var p := Vector2(x,y).round()
			var opacity := .38+.28*(1+sin(t*1.52+i*4))
			var color := Color(1,.84,.63,opacity) if i%6==3 else Color(.62,.87,1,opacity)
			draw_rect(Rect2(p,Vector2(1+i%3,1+i%3)),color)
			if i%46==0:
				Ink.star(self,p,5+opacity*7,color)


var shot := 0
var box := Vector2(1388,758)
var clock := 0.0
var t := 0.0
var reduced := false
var stars: Stars
var planet: Planet
var flight: Flight


func setup(index: int) -> void:
	shot = index
	if shot in [0,2]:
		stars = Stars.new()
		stars.show_behind_parent = true
		add_child(stars)
		if shot == 0:
			planet = Planet.new(Game.s.biome,Game.s.seed_id,133,true)
			stars.add_child(planet)
	if shot == 5:
		flight = Flight.new()
		flight.setup(Game.launch_site(),false,true)
		flight.sound = false
		flight.show_behind_parent = true
		add_child(flight)


func pose(area: Vector2, at: float, calm: bool) -> void:
	box = area
	clock = at
	reduced = calm
	t = 0.0 if reduced else at
	if stars:
		stars.area = box
		stars.t = t
		stars.queue_redraw()
		if planet:
			var r := minf(box.y/458.0,box.x/892.0)
			planet.point(box*Vector2(.795,.718),t,Vector2(-.67,-.72),r)
	if flight:
		var scale_factor := maxf(box.x/343.0,box.y/195.0)
		flight.scale = Vector2.ONE*scale_factor
		flight.position = Vector2(box.x*.565-240*scale_factor,box.y-206*scale_factor-33).round()
		flight.at = 4.52 if reduced else clampf(.57+(at-12.07)*1.23,.57,5.58)
		flight.queue_redraw()
	queue_redraw()


func _draw() -> void:
	if box.x < 6 or box.y < 6:
		return
	match shot:
		0: _voyage()
		1: _delivery()
		2: _collision()
		3: _fall()
		4: _pot()
		5: _arrival()


func _ship(center: Vector2, angle: float, zoom: float, power: float, broken: bool) -> void:
	draw_set_transform(center.round(),angle)
	Hulls.ship(self,Vector2.ZERO,t,1,power,zoom*6,broken)
	draw_set_transform(Vector2.ZERO)


func _belt(count: int, drive: float) -> void:
	for i in count:
		var x := (box.x+160)*fposmod(i*.61804+.134-drive*(i%7+1)*.013,1.0)-80
		var y := box.y*(.067+.224*sin(i*8.72)*sin(i*9.7)+(.72 if i%3==2 else 0.0))
		var size := (18+posmod(i*37,57))*maxf(.4,box.y/680)
		var tint := Color("c9cdffac") if i%4 else Color("c79f9688")
		Ink.rock(self,Vector2(x,y),size,i*.74+t*.062,i,tint)


func _voyage() -> void:
	var w := box.x
	var h := box.y
	_belt(19,t*.81)
	Ink.speed(self,box,t*1.55,-.10,Color("a0dce965"),32)
	var progress := 1.0 if reduced else smoothstep(0,1.06,clock)
	var zoom := minf(h/293.0,w/625.0)
	var center := box*Vector2(.485-.145*(1-progress),.49+.17*(1-progress))+Vector2(0,sin(t*3)*4)
	var angle := -.14+.026*sin(t*2.31)
	_ship(center,angle,zoom,.98,false)
	var run := 0.0 if reduced else fposmod(t*.18,1.0)
	Ink.rock(self,Vector2(w*(.08-.95*run),h*.92),h*.47,t*.29,0)
	Ink.rock(self,Vector2(w*(1.37-.59*run),h*.10),h*.54,-t*.26,1)
	if clock < .95 and not reduced:
		for i in 3:
			var length := clampf(1.0-clock*.77,0,1)
			var at := center+Vector2(-184*zoom,(-38+33*i)*zoom).rotated(angle)
			var end := at + Vector2(-267*zoom*length,13).rotated(angle)
			draw_colored_polygon(PackedVector2Array([at,end,at+Vector2(0,4+i*2)]),Color("97ffff87"))


func _cabin(morning: bool) -> void:
	var region := Rect2(820,0,824,860) if not morning else Rect2(452,0,1175,794)
	var factor := maxf(box.x/region.size.x,box.y/region.size.y)
	var crop := box/factor
	region = Rect2(region.get_center()-crop*.5,crop)
	var tint := Color("ffd3b7") if morning else Color("9fbfdf")
	draw_texture_rect_region(GALLEY,Rect2(Vector2.ZERO,box),region,tint)
	draw_rect(Rect2(Vector2.ZERO,box),Color("4b153b3c") if morning else Color("07193245"))
	for i in 30:
		var px := box.x*fposmod(i*.218+.137+sin(t*2+i)*.015,1.0)
		var py := box.y*fposmod(i*.413-t*.038,1.0)
		draw_rect(Rect2(px,py,2+i%4,2+i%4),Color("ffd7a072"))


func _delivery() -> void:
	_cabin(false)
	var startle := clock >= CRASH
	var full := smoothstep(430,725,box.y)
	var r := minf(box.y*1.05,box.x*.789)
	var shock := 0.0 if reduced or not startle else maxf(0,1-(clock-CRASH)*1.7)
	if startle:
		draw_rect(Rect2(Vector2.ZERO,box),Color(1,.16,.09,.12 if reduced else .14+.13*sin(clock*7)))
	var feet := Vector2(box.x*(.664-.014*full),box.y+r*(.197-.063*full))-Vector2(0,sin(shock*PI)*21.0)
	var face := feet-Vector2(r*.055,r*.70)
	var look := Robot.current_look(self)
	if startle and shock>.21:
		look = look/4*4+2
	Robot.draw(self,feet,t,-1,"serve","none",r/23.2,0,look)
	if startle and shock>0:
		var bang := Vector2(box.x*.934,face.y-13)
		Ink.lettering(self,bang,"！",52,.16,clock-CRASH,reduced)
	else:
		for i in 3:
			var p := feet+Vector2(-r*(.365+i*.063),-r*(.70-.024*i))
			Ink.star(self,p,8+5*sin(t*3.5+i*2.3),GOLD)
	if box.x > 426 and box.y > 230:
		var spot := box*Vector2(.350+.079*full,.26+.022*full)
		Ink.dialogue(self,spot,face-Vector2(r*(.172-.039*full),r*.063*full),["最后一单，","送完收工！"],clock-.918,.934+.066*full,reduced)


func _fire(p: Vector2, age: float, strength: float) -> void:
	var time := age if not reduced else .42
	var flare := (1.0-smoothstep(.15,.86,time))*strength
	for i in 11:
		var k := fposmod(time*.63+i*.371,1)
		var offset := Vector2(-152*k,-116*k+sin(k*6+i*2.58)*46)
		var origin := p+offset
		var radius := (17+i%3*8)*(1.0+k)*strength
		draw_circle(origin,radius+3,Color(KEY,1-k))
		draw_circle(origin,radius,Color(Color("663745") if i%2 else Color("48293b"),1-k))
		draw_circle(origin+Vector2(-.23,-.41)*radius,radius*.39,Color(.96,.44,.29,.56*(1-k)))
	for j in 4:
		var hue: Color = [KEY,RED,GOLD,WHITE][j]
		var s := (1-.20*j)*strength*(1.0+.082*sin(time*43))
		Ink.burst(self,p,(96+flare*79)*s,17-j,time*23+j,hue,.82)
	for j in 30:
		var q := fposmod(time*1.45+j*.132,1)
		var motion := Vector2.from_angle(j*2.43)*q*strength*(119+26*(j%4))
		var end := p+motion+Vector2.DOWN*q*q*31
		var flame := Color(1,.32+.22*(j%3),.14,(1.0-q)*.93)
		draw_line(end-motion*.26,end,flame,2+j%4)
		draw_circle(end,2+j%3,Color(1,.95,.61,1-q))


func _collision() -> void:
	_belt(13,t*1.22)
	draw_rect(Rect2(Vector2.ZERO,box),Color("721a3b52"))
	var age := clock-CRASH
	var after := age>=0
	var beat := 0.0 if reduced or not after else 1.0-smoothstep(0,.8,age)
	var jitter := Vector2(cos(age*91),sin(age*72))*beat*12
	var scale_factor := minf(box.y/285.0,box.x/912)
	var zoom := scale_factor*(1+.05*beat)
	var angle := -.035 if not after else .098+beat*.12
	var center := box*Vector2(.565,.516)+jitter
	var hull := Hulls.selected()
	var nozzle: Vector4 = Hulls.TRAILS[hull][0]
	var engine: Vector2 = center+(Vector2(nozzle.x,nozzle.y)-Hulls.CENTERS[hull]).rotated(angle)*zoom
	Ink.speed(self,box,t*2,.04,Color("fff7af67"),42)
	if after:
		Ink.rays(self,engine,1690,269+sin(t*31)*11,t,Color("ffaf5788"),80)
		Ink.burst(self,engine,202+beat*123,22,t*26,Color("f438198c"),.86)
	_ship(center,angle,zoom,.37 if after else .98,after)
	if not after:
		var left := 1.0 if reduced else clampf(-age/.77,0,1)
		var rock := engine+Vector2(-1,-.24)*left*box.x*.426
		Ink.rock(self,rock,235,t*1.2,0)
	else:
		var elapsed := .41 if reduced else age
		for i in 5:
			var v := Vector2.from_angle(1.87+i*.6)
			var distance := 76+elapsed*(132+i*52)
			var p := engine+v*distance+Vector2.DOWN*elapsed*elapsed*98
			Ink.rock(self,p,48+i*16,elapsed*(i+3),i)
		_fire(engine,elapsed,1.0)
		if beat > .56:
			draw_rect(Rect2(Vector2.ZERO,box),Color(1,.93,.62,(beat-.56)*.85))
		Ink.lettering(self,Vector2(box.x*.204,box.y*.528),"砰！",128,-.17,age-.043,reduced)
		Ink.dialogue(self,box*Vector2(.868,.749),center+Vector2(170,1),["糟了！","引擎熄火了！"],clock-4.47,.91,reduced,true)


func _sky(dusk: float) -> void:
	var zoom := maxf(box.x/480,box.y/211)
	var x := (box.x-zoom*480)*.50
	draw_set_transform(Vector2(x,0),0,Vector2.ONE*zoom)
	Vista.land(self,t,Game.s.biome,t*22,dusk,Game.s.seed_id)
	draw_set_transform(Vector2.ZERO)


func _fall() -> void:
	_sky(.58)
	var progress := .88 if reduced else smoothstep(7.13,9.98,t)
	var zoom := minf(box.x/534,box.y/357)
	var angle := .56+.039*sin(t*4.63)
	var center := box*Vector2(.35+.17*progress,.347+.182*progress)
	var style := Hulls.selected()
	var nozzle: Vector4 = Hulls.TRAILS[style][0]
	var engine: Vector2 = center+(Vector2(nozzle.x,nozzle.y)-Hulls.CENTERS[style]).rotated(angle)*zoom
	var direction := Vector2.from_angle(angle)
	draw_rect(Rect2(Vector2.ZERO,box),Color("5c214944"))
	Ink.speed(self,box,t*2.2,.57,Color("ffd496b7"),68)
	for i in 17:
		var a := fposmod(t*.94+i/17.0,1)
		var origin := engine-direction*(.1+a)*420+Vector2.DOWN*sin(t*7+i*167)*29
		var r := (21+66*a)*zoom
		draw_circle(origin,r+3,Color(KEY,.95-a*.89))
		draw_circle(origin,r,Color(Color("9c5354") if i%2 else Color("5f374b"),.91-a*.89))
	for i in 6:
		var v := direction.rotated((i-3)*.076)
		var tail := engine-v*zoom*(181+61*sin(t*14+3*i))
		var rim := v.orthogonal()*zoom*(15+i%3*8)
		draw_colored_polygon(PackedVector2Array([engine-rim,engine+rim,tail]),GOLD if i%2 else RED)
	_ship(center,angle,zoom,.26,true)
	_fire(engine,t*.82,.51*minf(1.28,zoom))
	if box.x <= 706:
		Ink.lettering(self,box*Vector2(.39,.833),"呼——",68,.12,clock-9.84,reduced,false)


func _steam(origin: Vector2, size: float) -> void:
	for i in 4:
		var phase := fposmod(t*.68+i*.293,1.0)
		for j in 13:
			var a := phase-.015*j
			if a<0: continue
			var p := origin+Vector2((i-1.6)*24+sin(a*7.0+i)*18,-a*143)*size
			var r := lerpf(7,15,a)*size*(1.0-j/16.0)
			draw_circle(p,r,Color(1,.98,.84,(1.0-a)*.36))


func _soup(p: Vector2, zoom: float) -> void:
	# Hand-painted copper pot and a glossy soup surface, in 72 × 56 art pixels.
	_steam(p-Vector2(0,56)*zoom,zoom)
	draw_set_transform(p.round(),0,Vector2.ONE*zoom*3.5)
	var dark := Color("752438")
	var copper := Color("c44e2e")
	var bright := Color("ff853c")
	for j in 8:
		var x := -24+j*7
		var h := 5+2*sin(t*12+j*1.3)
		draw_rect(Rect2(x,14,6,h),RED)
		draw_rect(Rect2(x+1,16,4,h*.85),GOLD)
	draw_rect(Rect2(-32,21,64,4),KEY)
	draw_rect(Rect2(-29,21,55,1),Color("a5a7ac"))
	for side in [-1,1]:
		var x := 26 if side>0 else -38
		draw_rect(Rect2(x,-8,12,9),KEY)
		draw_rect(Rect2(x+1,-7,10,7),dark)
		draw_rect(Rect2(x+1,-7,10,2),bright)
		draw_rect(Rect2(x+3,-5,5,3),KEY)
	var profile := PackedVector2Array([Vector2(-29,-12),Vector2(29,-12),Vector2(29,7),Vector2(27,12),Vector2(20,17),Vector2(-21,17),Vector2(-27,12),Vector2(-29,7)])
	Ink.polygon(self,profile,dark,2)
	draw_rect(Rect2(-26,-10,49,20),copper)
	draw_rect(Rect2(-21,8,40,5),copper)
	draw_rect(Rect2(-24,-8,35,16),bright)
	draw_rect(Rect2(-20,7,28,4),bright)
	draw_rect(Rect2(-21,-8,8,16),GOLD)
	draw_rect(Rect2(-19,8,9,3),GOLD)
	draw_rect(Rect2(-21,-5,4,9),PAPER)
	draw_rect(Rect2(-11,-5,3,12),Color("ffcf69"))
	draw_rect(Rect2(1,-5,6,15),Color("eb6431"))
	draw_rect(Rect2(4,-5,4,15),copper)
	draw_rect(Rect2(8,-6,1,17),Color("ffbf5c"))
	draw_rect(Rect2(-25,-9,51,3),Color("76203b66"))
	draw_rect(Rect2(-27,-7,1,11),Color("ffd074"))
	draw_rect(Rect2(-23,9,5,2),bright)
	draw_rect(Rect2(-20,12,37,2),dark)
	draw_rect(Rect2(-17,11,29,2),Color("ff9243"))
	draw_rect(Rect2(-14,15,27,1),bright)
	draw_rect(Rect2(23,-5,2,11),Color("ec7333"))
	for j in 3:
		draw_rect(Rect2(-8+j*5,2,2,2),PAPER)
	draw_rect(Rect2(14,-5,4,12),Color("fb7033"))
	for x in [-24,21]:
		draw_rect(Rect2(x,-5,4,4),dark)
		draw_rect(Rect2(x,-6,3,3),PAPER)
	draw_rect(Rect2(-31,-16,62,7),KEY)
	draw_rect(Rect2(-30,-15,60,4),GOLD)
	draw_rect(Rect2(-27,-16,54,3),dark)
	draw_rect(Rect2(-24,-17,48,3),Color("ff9927"))
	draw_rect(Rect2(-29,-12,56,1),PAPER)
	for i in 7:
		var x := -21+i*6
		var y := -19+roundi(1.6*cos(t*6+i*1.08))
		var tint: Color = [Color("72b93c"),RED,Color("fff790")][i%3]
		draw_rect(Rect2(x,y,5,5),dark)
		draw_rect(Rect2(x,y,5,4),tint)
		draw_rect(Rect2(x+1,y,2,1),WHITE)
	for i in 6:
		var u := fposmod(t*1.18+i*.223,1.0)
		var x := -20+i*7+sin(u*4+i)*3
		var y := -19-9*u
		draw_rect(Rect2(roundf(x),roundf(y),2,2),Color(1,.84,.31,1-u))
	draw_set_transform(Vector2.ZERO)


func _pot() -> void:
	_cabin(true)
	var r := minf(box.y*1.17,box.x*.61)
	var feet := Vector2(box.x*.314,box.y+r*.24)
	var progress := 1.0 if reduced else smoothstep(9.85,10.67,t)
	feet.x += 17*progress
	feet.y += 11*progress-51*smoothstep(390,737,box.y)
	Robot.draw(self,feet,t,1,"idle","none",r/23.2,0,Robot.current_look(self))
	var full := smoothstep(390,737,box.y)
	var hot := box*Vector2(.701,.662+.1*full)
	var zoom := minf(box.y/425,box.x/816)
	var corner := Vector2(0,hot.y+48*zoom)
	draw_rect(Rect2(corner,Vector2(box.x,box.y)),KEY)
	draw_rect(Rect2(0,corner.y+5,box.x,53),Color("b45836"))
	draw_rect(Rect2(0,corner.y+9,box.x,9),Color("ec9850"))
	draw_rect(Rect2(0,corner.y+40,box.x,4),Color("562733"))
	draw_rect(Rect2(0,corner.y+50,box.x,5),Color("d17c4a"))
	for j in 9:
		var x := j*112.0
		draw_rect(Rect2(x,corner.y+58,105,73),Color("492639"))
		draw_rect(Rect2(x+4,corner.y+63,97,63),Color("803a2a"))
		draw_rect(Rect2(x+7,corner.y+67,90,11),Color("ae5e31"))
		draw_rect(Rect2(x+23,corner.y+67,53,6),Color("ebb25d"))
		draw_rect(Rect2(x,corner.y+23,78,4),Color("823b33"))
		draw_rect(Rect2(x+48,corner.y+34,53,3),Color("de8943"))
	draw_rect(Rect2(hot.x-140*zoom,corner.y+28*zoom,282*zoom,19*zoom),Color("4a2831b9"))
	_soup(hot,zoom)
	for i in 3:
		var point := hot+Vector2(146+i*21,-79-i%2*25)*zoom
		Ink.star(self,point,(13+4*sin(t*3+i*1.73))*zoom,GOLD)
	if box.x > 423:
		var tail := feet+Vector2(r*.282,-r*.669)
		Ink.dialogue(self,box*Vector2(.641,.211+.124*full),tail,["咦？锅还热着。"],clock-10.12,.93,reduced)


func _arrival() -> void:
	var unfold := 1.0 if reduced else smoothstep(14.75,15.43,t)
	if unfold>0:
		var unit := flight.scale.x
		var p := flight.position + Vector2(240, 206)*unit
		for j in 16:
			var a := fposmod(j*2.438+t*.18,TAU)
			var point := p+Vector2(cos(a)*117,-72+sin(a)*65)*unit
			var alpha := (1+sin(t*7+j*1.8))*.5
			Ink.star(self,point,(5+10*alpha)*unfold,Ink.GOLD if j%2 else WHITE)
		if unfold>.41:
			_service(p,unit*.5)
	if box.y>240:
		var y := .301*box.y
		var tail := Vector2(box.x*.398,y+82)
		Ink.dialogue(self,Vector2(box.x*.24,y),tail,["那就，","开张吧！"],clock-13.17,.952,reduced)


func _service(foot: Vector2, unit: float) -> void:
	var index := Hulls.selected()
	var cabin := Hulls.cabin(index)
	var area := Rect2(foot+(cabin.position-Hulls.ANCHOR)*unit,cabin.size*unit)
	var y: int = Interior.DECK[index] + 8
	var chef_x: int = Interior.GALLEY[index]
	Robot.draw(self,area.position+Vector2(chef_x,y)*unit,t,1 if index==1 else -1,"cook","none",unit*2.0,0,Robot.current_look(self))
	for i in 3:
		var x := Interior.seat_x(i,3,index)
		var pos := area.position+Vector2(x,y)*unit
		Cast.guest(self,pos,t+i*.43,["moss","lamp","mole"][i],1 if x<chef_x else -1,"eat",unit*1.49)
	Hulls.counter(self,index,area)
	Interior.settings(self,area,index,3,0)
	for i in 3:
		var pos := area.position+Vector2(Interior.seat_x(i,3,index),y-9)*unit
		Cast.item(self,pos,["soup","rice","bread"][i],unit*1.1)
