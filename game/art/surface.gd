extends Node2D
## Shared surface view. The crew board before the cabin seals. Short VTOL
## repositioning uses the ship's local drive, separate from interplanetary fuel.
const Vista = preload("res://game/art/vista.gd")
const Cast = preload("res://game/art/cast.gd")
const Hulls = preload("res://game/art/hulls.gd")
const Interior=preload("res://game/food/interior.gd")
const CRISP_SHADER = preload("res://game/art/pixel_crisp.gdshader")
const HOP := 3.0
var t := 0.0
var title := false
var dusk := 0.0
var camera := 0.0
var old_camera := 0.0
var moving_time := 0.0
var aim := 1
var cabin: Interior

func _ready() -> void:
	scale=Vector2(3,3)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = CRISP_SHADER
	material = mat
	if title:
		var style := Hulls.selected()
		cabin = Interior.new(style, Interior.BASE_SEATS[style], 1)
	camera=0.0 if title else Game.s.site_x*20.0
	old_camera=camera
	dusk=0.0 if title or not Game.s.evening else 1.0

func _process(dt: float) -> void:
	if not Game.settings.motion:
		camera=Game.s.site_x*20.0 if not title else 0.0
		moving_time=0.0
		queue_redraw()
		return
	t+=dt
	if not title and moving_time>0.0:
		var prev:=moving_time
		moving_time=maxf(0.0,moving_time-dt)
		var ratio:=smoothstep(0.27,.73,1.0-moving_time/HOP)
		camera=lerpf(old_camera,Game.s.site_x*20.0,ratio)
		if prev>=2.26 and moving_time<2.26: Sound.fx("thruster")
		if prev>=1.3 and moving_time<1.3: Sound.fx("landing")
		if prev>=.8 and moving_time<.8: Sound.fx("servo")
	queue_redraw()

func move_to(x: int) -> void:
	if x==Game.s.site_x:
		return
	aim=signi(x-Game.s.site_x)
	old_camera=camera
	moving_time=HOP
	Game.s.site_x=x
	Game.save_game()
	Sound.fx("servo")

func _draw() -> void:
	var x:=333 if title else 240
	var biome: int=0 if title else Game.s.biome
	var seed_id: int=42 if title else Game.cave_seed()
	Vista.land(self,t,biome,camera,dusk,seed_id)
	if not title:
		var dx:=int(round(camera))%200
		for i in range(-2,3):
			var px:=x-106-dx+i*200
			if px<0 or px>480:
				continue
			draw_rect(Rect2(px-10,206,21,3),Color("343042"))
			draw_rect(Rect2(px-8,206,17,2),Color("191a32"))
			for j in range(5):
				draw_rect(Rect2(px-9+4*j,206,2,1),Color("e8914e"))
	var progress:=1.0-moving_time/HOP
	var opened:=1.0-smoothstep(.0,.3,progress)+smoothstep(.70,1.0,progress)
	var flying:=smoothstep(.21,.43,progress)*(1.0-smoothstep(.57,.79,progress))
	var shift:=roundf(sin(progress*TAU)*aim*6)*flying
	var base:=Vector2(x+shift,206.0-roundf(flying*30.0))
	var style := Hulls.selected()
	var seats: int = Interior.BASE_SEATS[style]
	if not title:
		seats += int(Game.s.shop.seats)
	elif cabin.hull != style:
		cabin = Interior.new(style, seats, 1)
	var hangar:int=2 if title else maxi(1 if style == 4 else 0, Game.s.shop.hangar)
	if flying>0:
		draw_rect(Rect2(x-68,205,136,3),Color("110f2842"))
		for i in 20:
			var life:=fposmod(t*2.0+i*.287,1.0)
			var off:=(-1 if i%2 else 1)*(52+life*66)
			draw_rect(Rect2(x+off,204-life*(i%8),2+i%5,2),Color(1,.78,.56,(1-life)*flying*.85))
	Vista.lander(self,base,t,1,hangar,1 if title else Game.s.shop.stove,opened,flying*.65,false,biome,seats,title)
	if moving_time<=0.0:
		if not title and not Game.s.get("exhibit","").is_empty():
			_showcase(Game.s.exhibit,Vector2(x-148,206))
		var px:=x-106
		draw_rect(Rect2(px-9,205,19,2),Color("211832bd"))
		if not title:
			Cast.chef(self,Vector2(px,206),t,1,"idle","none" if Game.s.evening else "drill")
		if title:
			_open_house(base)
			Cast.guest(self,Vector2(px,206),t,"robot",1)
			Cast.guest(self,Vector2(x+106,206),t+0.4,"moss",-1)
		elif Game.s.market:
			Cast.guest(self,Vector2(x+106,206),t+1.7,"merchant",-1)
		elif Game.s.evening:
			Cast.guest(self,Vector2(x+106,206),t+2,"mole",-1)

func _showcase(id:String,p:Vector2)->void:
	var texture:=preload("res://game/field/artwork.gd").texture(id)
	if not texture:return
	draw_rect(Rect2(p-Vector2(16,3),Vector2(32,4)),Color("221c2c"))
	draw_rect(Rect2(p-Vector2(13,34),Vector2(26,31)),Color("152a38eb"))
	draw_rect(Rect2(p-Vector2(12,32),Vector2(24,24)),Color("2c5160"))
	draw_rect(Rect2(p-Vector2(13,7),Vector2(26,2)),Color("c6683b"))
	draw_rect(Rect2(p-Vector2(14,35),Vector2(28,2)),Color("f7b761"))
	draw_texture_rect(texture,Rect2(p-Vector2(11,31),Vector2(22,22)),false)
	draw_line(p-Vector2(11,24),p-Vector2(4,31),Color("bffdfa7f"),1.0)
	draw_rect(Rect2(p-Vector2(6,4),Vector2(12,1)),Color("77e7e0"))

func _open_house(p:Vector2) -> void:
	var origin := p - cabin.pivot * .5
	var room := Rect2(origin, cabin.area.size * .5)
	var kinds := ["jelly", "mole", "pilot", "slug"]
	var dishes := ["soup", "grill", "skewer", "rice"]
	for i in cabin.amount:
		var seat := origin + Vector2(cabin.seat(i), cabin.floor_y) * .5
		Cast.guest(self,seat,t+i,kinds[i],-1 if i%2 else 1,"eat" if i%2 else "sit",.78)
	var chef := origin + Vector2(cabin.chef_x, cabin.floor_y) * .5
	Cast.chef(self,chef,t,cabin.direction,"cook","none",.89)
	Hulls.counter(self, cabin.hull, room)
	Interior.settings(self, room, cabin.hull, cabin.amount, 1)
	for i in cabin.amount:
		var dish := origin + Vector2(cabin.seat(i) + 3, cabin.deck) * .5
		Cast.item(self, dish, dishes[i], .7)
