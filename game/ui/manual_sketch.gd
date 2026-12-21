extends RefCounted
## Small cutouts from the crew, cargo and ship sheets with their own ink marks.
const Cast = preload("res://game/art/cast.gd")
const Pen = preload("res://game/field/note_ink.gd")
const Hull = preload("res://game/art/hulls.gd")
const WASH := [
	["4b9b92","d49634","d75b37","5685b2","93a644","e59032"],
	["db8b32","d56239","55a27b","dc9b31","6a83bf","c1714d"],
	["659d8f","9275b0","e05f36","cca343","eb8a38","478c9d"],
	["4e9890","e06e3b","e0a238","d86a42","5c8eb2","589e78"]
]


static func draw(c: CanvasItem, p: Vector2, chapter: int, i: int) -> void:
	Pen.splash(c,p,Vector2(61,50),Color(Color(WASH[chapter][i]),.40),chapter*7+i)
	match chapter:
		0: _cave(c,p,i)
		1: _dinner(c,p,i)
		2: _flight(c,p,i)
		3: _hearth(c,p,i)


static func _cave(c: CanvasItem, p: Vector2, i: int) -> void:
	match i:
		0:
			Pen.arrow(c,p+Vector2(-39,34),p+Vector2(-42,-30),-19,Pen.GREEN)
			var rope := p+Vector2(26,-58)
			Pen.line(c,rope,rope+Vector2(-2,69),Pen.BODY,6)
			Pen.line(c,rope,rope+Vector2(-2,69),Color("fdac44"),3)
			Cast.chef(c,p+Vector2(3,46),.31,1,"climb","none",4.4)
		1:
			Cast.item(c,p+Vector2(41,23),"crystal",4.9)
			Cast.chef(c,p+Vector2(-16,40),.18,1,"dig","drill",4.2,.07)
			_spark(c,p+Vector2(43,-8))
		2:
			Cast.item(c,p+Vector2(-14,-12),"blade",6.6)
			Cast.item(c,p+Vector2(17,18),"pulse",6.0)
			_spark(c,p+Vector2(34,-30))
		3:
			Cast.item(c,p+Vector2(4,-23),"air",5.0)
			Cast.item(c,p+Vector2(-26,15),"med",5.5)
			Cast.item(c,p+Vector2(28,21),"bomb",4.4)
		4:
			Cast.item(c,p+Vector2(-15,-6),"map",6.2)
			Pen.icon(c,"C031",p+Vector2(25,12),Vector2(76,76))
			Pen.pin(c,p+Vector2(-25,-40),Pen.CORAL)
		5:
			Pen.arrow(c,p+Vector2(23,-7),p+Vector2(-16,-44),-32,Pen.CORAL)
			Cast.item(c,p+Vector2(-6,6),"pack",6.7)
			Cast.item(c,p+Vector2(33,26),"crystal",3.6)


static func _dinner(c: CanvasItem, p: Vector2, i: int) -> void:
	match i:
		0:
			Cast.chef(c,p+Vector2(-13,39),.28,1,"cook","none",4.3)
			Cast.item(c,p+Vector2(35,16),"soup",4.5)
			_spark(c,p+Vector2(39,-21))
		1:
			Cast.guest(c,p+Vector2(-15,47),.24,"moss",1,"idle",4.3)
			Cast.item(c,p+Vector2(33,-10),"bell",4.2)
			_rays(c,p+Vector2(41,-29))
		2:
			_tea(c,p+Vector2(-12,13))
			_hourglass(c,p+Vector2(35,-4))
		3:
			Cast.item(c,p+Vector2(5,8),"yeast",6.6)
			for j in 3:
				Pen.star(c,p+Vector2((j-1)*32,-46 if j==1 else -35),12,true)
		4:
			Cast.item(c,p+Vector2(-20,-12),"shuttle",6.7)
			Cast.guest(c,p+Vector2(25,47),.16,"pilot",-1,"idle",3.6)
			Pen.star(c,p+Vector2(30,-42),9,true)
		5:
			Cast.guest(c,p+Vector2(-14,39),.14,"merchant",1,"idle",4.5)
			Cast.item(c,p+Vector2(32,25),"coin",4.1)
			_spark(c,p+Vector2(42,-10))


