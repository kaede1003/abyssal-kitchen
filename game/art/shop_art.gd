extends RefCounted
## Shared pixels between the small wall-mounted shop and the full stall.
const Art=preload("res://game/field/artwork.gd")
const Cast=preload("res://game/art/cast.gd")
const Gem=preload("res://game/world/gems.gd")
const INK:=Color("121429")
const POST:=Color("743d3a")
const WOOD:=Color("ae6544")
const TRIM:=Color("efa35e")
const CREAM:=Color("ffe0a2")
const PAINT:=[Color("feb14c"),Color("43c9a2"),Color("63c1f0"),Color("e4693b"),Color("be8aea"),Color("d86d9f"),Color("e45143")]
const GOODS:=[["med","air","bomb"],["cap","med","spice"],["air","crystal","lance"],["ore","drill","bomb"],["relic","chip","crystal"],["chip","bomb","scatter"],["crystal","chip","eel"]]
const STARS:=["ember","vine","frost","storm","echo","rift"]
const KEEPERS:=["","C035","","C027","C106","",""]
var c:CanvasItem
var kind:int
var color:Color
var clock:float
var base:Transform2D

func item(p:Vector2,id:String,size:float)->void:
	c.draw_set_transform(Vector2.ZERO)
	Cast.item(c,base*p,id,size*base.x.x)
	c.draw_set_transform_matrix(base)

func box(x:float,y:float,w:float,h:float,col:Color)->void:
	c.draw_rect(Rect2(x,y,w,h),col)

static var _bloom:Texture2D

