extends Node2D
## Shared surface view. The crew board before the cabin seals. Short VTOL
## repositioning uses the ship's local drive, separate from interplanetary fuel.
const Vista = preload("res://game/art/vista.gd")
const Cast = preload("res://game/art/cast.gd")
const Interior=preload("res://game/food/interior.gd")
const HOP := 3.0
var t := 0.0
var title := false
var dusk := 0.0
var camera := 0.0
var old_camera := 0.0
var moving_time := 0.0
var aim := 1
var cabin

func _ready() -> void:
	scale=Vector2(3,3)
	if title:
		cabin=Interior.new(0,4,1)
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
	var seed_id: int=42 if title else Game.s.seed_id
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
	var hangar:int=1 if title else Game.s.shop.hangar
	if flying>0:
		draw_rect(Rect2(x-68,205,136,3),Color("110f2842"))
		for i in 20:
			var life:=fposmod(t*2.0+i*.287,1.0)
			var off:=(-1 if i%2 else 1)*(52+life*66)
			draw_rect(Rect2(x+off,204-life*(i%8),2+i%5,2),Color(1,.78,.56,(1-life)*flying*.85))
	Vista.lander(self,base,t,1,hangar,1 if title else Game.s.shop.stove,opened,flying*.65,false,biome,4 if title else 3+Game.s.shop.seats)
	if moving_time<=0.0:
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

func _open_house(p:Vector2) -> void:
	var origin:=p-Vector2(69,66)
	var room:=Rect2(origin,Vector2(112,37))
	Interior.walls(self,room,cabin.cabin,cabin.halo)
	var kinds:=["jelly","mole","pilot","slug"]
	for i in 4:
		var seat:Vector2=origin+Vector2(Interior.seat_x(i,4)*.5,30.)
		Cast.guest(self,seat,t+i,kinds[i],-1 if i%2 else 1,"eat" if i%2 else "sit",.78)
	Cast.chef(self,origin+Vector2(93,30.5),t,-1,"cook","none",.89)
	draw_texture_rect(cabin.counter,room,false)
	Cast.item(self,origin+Vector2(27,26),"soup",.65)
	Cast.item(self,origin+Vector2(66,26),"grill",.65)