static func _flight(c: CanvasItem, p: Vector2, i: int) -> void:
	match i:
		0:
			Hull.preview(c,Hull.selected(),Rect2(p-Vector2(78,50),Vector2(158,79)),1.0)
			Pen.arrow(c,p+Vector2(-5,35),p+Vector2(-47,28),-5,Pen.GREEN)
			Pen.arrow(c,p+Vector2(5,35),p+Vector2(47,28),5,Pen.GREEN)
		1:
			var warden := String(Game.s.get("warden","B014"))
			if warden.is_empty(): warden = "B014"
			Pen.icon(c,warden,p+Vector2(0,-1),Vector2(133,118))
			Pen.pin(c,p+Vector2(41,-37),Pen.CORAL)
		2:
			Cast.item(c,p+Vector2(0,-12),"core",6.0)
			Cast.item(c,p+Vector2(-23,20),"ore",4.4)
			Cast.item(c,p+Vector2(26,23),"repair",4.4)
		3:
			Cast.item(c,p+Vector2(-28,-9),"yeast",4)
			Pen.arrow(c,p+Vector2(-12,-33),p+Vector2(29,-23),19,Pen.CORAL)
			Cast.item(c,p+Vector2(22,10),"fuel",5.6)
		4:
			Cast.item(c,p+Vector2(-13,-1),"stove",6.5)
			Cast.item(c,p+Vector2(29,20),"coin",4)
			_spark(c,p+Vector2(36,-15))
		5:
			Pen.arc(c,p,Vector2(60,26),Color(Pen.TEAL,.65),1.8)
			Cast.item(c,p+Vector2(-21,10),"gyro",5.5)
			Hull.preview(c,Hull.selected(),Rect2(p+Vector2(-34,-45),Vector2(108,49)),0.0)
			Pen.star(c,p+Vector2(-19,-42),8,true)
			Pen.star(c,p+Vector2(37,31),7,true)


static func _hearth(c: CanvasItem, p: Vector2, i: int) -> void:
	match i:
		0:
			Hull.preview(c,Hull.selected(),Rect2(p-Vector2(74,44),Vector2(148,74)),1.0)
			Cast.item(c,p+Vector2(42,-34),"signal",3.8)
			Pen.arrow(c,p+Vector2(-44,34),p+Vector2(44,34),9,Pen.GREEN)
		1:
			Cast.item(c,p+Vector2(-12,-8),"core",6.6)
			Cast.item(c,p+Vector2(30,22),"relic",4.0)
			_rays(c,p+Vector2(-12,-38))
		2:
			Cast.item(c,p+Vector2(-16,4),"blade",6.5)
			_spark(c,p+Vector2(28,-22))
			for j in 3:
				Pen.star(c,p+Vector2(14+j*17,22-j*6),7,true,Pen.TEAL if j==2 else Pen.CORAL)
		3:
			Cast.item(c,p+Vector2(-16,10),"soup",5.8)
			var env := Rect2(p+Vector2(8,-30),Vector2(38,25))
			c.draw_rect(env,Color("fff2d4"))
			c.draw_rect(env,Pen.BODY,false,2.2)
			c.draw_polyline(PackedVector2Array([env.position,env.get_center()+Vector2(0,4),Vector2(env.end.x,env.position.y)]),Pen.CORAL,2.2,true)
			c.draw_circle(env.get_center()+Vector2(0,3),3.2,Pen.CORAL)
		4:
			Cast.item(c,p+Vector2(-16,4),"journal",6.0)
			Cast.item(c,p+Vector2(26,18),"pack",4.2)
			Pen.pin(c,p+Vector2(24,-28),Pen.CORAL)
		5:
			Cast.item(c,p+Vector2(0,-20),"chip",5.6)
			Cast.item(c,p+Vector2(-26,20),"drill",4.2)
			Cast.item(c,p+Vector2(26,20),"feast",4.2)
			Pen.line(c,p+Vector2(-8,-4),p+Vector2(-20,10),Pen.TEAL,2.2)
			Pen.line(c,p+Vector2(8,-4),p+Vector2(20,10),Pen.CORAL,2.2)