static func _halo()->Texture2D:
	if _bloom==null:
		var img:=Image.create(128,128,false,Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var d:=Vector2(x-63.5,y-63.5).length()/63.5
				var a:=pow(maxf(0.0,1.0-d),2.35)
				img.set_pixel(x,y,Color(1,1,1,a))
		_bloom=ImageTexture.create_from_image(img)
	return _bloom

func glow(x:int,y:int,r:int,col:Color)->void:
	var rad:=float(r)*1.15
	c.draw_texture_rect(_halo(),Rect2(Vector2(x,y)-Vector2(rad,rad),Vector2(rad*2.0,rad*2.0)),false,Color(col,.34))

func bottle(x:int,y:int,col:Color)->void:
	box(x+2,y-10,5,5,INK)
	box(x,y-7,9,6,INK)
	box(x+1,y-1,7,1,INK)
	box(x+1,y-6,7,5,col.darkened(.43))
	box(x+2,y-4,5,3,col)
	box(x+3,y-9,3,3,TRIM)
	box(x+2,y-6,4,1,CREAM)
	box(x+2,y-4,1,2,Color.WHITE)

func lantern(x:int,y:int)->void:
	var swing:=roundi(1.5*sin(clock*2+x))
	box(x-1,y,2,10,INK)
	x+=swing
	box(x-4,y+7,9,22,INK)
	box(x-6,y+10,13,15,INK)
	box(x-7,y+13,15,9,POST)
	box(x-5,y+11,11,13,Color("fa6425"))
	box(x-6,y+13,13,9,Color("ed5e27"))
	box(x-4,y+12,9,11,Color("ffb03f"))
	box(x-3,y+11,7,13,Color("ffc25f"))
	box(x-2,y+11,4,13,Color("fff4ae"))
	for dy in [11,15,20,24]:box(x-5,y+dy,11,1,Color("972c315e"))
	box(x-3,y+25,7,2,WOOD)
	for k in [-1,1]:
		box(x+k*3,y+30,1,3,POST)
		box(x+k*4,y+32,1,3,TRIM)
	box(x-1,y+29,3,5,TRIM)
	box(x,y+28,1,7,Color("db482a"))
	glow(x,y+18,20+roundi(sin(clock*3+x)*2),Color("ff962f"))

func shelf(x:int,y:int,w:int)->void:
	box(x,y,w,7,INK)
	box(x+1,y+1,w-2,4,POST)
	box(x+1,y+1,w-2,2,WOOD)
	box(x+3,y+1,w-9,1,TRIM)
	for j in range(x+7,x+w-4,16):box(j,y+2,5,1,POST)

func stall()->void:
	box(16,28,128,100,INK)
	box(20,30,120,88,Color("361e30"))
	# A warm carved alcove behind the merchant.
	for x in range(22,142,8):
		box(x,35,7,68,Color("5f3238"))
		box(x+1,35,1,64,Color("79413a"))
		box(x+3,60+(x%9),1,10,POST)
	box(46,40,68,62,Color("25182c"))
	for side in [18,136]:
		box(side,35,6,93,POST)
		box(side+1,35,2,87,TRIM)
		for y in [66,89,112]:
			box(side-1,y,8,4,INK)
			box(side,y,6,1,TRIM)
	for x in [23,111]:
		for y in [69,89]:
			shelf(x,y,26)
			bottle(x+3,y,color if y==69 else TRIM)
			bottle(x+14,y,Color("83d1e1") if x==23 else Color("f7bc6b"))
	glow(80,77,50,Color("b48aff") if kind==6 else Color("fda954"))
	if kind==6:
		c.draw_set_transform(Vector2.ZERO)
		Cast.guest(c,base*Vector2(76,109),clock,"merchant",1,"idle",2.52*base.x.x)
		c.draw_set_transform_matrix(base)
		for m in 4:
			var mx:=52.0+m*19.0+sin(clock*2.2+m*1.6)*3.0
			var my:=50.0+cos(clock*1.9+m*2.1)*4.0
			box(mx,my,2,2,Color("a6f0ff"))
	else:
		var bob:=roundi(sin(clock*2.8)*1.6)
		c.draw_texture_rect(Art.texture(KEEPERS[kind]),Rect2(40,40+bob,80,70),false)
		# Gold brooch identifies the resident apart from wild fauna.
		box(77,91+bob,7,6,INK)
		box(78,92+bob,5,4,TRIM)
		box(79,92+bob,3,3,color)
	# Long counter with separate ledges, a hanging cloth and a scalloped hem.
	box(10,99,140,34,INK)
	for x in range(13,144,11):
		box(x,104,10,26,POST)
		box(x+1,106,2,23,WOOD)
		box(x+4,116+(x%4),4,1,WOOD)
	for x in [16,136]:
		box(x,105,9,25,INK)
		box(x+1,105,6,24,WOOD)
		box(x+2,107,2,20,TRIM)
	for x in [31,102]:
		box(x,110,25,14,INK)
		box(x+2,112,21,10,WOOD)
		box(x+4,113,17,7,POST)
		box(x+9,115,6,2,TRIM)
	box(59,103,42,26,color.darkened(.33))
	box(61,103,38,24,color)
	for j in 8:box(61+j*5,126,3,6,TRIM)
	box(62,124,36,1,CREAM)
	if kind==6:item(Vector2(80,114),"crystal",1.75)
	else:Gem.icon(c,Vector2(80,114),STARS[kind],20)
	shelf(6,99,148)
	shelf(9,130,142)
	for j in 3:
		item(Vector2([20,42,124][j],[88,91,88][j]),GOODS[kind][j],1.45)
	bottle(139,99,color)
	# Shaded striped canopy.
	for row in 10:
		var left:=14-row
		var w:=160-2*left
		var y:=13+2*row
		box(left-2,y,w+4,3,INK)
		for j in 9:
			var start:=left+floori(w*j/9.0)
			var end:=left+floori(w*(j+1)/9.0)
			var panel:=color if j%2==0 else CREAM
			box(start,y,end-start,2,panel.darkened(.20-row*.018))
			box(start,y,1,2,panel.darkened(.39))
			if row in [2,8]:box(start+1,y,end-start-1,1,panel.lightened(.28))
	for j in 9:
		var x:=4+17*j
		var tone:=color if j%2==0 else CREAM
		box(x-1,33,19,8,INK)
		box(x+2,41,13,3,INK)
		box(x,33,17,6,tone.darkened(.16))
		box(x+2,35,13,6,tone)
		box(x+3,35,2,4,tone.lightened(.15))
		box(x,33,17,1,tone.lightened(.3))
		box(x+3,41,11,1,tone.darkened(.3))
	shelf(12,8,136)
	lantern(10,35)
	lantern(150,35)

func machine()->void:
	# Ceramic vending terminal with rounded shell, glass, coin box and feet.
	var ink:=Color("222338")
	var steel:=Color("435471")
	var high:=Color("98b0b5")
	box(39,7,82,124,INK)
	box(34,12,92,113,INK)
	box(38,14,84,109,steel)
	box(38,14,78,109,color.darkened(.33))
	box(41,10,73,112,color)
	box(43,11,69,2,color.lightened(.45))
	box(40,15,2,102,color.lightened(.31))
	for x in [42,101]:
		box(x,124,17,10,INK)
		box(x+2,126,13,5,steel)
		box(x+2,127,10,1,high)
	for y in [34,89]:box(39,y,76,2,ink)
	box(51,16,54,14,INK)
	box(53,18,50,10,Color("244956"))
	Gem.icon(c,Vector2(61,24),STARS[kind],12)
	for j in 6:box(74+j*4,22,3,3,CREAM if j!=int(clock*4)%6 else INK)
	box(44,38,55,47,INK)
	box(46,39,51,43,Color("163c53"))
	for i in 2:
		for j in 3:
			item(Vector2(54+17*j,49+21*i),GOODS[kind][(j+i)%3],1.10)
			box(47+j*17,59+i*21,15,2,Color("6585a2"))
			box(49+j*17,60+i*21,4,1,CREAM)
	for i in 28:
		box(46+i,69-i,5,1,Color("c7fffd35"))
		box(62+i,79-i,2,1,Color("c7fffd53"))
	box(101,41,11,40,ink)
	box(103,45,7,10,high)
	box(105,47,2,6,INK)
	for j in 3:box(104,60+j*6,5,3,Color("92ffdc") if j==int(clock*4)%3 else Color("388591"))
	box(46,95,48,24,ink)
	box(48,98,44,15,INK)
	box(50,99,40,4,steel)
	box(50,114,40,2,high)
	for j in 6:box(99,97+j*3,11,2,steel)
	for x in [43,111]:
		for y in [18,30,88,117]:
			box(x,y,2,2,color.darkened(.5))
			box(x,y,1,1,CREAM)
	for i in 9:
		box(58+i*3,91,2,1,CREAM if i%3 else steel)
	for j in 5:box(117,47+j*4,4,2,ink)
	glow(84,23,19,color)
	glow(77,57,38,color)
	c.draw_texture_rect(Art.texture("C137"),Rect2(96,94+roundi(sin(clock*3)),46,41),false)

func _smoke_and_sparks(sx:float,sy:float,age:float)->void:
	# Continuous thin dark smoke plumes + intermittent short-circuit sparks.
	for i in 4:
		var u:=fposmod(age*.72+i*.27,1.0)
		var px:=sx+(i-1.5)*6.0+sin(age*2.2+i*1.9)*5.0*u
		var py:=sy-u*42.0
		var r:=5.0+u*7.0
		c.draw_circle(Vector2(px,py),r,Color(Color("241e2e"),(1.0-u)*0.52))
	var burst:=fposmod(age*2.3,1.0)
	if burst<0.24:
		var k:=burst/0.24
		glow(roundi(sx),roundi(sy+6),18,Color("7ef0ff"))
		for j in 5:
			var ang:=-PI*0.85+j*0.5+sin(age*7.0)*0.3
			var dist:=6.0+k*22.0
			var sp:=Vector2(sx,sy+6)+Vector2.from_angle(ang)*dist
			box(sp.x-1.5,sp.y-1.5,3,3,Color("fff7b0") if j%2==0 else Color("6defff"))
	if age<0.65:
		# Impact debris flash and flying glass/wood shards.
		var p:=age/0.65
		var flash_a:=maxf(0.0,1.0-p*2.6)
		if flash_a>0.01:
			c.draw_circle(Vector2(80,82),44.0*(0.4+p*0.8),Color(Color("ffda8c"),flash_a*0.65))
		for j in 10:
			var ang:=j*TAU/10.0+0.35
			var vx:=cos(ang)*(38.0+float(j%3)*20.0)
			var vy:=sin(ang)*32.0-52.0
			var dx:=80.0+vx*p
			var dy:=82.0+vy*p+95.0*p*p
			var sz:=5.0*(1.0-p*0.5)
			var shard_col:=Color("7ecfe6") if kind in [0,2,5] else (color if j%2 else WOOD)
			box(dx,dy,sz,sz,shard_col)


func _broken_machine(age:float)->void:
	var ink:=Color("1b1b2d")
	var steel:=Color("313a4d")
	box(39,14,82,117,INK)
	box(35,20,90,104,INK)
	box(38,22,84,100,steel)
	box(40,18,74,104,color.darkened(.52))
	box(42,19,69,3,color.darkened(.26))
	# Dented corner and scorch streaks.
	box(40,18,16,12,INK)
	box(44,24,18,3,steel)
	for s in [52,69,88]:
		box(s,40,6,34,Color("16132180"))
	# Broken dark screen + jagged glass shards.
	box(45,42,54,44,INK)
	box(47,44,50,40,Color("0f1e2e"))
	# Tumbled goods slumped at bottom corner.
	item(Vector2(57,74),"med" if kind!=2 else "air",0.9)
	item(Vector2(79,76),GOODS[kind][1],0.85)
	c.draw_colored_polygon(PackedVector2Array([Vector2(47,44),Vector2(66,44),Vector2(53,58)]),Color("88c9d655"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(97,44),Vector2(97,62),Vector2(82,48)]),Color("88c9d64a"))
	c.draw_line(Vector2(53,58),Vector2(76,79),Color("d6f7ff88"),1.6)
	c.draw_line(Vector2(68,54),Vector2(92,80),Color("101120"),2.0)
	# Dead marquee & blinking red fault LED.
	box(51,22,52,12,INK)
	box(53,24,48,8,Color("1d2630"))
	var led_on:=fposmod(age*4.5,1.0)<0.42
	for j in 3:
		var lcol:=Color("ff5a4a") if (j==0 and led_on) else Color("4a2026")
		box(104,60+j*6,5,3,lcol)
	if led_on:
		glow(106,61,15,Color("ff4433"))
	# Bent legs & fallen hatch.
	box(42,122,17,11,INK)
	box(100,124,18,9,INK)
	box(48,97,46,20,ink)
	box(51,103,40,11,Color("232535"))
	_smoke_and_sparks(74,36,age)


