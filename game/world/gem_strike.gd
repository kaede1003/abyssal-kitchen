extends RefCounted
## Resolve one signature from a *confirmed* damaging volley, never from
## trigger pulls. Gem damage goes through the same shields and body segments
## but has no path back into attack(). A crit is never multiplied again.
const G=preload("res://game/world/gems.gd")
const Flare=preload("res://game/art/gem_flare.gd")

static func _eligible(hit:Dictionary,id:String,serial:int,d,melee:bool)->bool:
	var distance:float=hit.flash.distance_to(d.actor)
	match id:
		"ember":return distance<=60
		"frost":return distance>=(20 if melee else 80)
		"storm":return serial%2==0
		"vine":return d.hp>0 and d.hp<.65*d.hp_max
		"echo":return serial%3==0
		"rift":return hit.before<.45*hit.m.total
	return false

static func _proc(f,m:Dictionary,p:Vector2,damage:int,contact_origin:=Vector2.INF)->int:
	if m.hp<=0:return 0
	var old:int=m.hp
	f._damage(m,maxi(1,damage),false,false,false,p,contact_origin)
	if m.hp<=0:f.rhythm.defeat(f.dive,m,p)
	return old-int(m.hp)

static func resolve(f,gun:Dictionary,confirmed:Array)->void:
	var pair:Array=gun.get("gems",[])
	if pair.is_empty() or confirmed.is_empty():return
	var d=f.dive
	var serial:=int(Game.s.gems.hits.get(gun.id,0))+1
	Game.s.gems.hits[gun.id]=serial%6
	var origin:Dictionary={}
	for hit in confirmed:
		if _eligible(hit,pair.front(),serial,d,not gun.ranged):
			origin=hit
			break
	if origin.is_empty():return
	var id:String=pair.back()
	var scale:float=G.factor(pair)*origin.power
	var source:Vector2=origin.at
	var axis:Vector2=d.actor.direction_to(source)
	if axis.is_zero_approx():axis=Vector2.RIGHT
	var mob:Dictionary=origin.m
	var old_hp:float=d.hp
	var loss:=_proc(f,mob,source,roundi(scale*G.BONUS[id]),origin.get("contact_origin",Vector2.INF))
	var touched:=[mob]
	var rays:=PackedVector2Array()
	match id:
		"vine":
			if d.siphon_timer<=0 and d.hp>0 and d.hp<d.hp_max:
				d.hp=minf(d.hp_max,d.hp+maxf(2,gun.heal))
				d.siphon_timer=1.35
				d.hud.float_text(d.actor+Vector2.UP*13,"+%d"%ceili(d.hp-old_hp),G.TINT.vine)
				rays.append_array([origin.flash,d.actor])
		"frost":
			# The committed attack still resolves; this delays the next wind-up.
			if mob.hp>0 and mob.kind!="boss" and not mob.elite:
				mob.cool=maxf(mob.cool,minf(2.0,mob.cool+.20))
		"ember","storm","rift":
			var anchor:=source
			var rates:Array={"ember":[.32,.32],"storm":[.45,.27],"rift":[.75]}[id]
			for rate in rates:
				var next:Dictionary={}
				var best:=INF
				for other in f.mobs:
					if other in touched or other.hp<=0 or other.kind=="boss":continue
					if f.boss_active and not other.has("familiar"):continue
					var target:Vector2=other.p
					var delta:=target-anchor
					var gap:=delta.length()
					if gap>best or gap>float({"ember":40,"storm":72,"rift":80}[id]):continue
					if id=="rift" and (delta.dot(axis)<=0 or absf(delta.cross(axis))>8):continue
					if not f._target_visible(other,target,anchor):continue
					next=other
					best=gap
				if next.is_empty():break
				var at:Vector2=next.p
				var extra:=_proc(f,next,at,roundi(scale*rate))
				touched.append(next)
				if extra>0:
					loss+=extra
					rays.append_array([anchor,at])
					if id=="storm":anchor=at
	if d.has_method("gem_event"):d.gem_event(pair,loss,touched.size(),d.hp-old_hp)
	var tone:Color=G.TINT[id]
	if d.view.has_method("crystal"):
		d.view.crystal(id,pair.front(),origin.flash,axis,rays)
	d.view.burst(origin.flash,tone,6,36)
	if id=="ember":d.view.quake(1.3)

static func draw(c:CanvasItem,cam:Vector2,e:Dictionary)->void:
	Flare.new().paint(c,cam,e)
