extends RefCounted
## World-space bodies remain under Sector. All of the following measurements
## are in the fixed 1440 x 810 interface space, including during zoom.
const UI=preload("res://game/ui/ui.gd")
const Breeze=preload("res://game/ui/breeze.gd")
const Records=preload("res://game/field/records.gd")
const Art=preload("res://game/field/artwork.gd")
const Nav=preload("res://game/core/navigation.gd")
const C=preload("res://game/core/catalog.gd")
const GOLD=Breeze.Gold
const WHITE=Breeze.White
const AQUA=Breeze.Aqua
const PINK=Breeze.Pink
const FOG=Breeze.Fog
const INK=Breeze.Ink
static var _falloff: GradientTexture2D
static var _plates:Dictionary={}


static func haze(c:CanvasItem,p:Vector2,radii:Vector2,tint:Color) -> void:
	if _falloff==null:
		_falloff=GradientTexture2D.new()
		_falloff.fill=GradientTexture2D.FILL_RADIAL
		_falloff.fill_from=Vector2(.5,.5)
		_falloff.fill_to=Vector2(1,.5)
		_falloff.width=160
		_falloff.height=160
		var g:=Gradient.new()
		g.offsets=PackedFloat32Array([0,.39,.65,.84,1])
		g.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.93),Color(1,1,1,.55),Color(1,1,1,.15),Color(1,1,1,0)])
		_falloff.gradient=g
	c.draw_texture_rect(_falloff,Rect2(p-radii,radii*2),false,tint)


static func plate(c:CanvasItem,r:Rect2,compact:=false) -> void:
	# The map can zoom and orbit. Cache one shared style for all moving tags.
	if not _plates.has(compact):
		var box:=UI.box(Color("f6e8c8f4"),Color("7d5830cc"),12 if compact else 16,1 if compact else 2)
		box.anti_aliasing=true
		box.corner_detail=7
		box.shadow_color=Color("1a110938")
		box.shadow_offset=Vector2(0,2)
		box.shadow_size=4
		_plates[compact]=box
	c.draw_style_box(_plates[compact],r)


static func landing(host:Control,r:Rect2,word:String,icon:String,click:Callable,tip:String) -> Button:
	return Breeze.key(host,r,click,tip,func(b):
		var hot:bool=b.is_hovered()
		var p:=Vector2(0,b.size.y*.5+(2 if b.button_pressed else (-2 if hot else 0)))
		var span:=minf(b.size.x-58.,UI.FONT.get_string_size(L10n.t(word),0,-1,25).x)
		var x:float=(b.size.x-span-46.0)*.5
		if hot:haze(b,p+Vector2(b.size.x*.5,0),Vector2(b.size.x*.56,36),Color(GOLD,.16))
		UI.Cast.item(b,p+Vector2(x+15,0),icon,3.15)
		Breeze.text(b,p+Vector2(x+45,9),word,25,WHITE if hot else GOLD,span+4)
		b.draw_line(p+Vector2(x+46,20),p+Vector2(x+45+span,20),GOLD,3,true)
	)


static func glint(c:CanvasItem,p:Vector2,r:float,tint:Color) -> void:
	p=p.round()
	c.draw_colored_polygon(PackedVector2Array([
		p+Vector2(0,-r),p+Vector2(.19,-.25)*r,p+Vector2(r*.78,0),p+Vector2(.19,.25)*r,
		p+Vector2(0,r),p+Vector2(-.19,.25)*r,p+Vector2(-r*.78,0),p+Vector2(-.19,-.25)*r]),tint)


static func system_mark(c:CanvasItem,p:Vector2,t:float) -> void:
	var d:=Vector2.from_angle(-.48)
	var ring:=PackedVector2Array()
	for j in range(49):
		var a:=j*TAU/48.0
		ring.append(p+d*cos(a)*27+d.orthogonal()*sin(a)*9)
	c.draw_polyline(ring,Color("16695eb0"),1.8,true)
	haze(c,p,Vector2(25,25),Color(GOLD,.22))
	glint(c,p,18,GOLD)
	glint(c,p,10,Color("fff5c7"))
	var body:=p+d*cos(t*.55)*27+d.orthogonal()*sin(t*.55)*9
	c.draw_circle(body,3.5,AQUA,true,-1,true)
	glint(c,p+Vector2(-17,-15),4,GOLD)