func _broken_stall(age:float)->void:
	# Collapsed crooked counter and sagging striped awning.
	box(14,48,132,82,INK)
	box(18,52,124,70,Color("241522"))
	for side in [20,132]:
		box(side,50,7,76,POST.darkened(.3))
	# Cracked, tilted wooden planks.
	c.draw_line(Vector2(14,104),Vector2(146,118),INK,30)
	c.draw_line(Vector2(16,104),Vector2(144,117),WOOD.darkened(.35),20)
	c.draw_line(Vector2(70,96),Vector2(82,128),INK,4)
	# Fallen striped awning sagging across front.
	for j in 8:
		var x:=6+j*18
		var sag:=roundf(sin(j*0.48)*14.0)
		var tone:=color.darkened(.38) if j%2==0 else CREAM.darkened(.42)
		box(x-1,38+sag,19,16,INK)
		box(x,40+sag,17,12,tone)
	# Dark dangling broken lantern.
	c.draw_line(Vector2(18,46),Vector2(24,70),INK,2)
	box(19,69,10,12,INK)
	box(21,71,6,8,Color("4f2d28"))
	# Scattered broken goods on top.
	item(Vector2(48,96),GOODS[kind][0],1.15)
	item(Vector2(106,102),GOODS[kind][2],1.05)
	_smoke_and_sparks(80,58,age)


