extends RefCounted
## Permanent ledges host supply lockers and returning local merchants.
## Stock and the once-per-day ledger follow each planet's world snapshot.
const NAMES := ["井道补给机","露芽药铺","冰泉冷柜","钳匠工坊","星铃商队","旧舰密库","神秘商人"]
const NESTS := [Vector2i(24,28), Vector2i(-42,44), Vector2i(48,86), Vector2i(-64,116), Vector2i(66,176), Vector2i(-74,216), Vector2i(58,264)]
const VEND := [0,2,5]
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
		var has_mystic:=false
		for st in sites:
			if int(st.get("kind",-1))==6:
				has_mystic=true
				break
		if not has_mystic:
			var occupied:={}
			for specimen in d.life.actors:occupied[specimen.home]=true
			for mob in d.fauna.mobs:occupied[d.tile_at(mob.p)]=true
			var mcell:=_find_site(d,6,occupied)
			if mcell!=d.NONE:
				sites.append({"x":mcell.x,"y":mcell.y,"kind":6,"name":NAMES[6],"day":Game.s.day,"sold":{}})
	for site in sites:
		if site.day!=Game.s.day:
			site.day=Game.s.day
			site.sold={}

func _find_site(d,k:int,occupied:Dictionary)->Vector2i:
	var cave=d.cave
	var target:Vector2i=NESTS[k]
	var best:Vector2i=d.NONE
	var weight:=INF
	var reserved:Array[Vector2i]=cave.mainland.points.duplicate()
	reserved.append_array(cave.mainland.elites)
	for site in cave.law_sites:reserved.append(site.cell)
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

static func usable(d,site:Dictionary)->bool:
	return active(d,site) and not site.get("broken",false) and not site.get("falling",false)

static func _supported(cave,site:Dictionary)->bool:
	var x:=int(site.x)
	var y:=int(site.y)
	if y>=cave.depth-1:return true
	if site.kind in VEND:
		return cave.solid(x,y+1)
	# A 3-wide stall stays up on its centre or both flanking legs.
	return cave.solid(x,y+1) or (cave.solid(x-1,y+1) and cave.solid(x+1,y+1))

func tick(d,dt:float)->void:
	if sites.is_empty():return
	var cave=d.cave
	for site in sites:
		if site.get("broken",false):
			site.crash_t=float(site.get("crash_t",1.2))+dt
		var falling:bool=site.get("falling",false)
		if not falling and not _supported(cave,site):
			falling=true
			site.falling=true
			site.fall_start_y=int(site.y)
			site.fy=0.0
			site.vy=0.0
			if absi(int(site.x)-d.tile_at(d.actor).x)<20 and absi(int(site.y)-d.tile_at(d.actor).y)<14:
				Sound.fx("break")
		if not falling:continue
		var vy:=minf(260.0,float(site.get("vy",0.0))+cave.gravity*dt)
		var fy:=float(site.get("fy",0.0))+vy*dt
		site.vy=vy
		while fy>=d.TILE:
			if _supported(cave,site) or cave.solid(int(site.x),int(site.y)+1):
				fy=0.0
				break
			fy-=d.TILE
			site.y=int(site.y)+1
			if is_instance_valid(d.view) and Game.settings.motion:
				d.view.burst(d.center_of(center(site))+Vector2(0,8),Color("d2b48c"),2,18.0)
		site.fy=fy
		if _supported(cave,site) or int(site.y)>=cave.depth-1:
			site.falling=false
			site.fy=0.0
			site.vy=0.0
			var drop_tiles:=int(site.y)-int(site.get("fall_start_y",site.y))
			site.erase("fall_start_y")
			var p:Vector2=d.center_of(center(site))
			var near_cam:bool=absf(p.x-d.actor.x)<280.0 and absf(p.y-d.actor.y)<180.0
			if drop_tiles>=2 and not site.get("broken",false):
				site.broken=true
				site.crash_t=0.0
				if d.card=="shop" and is_same(current,site):
					d.show_card("")
				if near_cam:
					d.view.quake(2.6)
					d.view.burst(p+Vector2(0,4),Color("ffe29c") if site.kind in VEND else Color("d88f54"),16,74.0)
					d.view.ring(p,Color("ff8c5a"),28.0,0.42)
					d.hud.float_text(p+Vector2.UP*16,"已损毁",Color("ff7a66"))
					Sound.fx("break")
			elif near_cam and drop_tiles>=1:
				d.view.quake(0.9)
				d.view.burst(p+Vector2(0,8),Color("c2b3a3"),7,34.0)
				Sound.fx("step")