static func portal(c:CanvasItem,p:Vector2,t:float,scale:float,ink:Color) -> void:
	# Offset crescent arms form a spiral aperture with an open silhouette.
	haze(c,p,Vector2(40,33)*scale,Color(ink,.18))
	for j in 3:
		var arc:=PackedVector2Array()
		for i in 24:
			var k:=i/23.0
			var a:=j*TAU/3.0+t*.38+k*2.58
			var v:=Vector2(cos(a)*.86,sin(a)).rotated(.38)
			arc.append(p+v*(7+k*18)*scale)
		c.draw_polyline(arc,Color(ink,.32),5.5*scale,true)
		c.draw_polyline(arc,ink,2.0*scale,true)
		c.draw_circle(arc[-1],2.25*scale,ink,true,-1,true)
	glint(c,p,(8+.5*sin(t*3))*scale,Breeze.Ivory)
	glint(c,p+Vector2(19,-17)*scale,4*scale,ink)


static func key(host:Control,id:String,r:Rect2,click:Callable,tip:String,word:="") -> Button:
	var b:=Breeze.key(host,r,click,tip,func(button):
		var hot:bool=button.is_hovered() and not button.disabled
		var ink:=GOLD if hot else (FOG if word.is_empty() else WHITE)
		var p:=Vector2(20 if not word.is_empty() else button.size.x*.5,button.size.y*.5)
		p.y+=1.5 if button.button_pressed else (-2 if hot else 0)
		if hot:
			haze(button,p,Vector2(34,27),Color(GOLD,.15))
		match id:
			"plus","minus":
				button.draw_line(p-Vector2(9,0),p+Vector2(9,0),ink,3,true)
				if id=="plus":button.draw_line(p-Vector2(0,9),p+Vector2(0,9),ink,3,true)
			"focus":
				for side in [Vector2.ONE,Vector2(1,-1),Vector2(-1,-1),Vector2(-1,1)]:
					button.draw_polyline(PackedVector2Array([p+side*Vector2(4,10),p+side*10,p+side*Vector2(10,4)]),ink,2.5,true)
				glint(button,p,5.5,ink)
			"pause":
				for j in [-1,1]:
					button.draw_line(p+Vector2(j*6,-10),p+Vector2(j*6,10),ink,6.5,true)
			"back":
				button.draw_polyline(PackedVector2Array([p+Vector2(-3,-10),p+Vector2(-11,-2),p+Vector2(-3,6)]),ink,3.0,true)
				button.draw_polyline(PackedVector2Array([p+Vector2(-10,-2),p+Vector2(5,-2),p+Vector2(9,2),p+Vector2(9,10)]),ink,3.0,true)
			"next":
				for j in [-1,1]:
					var q:=p+Vector2(j*5,0)
					button.draw_polyline(PackedVector2Array([q+Vector2(-3,-8),q+Vector2(4,0),q+Vector2(-3,8)]),ink,3.0,true)
		if not word.is_empty():
			Breeze.text(button,Vector2(42,p.y+8),word,22,ink,button.size.x-42)
	)
	b.name="Key_"+id
	return b


static func forecast(s:Dictionary,route:Dictionary) -> Dictionary:
	var weather:=clampi(int(route.get("climate",0)),0,7)
	var row:Dictionary=Records.db().skies[weather]
	var protected:bool=weather==0 or int(Records.gear_of(s.get("hull",0)).guard)==weather or s.get("guards",{}).has(str(weather))
	return {"index":weather,"sky":row.name,"module":row.module,"icon":row.moduleId,"safe":protected}


