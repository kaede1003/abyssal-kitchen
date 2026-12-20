extends Node2D
## The crash site is a fixed landmark. Only the robot and its portable
## winch can change shafts in the story. Free flight moves the whole hull.
signal instruments(alpha:float)
const Mooring=preload("res://game/art/mooring.gd")
const Winch=preload("res://game/art/field_winch.gd")
const Vista = preload("res://game/art/vista.gd")
const Cast = preload("res://game/art/cast.gd")
const Hulls = preload("res://game/art/hulls.gd")
const Interior=preload("res://game/food/interior.gd")
const CRISP_SHADER = preload("res://game/art/pixel_crisp.gdshader")
const HOP := Mooring.DURATION
var t := 0.0
var title := false
var dusk := 0.0
var camera := 0.0
var transit:Mooring
var pending_direction:=0
var worker_site:=0
var worker_field:=0
var homebound:=false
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
	if not title:
		camera=Game.ship_x()*20.
		worker_site=Game.s.site_x
		worker_field=Game.cave_seed()
		if Game.s.mode=="story" and Game.s.evening:
			homebound=true
			# The debrief stays legible. Show the crew's return only after
			# dismissal, unless they came straight out of the clone pod.
			if Game.settings.motion and not Game.s.debrief.is_empty() and not Game.s.debrief.get("dead",false) and (worker_field!=Game.ship_seed() or worker_site!=0):
				transit=Mooring.new(true,worker_field,worker_site,Game.ship_seed(),0,-1 if worker_site>=0 else 1)
			else:
				worker_site=0
				worker_field=Game.ship_seed()
	dusk=0.0 if title or not Game.s.evening else 1.0


func _process(dt: float) -> void:
	if not Game.settings.motion:
		if transit:_settle()
		queue_redraw()
		return
	t+=dt
	if transit and (not homebound or Game.s.debrief.is_empty()):
		transit.advance(dt)
		if not transit.grounded:
			camera=transit.pan
			instruments.emit(transit.hud)
		if transit.time>=HOP-.00001:
			worker_site=transit.destination
			worker_field=transit.target
			var next:=pending_direction
			_settle()
			if next and (worker_field!=Game.cave_seed() or worker_site!=Game.s.site_x):
				transfer(worker_field,next)
	queue_redraw()


func _settle()->void:
	if not Game.settings.motion:
		worker_site=0 if homebound else Game.s.site_x
		worker_field=Game.ship_seed() if homebound else Game.cave_seed()
	camera=0. if Game.s.mode=="story" else worker_site*20.
	transit=null
	pending_direction=0
	instruments.emit(1.)
	queue_redraw()


func transfer(seed_before:int,direction:int)->void:
	if not Game.settings.motion:
		_settle()
		return
	# Coalesce successive presses before departure. An ongoing walk must
	# finish at the current post before travelling to a newly chosen one.
	if transit:
		if transit.time<(.23 if transit.grounded else Mooring.CUT):
			transit.target=Game.cave_seed()
			transit.destination=Game.s.site_x
			transit.direction=direction if transit.source!=transit.target else signi(transit.destination-transit.origin)
		else:
			pending_direction=direction
		return
	transit=Mooring.new(Game.s.mode=="story",seed_before,worker_site,Game.cave_seed(),Game.s.site_x,direction)
	Sound.fx("select" if transit.grounded else "servo")


func move_to(x: int) -> void:
	if x==Game.s.site_x:return
	var direction:=signi(x-Game.s.site_x)
	Game.s.site_x=x
	transfer(Game.cave_seed(),direction)
	Game.save_game()


func worker_x()->float:
	var start:=Winch.station(worker_field,worker_site)
	if not transit or not transit.grounded:return start
	return lerpf(start,Winch.station(transit.target,transit.destination),transit.distance_ratio)


func scenery_seed()->int:
	if title:return 42
	if transit and not transit.grounded:
		return transit.source if transit.time<Mooring.CUT else transit.target
	return Game.ship_seed()


func _draw() -> void:
	var x:=333 if title else 240
	var biome: int=0 if title else Game.s.biome
	var story:bool=not title and Game.s.mode=="story"
	Vista.land(self,t,biome,camera,dusk,scenery_seed())
	if not title and not story:
		var dx:=int(round(camera))%200
		for i in range(-2,3):
			var px:=x-106-dx+i*200
			if px<0 or px>480:
				continue
			draw_rect(Rect2(px-10,206,21,3),Color("343042"))
			draw_rect(Rect2(px-8,206,17,2),Color("191a32"))
			for j in range(5):
				draw_rect(Rect2(px-9+4*j,206,2,1),Color("e8914e"))
	var base:=Vector2(x,206.)
	var flying:bool=not story and transit!=null
	if flying:
		base+=Vector2(transit.drift,-transit.lift).snapped(Vector2.ONE/3.)
	var style := Hulls.selected()
	var seats: int = Interior.BASE_SEATS[style]
	if not title:
		seats += int(Game.s.shop.seats)
	elif cabin.hull != style:
		cabin = Interior.new(style, seats, 1)
	var hangar:int=2 if title else maxi(1 if style == 4 else 0, Game.s.shop.hangar)
	if flying:transit.draw_wake(self,base)
	Vista.lander(self,base,t,1,hangar,1 if title else Game.s.shop.stove,
		transit.deploy if flying else 1.,transit.thrust if flying else 0.,false,biome,seats,title)
	if flying:
		var boarding:=minf(transit.time,HOP-transit.time)
		if boarding<.23:
			var step:=smoothstep(0.,.23,boarding)
			var pos:=Vector2(x-106.+24.*step,206.-8.*step*step)
			Cast.chef(self,pos,t,1 if transit.time<1. else -1,"walk","drill",1.-step*.18)
		if transit.opacity>0.:
			draw_rect(Rect2(0,0,480,270),Color(.014,.02,.05,transit.opacity))
	else:
		if not title and not Game.s.get("exhibit","").is_empty():
			_showcase(Game.s.exhibit,Vector2(x-148,206))
		var px:=x-106
		if story:
			var goal:=Winch.station(transit.target,transit.destination) if transit else worker_x()
			Winch.draw(self,transit,worker_x(),goal,t,homebound)
		else:
			draw_rect(Rect2(px-9,205,19,2),Color("211832bd"))
			if not title:Cast.chef(self,Vector2(px,206),t,1,"idle","none" if Game.s.evening else "drill")
		if title:
			_open_house(base)
			Cast.guest(self,Vector2(px,206),t,"robot",1)
			Cast.guest(self,Vector2(x+106,206),t+0.4,"moss",-1)
		elif Game.s.market:
			Cast.guest(self,Vector2(x+(68 if story else 106),206),t+1.7,"merchant",-1)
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
