extends RefCounted
## Permanent ledges host supply lockers and returning local merchants.
## Stock and the once-per-day ledger follow each planet's world snapshot.
const NAMES := ["井道补给机","露芽药铺","冰泉冷柜","钳匠工坊","星铃商队","旧舰密库"]
const NESTS := [Vector2i(12,11),Vector2i(-34,24),Vector2i(43,41),Vector2i(-63,59),Vector2i(62,86),Vector2i(-71,119)]
const VEND := [0,2,5]
const KEEP_CLEAR := [Vector2i(-24,26),Vector2i(36,58),Vector2i(-52,92)]
var sites:Array=[]
var current:Dictionary={}

func setup(d)->void:
	if not d.cave.continental:return
	var world:Dictionary=Game.s.world
	if not world.has("shops"):
		var occupied:={}
		for specimen in d.life.actors:occupied[specimen.home]=true
		for mob in d.fauna.mobs:occupied[d.tile_at(mob.p)]=true
		for k in NESTS.size():
			var cell:=_find_site(d,k,occupied)
			if cell!=d.NONE:
				sites.append({"x":cell.x,"y":cell.y,"kind":k,"name":NAMES[k],"day":Game.s.day,"sold":{}})
		world.shops={"sites":sites}
	else:
		sites=world.shops.sites
	for site in sites:
		if site.day!=Game.s.day:
			site.day=Game.s.day
			site.sold={}

func _find_site(d,k:int,occupied:Dictionary)->Vector2i:
	var cave=d.cave
	var target:Vector2i=NESTS[k]
	var best:Vector2i=d.NONE
	var weight:=INF
	var reserved:Array[Vector2i]=cave.special_sites(cave.seed_id,Game.s.world.continent.story)
	reserved.append_array(KEEP_CLEAR)
	for y in range(maxi(5,target.y-7),mini(cave.ceiling-4,target.y+9)):
		for x in range(target.x-19,target.x+20):
			if absi(x)<6 or cave.stops.has(x):continue
			if cave.tile(x,y)!="air" or cave.tile(x,y-1)!="air" or not cave.solid(x,y+1):continue
			var cell:=Vector2i(x,y)
			var score:=absf(target.x-x)+2.2*absf(target.y-y)
			if score>=weight:continue
			var free:=true
			for p in reserved:
				if absi(x-p.x)<7 and absi(y-p.y)<5:free=false
			if not free:continue
			for room in cave.sites.rooms:
				if room.area.grow(2).has_point(cell):
					free=false
					break
			if not free:continue
			for dx in range(-1,2):
				if not cave.solid(x+dx,y+1):score+=5
				for dy in range(-2,1):
					var u:=cell+Vector2i(dx,dy)
					if cave.tile(u.x,u.y)!="air":
						if dy==-2 or (k in VEND and dx!=0 and dy<0):score+=6
						else:free=false
					if occupied.has(u):score+=7
					if d.flora._occupied.has(u):score+=2
			if free and score<weight:
				best=cell
				weight=score
	return best

static func center(site:Dictionary)->Vector2i:
	return Vector2i(site.x,site.y)

static func active(d,site:Dictionary)->bool:
	var p:=center(site)
	return d.surveyed(p) and d.cave.tile(p.x,p.y)=="air" and d.cave.tile(p.x,p.y-1)=="air" and d.cave.falling_at(p.x,p.y)=="air"

func find(d,cell:Vector2i)->Dictionary:
	for site in sites:
		var p:=center(site)
		if absi(cell.x-p.x)>int(site.kind not in VEND) or cell.y>p.y or cell.y<p.y-1:continue
		if active(d,site):return site
	return {}

func use(d,cell:Vector2i)->bool:
	if d.fauna.boss_active or d.hp<=0 or d.recovering:return false
	var site:Dictionary
	if cell==d.NONE:
		for booth in sites:
			if near(d,booth):
				site=booth
				break
	else:
		site=find(d,cell)
		if not site.is_empty() and not near(d,site):
			d.hint("再靠近一点")
			return true
	if site.is_empty():return false
	current=site
	d.show_card("shop")
	return true

func near(d,site:Dictionary)->bool:
	var p:Vector2=d.center_of(center(site))
	return d.actor.distance_squared_to(p)<=44*44 and active(d,site) and d.rope.clear(d.actor,p,Vector2.ONE*.45)


var _art:=preload("res://game/art/shop_art.gd").new()

func paint(c:CanvasItem,d,cam:Vector2,t:float)->void:
	for site in sites:
		var cell:=center(site)
		var foot:Vector2=(d.center_of(cell)+Vector2(0,10)-cam).round()
		if not Rect2(-40,-6,560,336).has_point(foot) or not active(d,site):continue
		# A counter is fixed to the back wall. Show the brackets if the
		# player has dug out the rock shelf underneath.
		var scale:=.29 if site.kind in VEND else .34
		var radius:=14 if site.kind in VEND else 25
		if not d.cave.solid(cell.x,cell.y+1):
			c.draw_rect(Rect2(foot-Vector2(radius,1),Vector2(2*radius,3)),Color("3e3140"))
			for x in [-8,8]:
				for k in 5:c.draw_rect(Rect2(foot+Vector2(x+signi(x)*k,6-k),Vector2(2,1)),Color("d18254"))
		var hue:Color=_art.PAINT[site.kind]
		for k in 6:c.draw_circle(foot-Vector2(0,20),35-k*4,Color(hue,.04))
		_art.draw(c,foot,site.kind,t if Game.settings.motion else 0.0,scale)
		var coin:=foot-Vector2(0,roundf(137*scale)+5+(roundf(sin(t*2)) if Game.settings.motion else 0))
		c.draw_circle(coin,6,Color("202236"))
		for k in 3:
			c.draw_rect(Rect2(coin+Vector2(-3+k,1+k),Vector2(7-k*2,1)),Color("ffe087"))
		c.draw_rect(Rect2(coin-Vector2(3,3),Vector2(7,2)),Color("f2985d"))