static func weather(c:CanvasItem,p:Vector2,index:int) -> void:
	var tint:Color=[GOLD,Color("b46418"),AQUA,Color("2b6b94"),Color("1d7694"),Color("6a449c"),Color("3d7324"),PINK][index]
	match index:
		0,7:
			for i in 8:
				var d:=Vector2.from_angle(i*TAU/8.)
				c.draw_line(p+d*9,p+d*13,tint,2.5,true)
			c.draw_circle(p,6,tint,true,-1,true)
			if index==7:
				for i in 3:
					var a:=p+Vector2(-11+i*10,8)
					c.draw_line(a,a+Vector2(-4,6),PINK,2.5,true)
		1,6:
			for i in 3:
				var y:=p.y+i*7-7
				var d:=2.0 if i==1 else -3.0
				var x:=p.x+d
				c.draw_line(Vector2(x-10,y),Vector2(x+10,y),tint,2.5,true)
				if index==1:
					c.draw_circle(Vector2(x-14,y),1.5,GOLD)
				elif i!=2:
					c.draw_arc(Vector2(x+10,y-2.5),2.5,-1.8,1.57,8,tint,2,true)
		2,5:
			c.draw_circle(p+Vector2(-7,-2),5,tint)
			c.draw_circle(p+Vector2(1,-5),8,tint)
			c.draw_circle(p+Vector2(8,-1),4,tint)
			c.draw_rect(Rect2(p-Vector2(7,3),Vector2(15,6)),tint)
			if index==2:
				for i in 3:
					var v:=p+Vector2(-6+i*7,6)
					c.draw_line(v,v+Vector2(-3,6),tint,2.0,true)
			else:
				c.draw_colored_polygon(PackedVector2Array([p+Vector2(0,1),p+Vector2(6,1),p+Vector2(2,6),p+Vector2(6,6),p+Vector2(-4,15),p+Vector2(-1,8),p+Vector2(-5,8)]),GOLD)
		3:
			for i in 6:
				var d:=Vector2.from_angle(i*TAU/6+PI*.5)
				c.draw_line(p,p+d*13,tint,2,true)
				for signum in [-1,1]:
					c.draw_line(p+d*6,p+d*9+d.orthogonal()*signum*4,tint,2,true)
		4:
			for y in [-5,3]:
				var pts:=PackedVector2Array()
				for i in 19:
					pts.append(p+Vector2(i*1.5-13,y+sin(i*.55)*2.7))
				c.draw_polyline(pts,tint,2.7,true)


static func destination(c:CanvasItem,s:Dictionary,i:int,over:bool) -> void:
	var r:Dictionary=s.routes[i]
	var info:=forecast(s,r)
	var here:bool=i==s.flight.at
	var origin:bool=i==s.solar.home
	var cost:=Nav.charge(s,i)
	var center:=658.0 if s.flight.legs>0 else 720.0
	var x:=center-300
	var y:=742.0
	if not over:
		center+=74
		x+=74
	plate(c,Rect2(x-12,700,625 if over else 472,95))
	# One row for the site and its landing gift. The second row previews
	# the active ship's exposure before the player commits any fuel.
	var title:=str(r.planet)
	var w:=minf(174.,UI.FONT.get_string_size(L10n.t(title),0,-1,24).x)
	var biome:=str(C.BIOMES[r.biome])
	var world_w:=minf(163.,UI.FONT.get_string_size(L10n.t(biome),0,-1,21).x)
	var start:=x+10
	Breeze.text(c,Vector2(start,y),title,24,AQUA if here else GOLD,w+5)
	Breeze.text(c,Vector2(start+w+18,y-1),biome,21,FOG,world_w+4)
	if not origin and not r.seen:
		var gift_x:=start+w+world_w+54
		UI.Cast.item(c,Vector2(gift_x,y-9),r.gift,2.25)
		Breeze.text(c,Vector2(gift_x+18,y-1),"×%d"%int(r.qty),21,WHITE,65)
	elif not origin:
		Breeze.text(c,Vector2(start+w+world_w+41,y-1),"重访",21,FOG,64)
	weather(c,Vector2(start+13,y+27),info.index)
	Breeze.text(c,Vector2(start+38,y+35),info.sky,21,FOG,100)
	var device_x:=start+166
	c.draw_texture_rect(Art.texture(info.icon),Rect2(device_x-21,y+6,42,42),false)
	var state: String=("已配 " if info.safe else "需装 ")+str(info.module)
	Breeze.text(c,Vector2(device_x+25,y+35),state,21,AQUA if info.safe else PINK,233)
	if not over:return
	var action:="出发地" if origin else ("已入轨" if here else ("单击飞往" if cost<=s.fuel else "燃料不足"))
	var tone:=FOG if origin else (AQUA if here else (GOLD if cost<=s.fuel else PINK))
	Breeze.text(c,Vector2(x+446,y+14),action,22,tone,139,UI.RIGHT)