static func _rays(c: CanvasItem, p: Vector2) -> void:
	for i in 3:
		var v := Vector2.from_angle(-1.53+i*.63)
		Pen.line(c,p+v*5,p+v*(16+i%2*6),Pen.CORAL,3)


static func _spark(c: CanvasItem, p: Vector2) -> void:
	Pen.star(c,p,10,true,Pen.CORAL)
	Pen.line(c,p+Vector2(-3,-12),p+Vector2(-5,-21),Pen.CORAL,2)
	Pen.line(c,p+Vector2(9,-8),p+Vector2(17,-15),Pen.CORAL,2)


static func _tea(c: CanvasItem, p: Vector2) -> void:
	# The cup is drawn in the page's inks because tea is served, not carried.
	for i in 2:
		var at := p+Vector2(i*16-15,-20)
		var steam := PackedVector2Array()
		for j in 22:
			steam.append(at+Vector2(4*sin(j*.37+i*1.1),-1.58*j))
		c.draw_polyline(steam,Color(Pen.FADED,.76),3.0,true)
	Pen.arc(c,p+Vector2(25,-2),Vector2(16,15),Pen.BODY,5)
	var cup := PackedVector2Array([p+Vector2(-30,-15),p+Vector2(26,-15),p+Vector2(20,18),
		p+Vector2(11,23),p+Vector2(-15,23),p+Vector2(-23,17),p+Vector2(-30,-15)])
	c.draw_colored_polygon(cup,Color("fff3d3"))
	c.draw_polyline(cup,Pen.BODY,3.2,true)
	Pen.line(c,p+Vector2(-26,3),p+Vector2(22,3),Pen.TEAL,11)
	Pen.line(c,p+Vector2(-27,-10),p+Vector2(23,-10),Color("d18529"),6)
	Pen.line(c,p+Vector2(-35,27),p+Vector2(31,27),Pen.TEAL,4)
	Pen.star(c,p+Vector2(-2,4),9,true)


static func _hourglass(c: CanvasItem, p: Vector2) -> void:
	# Paired in the same warm page inks as the teacup so speed/patience read together.
	var top_glass := PackedVector2Array([p+Vector2(-15,-22),p+Vector2(15,-22),p+Vector2(11,-6),p+Vector2(2,0),p+Vector2(-2,0),p+Vector2(-11,-6)])
	var bot_glass := PackedVector2Array([p+Vector2(-2,0),p+Vector2(2,0),p+Vector2(11,7),p+Vector2(15,22),p+Vector2(-15,22),p+Vector2(-11,7)])
	c.draw_colored_polygon(top_glass,Color("eaf6f5"))
	c.draw_colored_polygon(bot_glass,Color("eaf6f5"))
	# Warm golden sand in upper neck and lower cone.
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(-9,-12),p+Vector2(9,-12),p+Vector2(2,-1),p+Vector2(-2,-1)]),Color("e9a43b"))
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(-12,20),p+Vector2(0,9),p+Vector2(12,20)]),Color("d98a2b"))
	c.draw_line(p+Vector2(0,-1),p+Vector2(0,11),Color("f6c25b"),2.0,true)
	c.draw_polyline(top_glass+PackedVector2Array([top_glass[0]]),Pen.BODY,2.4,true)
	c.draw_polyline(bot_glass+PackedVector2Array([bot_glass[0]]),Pen.BODY,2.4,true)
	# Subtle glass glint.
	c.draw_line(p+Vector2(-9,-18),p+Vector2(-6,-9),Color("ffffffcc"),1.8,true)
	c.draw_line(p+Vector2(-9,10),p+Vector2(-11,17),Color("ffffffcc"),1.8,true)
	# Brass end caps.
	for sy in [-24,20]:
		c.draw_rect(Rect2(p+Vector2(-18,sy),Vector2(36,5)),Pen.TEAL)
		c.draw_rect(Rect2(p+Vector2(-18,sy),Vector2(36,2)),Color("579c99"))
		c.draw_rect(Rect2(p+Vector2(-18,sy),Vector2(36,5)),Pen.BODY,false,1.6)