func find_any(d,cell:Vector2i)->Dictionary:
	for site in sites:
		var p:=center(site)
		if absi(cell.x-p.x)>int(site.kind not in VEND) or cell.y>p.y or cell.y<p.y-1:continue
		if active(d,site):return site
	return {}

func find(d,cell:Vector2i)->Dictionary:
	var site:=find_any(d,cell)
	return site if not site.is_empty() and usable(d,site) else {}

func tip(d,cell:Vector2i)->String:
	var site:=find_any(d,cell)
	if site.is_empty() or site.get("falling",false):return ""
	if site.get("broken",false):
		return site.name+"  已损毁\n从高处坠落，无法使用"
	return site.name+"  [E] 交易"

func use(d,cell:Vector2i)->bool:
	if d.fauna.boss_active or d.hp<=0 or d.recovering:return false
	var site:Dictionary
	if cell==d.NONE:
		for booth in sites:
			if near(d,booth):
				site=booth
				break
		if site.is_empty():
			for booth in sites:
				if booth.get("broken",false) and active(d,booth) and d.actor.distance_squared_to(d.center_of(center(booth)))<=44*44:
					d.hint(booth.name+"已损毁，无法使用",1.8)
					return true
	else:
		site=find_any(d,cell)
		if not site.is_empty() and site.get("broken",false):
			d.hint(site.name+"已损毁，无法使用",1.8)
			return true
		if not site.is_empty() and site.get("falling",false):
			return true
		if not site.is_empty() and not near(d,site):
			d.hint("再靠近一点")
			return true
	if site.is_empty():return false
	current=site
	d.show_card("shop")
	return true

func near(d,site:Dictionary)->bool:
	var p:Vector2=d.center_of(center(site))
	return d.actor.distance_squared_to(p)<=44*44 and usable(d,site) and d.rope.clear(d.actor,p,Vector2.ONE*.45)


var _art:=preload("res://game/art/shop_art.gd").new()
const _CAST:=preload("res://game/art/cast.gd")
const _SOFT_GLOW:Texture2D=preload("res://game/art/v23/vfx/soft_glow.png")

func paint(c:CanvasItem,d,cam:Vector2,t:float)->void:
	for site in sites:
		var cell:=center(site)
		var drop_px:=float(site.get("fy",0.0))
		var foot:Vector2=(d.center_of(cell)+Vector2(0,10+drop_px)-cam).round()
		if not Rect2(-40,-24,560,360).has_point(foot) or not active(d,site):continue
		var scale:=.29 if site.kind in VEND else .34
		var broken:bool=site.get("broken",false)
		var broken_t:float=float(site.get("crash_t",1.2)) if broken else -1.0
		if site.get("falling",false) and Game.settings.motion:
			foot.x+=roundf(sin(t*45.0)*1.2)
		if not broken:
			var hue:Color=_art.PAINT[site.kind]
			var aura_r:=34.0
			c.draw_texture_rect(_SOFT_GLOW,Rect2(foot-Vector2(aura_r,22.0+aura_r),Vector2(aura_r*2.0,aura_r*2.0)),false,Color(hue,0.18))
		_art.draw(c,foot,site.kind,t if Game.settings.motion else 0.0,scale,broken_t)
		if not broken and not site.get("falling",false):
			var bob:=sin(t*2.4)*1.6 if Game.settings.motion else 0.0
			var coin:=foot-Vector2(0.0,roundf(154.0*scale)+9.0+bob)
			var glow_r:=10.5+(1.0*sin(t*2.4) if Game.settings.motion else 0.0)
			c.draw_texture_rect(_SOFT_GLOW,Rect2(coin-Vector2(glow_r,glow_r),Vector2(glow_r*2.0,glow_r*2.0)),false,Color("ffd86b",0.32))
			_CAST.item(c,coin,"coin",1.04)