static func transit(c:CanvasItem,s:Dictionary) -> void:
	var f:Dictionary=s.flight
	var x:=720.
	var pct:=clampf(float(f.elapsed)/maxf(.01,float(f.duration)),0,1)
	var title:String="星门跃迁" if f.target==Nav.GATE else s.routes[f.target].planet
	plate(c,Rect2(x-181,708,362,82))
	Breeze.text(c,Vector2(x-180,745),title,24,WHITE,360,UI.CENTER)
	var a:=Vector2(x-133,766)
	var b:=Vector2(x+133,766)
	c.draw_line(a,b,Color("cbb48a"),4.0,true)
	c.draw_line(a,a.lerp(b,pct),AQUA,4.0,true)
	glint(c,a.lerp(b,pct),8,GOLD)


static func arrival(c:CanvasItem,s:Dictionary) -> void:
	var r:Dictionary=s.routes[s.flight.at]
	var info:=forecast(s,r)
	var x:=660.
	var width:=minf(144.,UI.FONT.get_string_size(L10n.t(r.planet),0,-1,24).x)
	plate(c,Rect2(x-173,719,346,70))
	Breeze.text(c,Vector2(x-20-width,763),r.planet,24,AQUA,width+4)
	weather(c,Vector2(x+16,754),info.index)
	Breeze.text(c,Vector2(x+42,763),info.sky,22,WHITE,162)


static func flight(page:Control,entry:bool,caption:String,next:Callable) -> Array:
	Breeze.tint(page,Rect2(0,0,1440,149),Color("140d07cc"))
	Breeze.tint(page,Rect2(0,622,1440,188),Color("140d07e6"),true)
	var heading:="着陆" if entry else "离港"
	var title_width:=UI.FONT.get_string_size(L10n.t(Game.s.planet),0,-1,25).x
	var gap:=maxf(66.,UI.FONT.get_string_size(L10n.t(heading),0,-1,24).x+2.)
	var title:=Breeze.backplate(page,Rect2(19,15,103+gap+title_width,69))
	title.name="FlightTitle"
	UI.icon(page,"ship",Vector2(56,49),3.4)
	Breeze.label(page,heading,Rect2(93,23,gap,53),24,AQUA)
	Breeze.label(page,Game.s.planet,Rect2(99+gap,23,382,53),25,WHITE)
	var footer:=Breeze.backplate(page,Rect2(456,706,528,74))
	footer.name="FlightFooter"
	var status:=Breeze.label(footer,caption,Rect2(21,5,358,63),23,WHITE,UI.CENTER)
	UI.swatch(footer,Rect2(390,17,1,40),Color("7d583066"))
	var skip:=key(footer,"next",Rect2(404,7,111,58),next,"跳过    空格 / Enter","跳过")
	return [status,skip]


static func summary(page:Control,next:Callable) -> void:
	var report:Dictionary=Game.s.landing
	page.get_node("FlightFooter").hide()
	var result:=Breeze.backplate(page,Rect2(19,98,274,234),.83)
	Breeze.label(result,"新店开张",Rect2(26,10,260,51),27,WHITE)
	for j in 3:
		var y:=60+54*j
		var fresh:bool=report.qty>0
		var id:String=["coin","fuel",report.gift if fresh else "map"][j]
		var tone:Color=[GOLD,WHITE,AQUA][j]
		var name_txt:String=["转让收入","航行消耗",Game.item_name(report.gift) if fresh else "故地重访"][j]
		var amount:String=["+%d"%report.sale,"-%d"%report.cost,"×%d"%report.qty if fresh else "井道保留"][j]
		UI.icon(result,id,Vector2(33,y+22),3.1)
		Breeze.label(result,name_txt,Rect2(65,y,114,45),22,FOG)
		Breeze.label(result,amount,Rect2(157,y,96,45),26 if fresh or j<2 else 21,tone,UI.RIGHT)
	var enter:=Breeze.backplate(page,Rect2(1191,704,225,75))
	landing(enter,Rect2(6,2,213,68),"开始探索","map",next,"开始探索    空格 / Enter")