const VENDING_OK: Texture2D = preload("res://game/art/v23/props/vending_ok.png")
const VENDING_BROKEN: Texture2D = preload("res://game/art/v23/props/vending_broken.png")
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")

func draw(canvas:CanvasItem,foot:Vector2,code:int,t:float,factor:float,broken_t:float=-1.0)->void:
	c=canvas
	kind=code
	color=PAINT[code]
	clock=t
	var sz := 172.0 * factor
	if broken_t >= 0.0:
		var settle := clampf(broken_t / 0.35, 0.0, 1.0)
		var tilt := (0.035 if code % 2 == 0 else -0.035) * settle + sin(broken_t * 32.0) * 0.03 * maxf(0.0, 1.0 - broken_t / 0.45)
		base = Transform2D(tilt, Vector2.ONE, 0.0, foot)
		c.draw_set_transform_matrix(base)
		c.draw_texture_rect(VENDING_BROKEN, Rect2(-sz * 0.5, -sz * 0.955, sz, sz), false)
		c.draw_set_transform(Vector2.ZERO)
		base = Transform2D(0.0, Vector2.ONE * factor, 0.0, (foot - Vector2(80, 137) * factor).round())
		c.draw_set_transform_matrix(base)
		_smoke_and_sparks(80, 58, broken_t)
		c.draw_set_transform(Vector2.ZERO)
		c = null
		return
	var pulse := 0.88 + 0.12 * sin(t * 2.6 + float(code))
	# Landmarks in 0-deg orthographic vending_ok.png (512x512, base_y=0.9549):
	# hanging turquoise lantern at (0.0579, 0.4667), warm supply cabinet at (0.5000, 0.6137).
	var lantern_at := foot + Vector2(-0.442, -0.488) * sz
	var cabinet_at := foot + Vector2(0.0, -0.341) * sz
	var cyan_r := sz * 0.30 * pulse
	c.draw_texture_rect(SOFT_GLOW, Rect2(lantern_at - Vector2(cyan_r, cyan_r), Vector2(cyan_r * 2.0, cyan_r * 2.0)), false, Color("6cf2ff", 0.36 * pulse))
	var warm_r := sz * 0.42
	c.draw_texture_rect(SOFT_GLOW, Rect2(cabinet_at - Vector2(warm_r, warm_r), Vector2(warm_r * 2.0, warm_r * 2.0)), false, Color("ffb35c", 0.24 * pulse))
	c.draw_texture_rect(VENDING_OK, Rect2(foot.x - sz * 0.5, foot.y - sz * 0.955, sz, sz), false)
	var lan_inner := sz * 0.16 * pulse
	c.draw_texture_rect(SOFT_GLOW, Rect2(lantern_at - Vector2(lan_inner, lan_inner), Vector2(lan_inner * 2.0, lan_inner * 2.0)), false, Color("8ef8ff", 0.26 * pulse))
	c = null
