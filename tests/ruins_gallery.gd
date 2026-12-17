extends Node2D
## 独立的实机美术验收架。采用真实矿层绘制、20 像素网格及装配式遗迹。
const Cave=preload("res://game/world/caverns.gd")
const Art=preload("res://game/field/ruin_art.gd")
const Cast=preload("res://game/art/cast.gd")
const Terrain=preload("res://game/world/cavern_art.gd")
var pieces:Array=[]
var mine=Cave.new()
class Natural extends Terrain:
	func _relief(c:CanvasItem,camera:Vector2)->void:
		super._relief(c,camera)
		c._backing()

	func _falling(m,c:CanvasItem,camera:Vector2,clock:float)->void:
		c._objects()
		super._falling(m,c,camera,clock)

	func _fringe(_c:CanvasItem,_p:Vector2,_zone:int,_index:int) -> void:
		pass
var style:=0
var step:=0
var t:=1.2
var cam:=Vector2(-240,188)
var at:=Vector2(100,52)

func _ready() -> void:
	scale=Vector2(3,3)
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	Game.test_mode=true
	mine.setup(42,0,3,{})
	for x in range(-15,16):
		for y in range(8,27):
			var inside := absf(x+.5)<=7.0 and y>=12 and y<=20
			var passage := y>=16+(absi(x)+1)%2 and y<=20
			var hill := x>=9 and y>=15 and y<=19
			var shaft := x in [-4,-3] and y<13
			var kind := "air" if inside or passage or hill or shaft else "rock"
			if x in [7,8,9,10] and y==20: kind="water"
			if y==20 and x>=-7 and x<=6:kind="site_wall"
			if y==12 and x in [-7,-6,-5,4,5,6]:kind="site_wall"
			if y>11 and y<17 and (x in [-8,7] or (y>13 and x in [-9,8])):kind="air"
			if y in [13,14] and x<=-10 and x>=-11:kind="crystal"
			if y==22 and x in [-4,-3,-2]:kind="crystal"
			if y==23 and x in [-5,-4,-1]:kind="crystal"
			if y==12 and x in [8,9]:kind="ore"
			if y==13 and x in [9,10,11]:kind="ore"
			if y==20 and (x>=11 or x<=-8):kind="rock"
			mine._put(x,y,kind)
	for x in range(-15,16):
		mine._put(x,21,"crystal" if x in [8,9] else "rock")
	mine._put(9,22,"crystal")
	mine._put(10,22,"crystal")
	mine._art=Natural.new()
	if mine.get("sites")!=null:mine.sites=null
	mine.volume=mine.Relief.new(mine._grid,mine.WIDTH,mine.gate,42)
	mine.physics=mine.Strata.new()
	mine.physics.native_roots(mine)
	mine.physics.setup(mine,{})
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():return
	var styles:=range(4) if args.size()<2 else [int(args[1])]
	for i in styles:
		style=i
		for tick in 2:
			queue_redraw()
			await RenderingServer.frame_post_draw
		var im:=get_viewport().get_texture().get_image()
		im.save_png(args[0].path_join("culture-%d.png"%i))
	await Sound.shutdown()
	get_tree().quit()

func piece(x:int,y:int,id:String,status:=0)->void:
	var p:=at+Vector2(x,y)*20.0
	if id=="pot" and y==6:p.y+=3
	Art.draw_piece(self,p,style,id,status,t)
	pieces.append([p,id,status])

func _backing() -> void:
	Art.backdrop(self,Rect2(at,Vector2(280,160)),style,t,true)


func _objects() -> void:
	for i in 14:
		piece(i,8,"floor")
	for i in 3:
		piece(i,0,"beam",1 if i==2 else 0)
		piece(11+i,0,"beam")
	piece(0,0,"beam")
	Art.link(self,at+Vector2(70,150),at+Vector2(70,132),style,"wire",1,t)
	Art.link(self,at+Vector2(70,132),at+Vector2(190,132),style,"wire",1,t)
	Art.link(self,at+Vector2(190,132),at+Vector2(190,150),style,"wire",1,t)
	Art.link(self,at+Vector2(250,100),at+Vector2(250,70),style,"pipe",1,t)
	Art.link(self,at+Vector2(250,70),at+Vector2(211,70),style,"pipe",1,t)
	Art.link(self,at+Vector2(211,70),at+Vector2(211,110),style,"pipe",1,t)
	piece(12,4,"rotor",1)
	piece(10,5,"pipe",1)
	piece(0,7,"pot")
	piece(1,7,"crate")
	piece(1,6,"pot",1)
	piece(3,7,"lever",1)
	piece(6,7,"plate")
	piece(7,7,"tablet",1)
	piece(9,7,"door")
	piece(9,6,"door")
	piece(9,5,"wall")
	piece(11,7,"chest")
	piece(13,7,"pot")
	piece(12,7,"crate",2)
	Art.fringe(self,Rect2(at,Vector2(280,180)),style,t,{"area":Rect2i(-7,12,14,9),"style":0},mine)


func _draw()->void:
	pieces.clear()
	var feet:=at+Vector2(101,160)
	mine.render(self,cam,cam+feet,t)
	var rope=PackedVector2Array([Vector2(170,0),Vector2(170,51),feet-Vector2(7,11)])
	draw_polyline(rope,Color("140e22"),3.0)
	draw_polyline(rope,Color("ffd485"),1.0)
	Cast.chef(self,feet,t,1,"idle","drill",1.0)
	mine.foreground(self,cam,cam+feet,t)
	for item in pieces:Art.spill(self,item[0],style,item[1],item[2],t)
	for crystal_at in [Vector2(31,99),Vector2(181,257),Vector2(419,237)]:
		Art.spill(self,crystal_at-Vector2(10,10),style,"crystal",1,t)
	Art.spill(self,at+Vector2(130,62),style,"core",1,t)
	for j in range(16):
		var v:=float(j)/16.0
		var tint:=Color(0.015,0.032,0.075,.07)
		draw_rect(Rect2(0,0,63*v,270),tint)
		draw_rect(Rect2(480-63*v,0,63*v,270),tint)
		draw_rect(Rect2(0,0,480,36*v),tint)
		draw_rect(Rect2(0,270-36*v,480,36*v),tint)
