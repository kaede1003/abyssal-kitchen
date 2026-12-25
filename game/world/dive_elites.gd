extends RefCounted
## Three daily encounters in the continuous world. The seeded locations
## also drive the map. The combatant and its hit memory save like any mob.
const Art=preload("res://game/world/warden_stage.gd")
const HOMES := {
	26: [Vector2i(-36,64),"crab","镜钳岩蟹","7be3fc",151],
	58: [Vector2i(52,152),"mole","逐金鼹王","ffc765",197],
	92: [Vector2i(-72,248),"golem","焚脉傀儡","ff7a47",258]
}
const Anchor=preload("res://game/world/elite_anchor.gd")
const Forms=preload("res://game/world/elite_forms.gd")
const Salvo=preload("res://game/world/planet_salvo.gd")
const Hunt=preload("res://game/world/district_hunters.gd")
const SKILLS:=["breaker","spurs","kiln","fork"]+Salvo.SKILLS+Hunt.SKILLS+Forms.PATTERNS
const HONEY:=Color("ffce61")
const INK:=Color("181427")
const WHITE:=Color("fff1c4")
const WARNING:=Color("fa654b")


static func cleared(world:Dictionary,depth:int)->bool:
	if depth<=0:return false
	var victories:Dictionary=world.get("elites",{})
	var key:=str(depth)
	if victories.get(key) is bool:
		# Migrate a one-off trophy in a pre-daily save without awarding twice.
		victories[key]=int(Game.s.day) if victories[key] else 0
	return int(victories.get(key,0))==int(Game.s.day)


static func populate(f)->void:
	var world:Dictionary=Game.s.world
	if not world.has("continent") or f.dive.cave.depth<100:return
	if not world.has("elites"):world.elites={}
	if not world.has("elite_hp"):world.elite_hp={}
	for depth in HOMES:
		if cleared(world,depth):continue
		var present:=false
		for m in f.mobs:
			if int(m.get("elite",0))==depth:
				present=true
				break
		if present:continue
		var at:Vector2i=f.dive.cave.mainland.elites[HOMES.keys().find(depth)]
		# On later visits a fallen pillar can occupy the marked point.
		# Keep its arena, move to the nearest breathable opening.
		if f.dive.cave.solid(at.x,at.y):
			at=f.dive.tile_at(f.dive._nearest_gap(at,Vector2(8,8)))
		if not _is_clear(f,at):
			at=_relocate(f,at)
		spawn(f,depth,at)


static func _is_clear(f,cell:Vector2i)->bool:
	if Vector2(cell).distance_to(Vector2(f.dive.cave.vault))<14.0:
		return false
	for m in f.mobs:
		if int(m.get("elite",0))>0 or bool(m.get("midboss",false)) or str(m.get("kind","")) in ["tortoise","jelly","chronomoth","arachnid"]:
			var mc:Vector2i=f.dive.tile_at(m.p)
			if Vector2(cell).distance_to(Vector2(mc))<14.0:
				return false
	return true


static func _relocate(f,origin:Vector2i)->Vector2i:
	var cave=f.dive.cave
	for r in range(14,34,2):
		for k in range(16):
			var ang:=float(k)*TAU/16.0
			var cx:=clampi(origin.x+roundi(cos(ang)*r),-cave.half_width+6,cave.half_width-6)
			var cy:=clampi(origin.y+roundi(sin(ang)*r),6,cave.depth-8)
			var c:=Vector2i(cx,cy)
			if not cave.solid(c.x,c.y) and _is_clear(f,c):
				return c
	return origin


static func spawn(f,depth:int,at:Vector2i)->Dictionary:
	var world:Dictionary=Game.s.world
	var data:Array=HOMES[depth]
	var m:Dictionary=f.add(data[1],at)
	m.elite=depth
	m.rematch=int(world.get("elites",{}).get(str(depth),0))>0
	var strain:=clampf(depth/100.0,0,1) if f.dive.cave.continental else 0.0
	m.total=roundi(data[4]*f._difficulty*(1.0+strain*.39))
	m.hp=clampi(int(world.get("elite_hp",{}).get(str(depth),m.total)),1,m.total)
	m.cool=0.50
	m.damage_scale*=1.26+strain*.18
	m.speed_scale*=1.08
	m.tier=maxi(2,m.tier)
	return m


static func reward(m:Dictionary)->void:
	var world:Dictionary=Game.s.world
	var depth:=int(m.elite)
	if depth<=0 or not HOMES.has(depth) or cleared(world,depth):return
	if not world.has("elites"):world.elites={}
	world.elites[str(depth)]=int(Game.s.day)
	if world.has("elite_hp"):world.elite_hp.erase(str(depth))
	Game.elite_loot(depth)


static func hit(m:Dictionary)->void:
	if m.elite<=0 or m.hp<=0:return
	var world:Dictionary=Game.s.world
	if not world.has("elite_hp"):world.elite_hp={}
	world.elite_hp[str(m.elite)]=int(m.hp)


static func disperse(f,m:Dictionary)->void:
	Hunt.disperse(f,m)


static func prepare(f,m:Dictionary)->bool:
	if Hunt.prepare(f,m) or Salvo.prepare(f,m) or Forms.prepare(f,m):return true
	var veteran:bool=m.kind=="golem" and m.tier>=3 and not m.cracked
	if m.elite==0 and not veteran:return false
	var style:="fork"
	match m.kind:
		"crab":
			if m.round%2==1 and m.p.distance_to(f.dive.actor)<63:
				m.round+=1
				return false
			style="breaker"
		"mole":
			if m.round%2==1 and m.p.distance_to(f.dive.actor)<52:
				m.round+=1
				return false
			style="spurs"
		"golem":
			if m.round%2==1:
				m.round+=1
				return false
			style="kiln" if m.elite else "fork"
		_:return false
	m.round+=1
	m.pattern=style
	m.cast_x=m.p.x
	m.cast_y=m.p.y
	m.target=f.dive.actor
	m.duration=clampf(1.18/m.attack_speed,0.76,1.45)
	m.timer=m.duration
	m.vel=Vector2.ZERO
	Sound.fx("charge",clampf((m.p.x-f.dive.actor.x)/199.0,-1,1))
	return true


static func lanes(f,m:Dictionary)->Array:
	if m.pattern in Forms.PATTERNS:return Forms.lanes(f,m)
	if m.pattern in Hunt.SKILLS:return Hunt.lanes(f,m)
	if m.pattern in Salvo.SKILLS:return Salvo.lanes(f,m)
	var origin:=Vector2(m.cast_x,m.cast_y)
	var result:=[]
	var aim:Vector2=origin.direction_to(m.target)
	if aim.is_zero_approx(): aim=Vector2(m.facing,0)
	match m.pattern:
		"breaker":
			for sign_x in [-1,1]:
				var a:=origin-Vector2(0,5)
				result.append([a,f._trace(a,Vector2(sign_x,0),112),17.0])
		"spurs":
			for i in [-1,0,1]:
				var point:Vector2=m.target+Vector2(i*39,0)
				var bottom:Vector2=f._trace(point,Vector2.DOWN,34)
				var a:=bottom-Vector2(0,3)
				result.append([a,f._trace(a,Vector2.UP,57),10.0])
		"kiln","fork":
			var spread:=0.42 if m.pattern=="kiln" else 0.33
			for i in [-1,0,1]:
				var ray:=aim.rotated(i*spread)
				result.append([origin,f._trace(origin,ray,149),8.0])
	return result


static func strike(f,m:Dictionary)->void:
	if m.pattern in Hunt.SKILLS:
		Hunt.fire(f,m)
		return
	if m.pattern in Salvo.SKILLS:
		Salvo.strike(f,m)
		return
	m.state="strike"
	m.duration=0.38
	m.timer=m.duration
	var d=f.dive
	var contact:=false
	for line in lanes(f,m):
		var a:Vector2=line[0]
		var b:Vector2=line[1]
		var p:=a if a.is_equal_approx(b) else Geometry2D.get_closest_point_to_segment(d.actor,a,b)
		if p.distance_to(d.actor)<=line[2] and f._visible(p,d.actor):contact=true
		d.view.burst(b,WARNING,10,63)
		if m.pattern in ["kiln","fork","pincer","press"]:d.view.beam(a,b,HONEY,2,0.24)
	Forms.counter(f,m,contact)
	if contact and f._visible(m.p,d.actor):
		var name:String=HOMES[m.elite][2] if m.elite else f.STATS[m.kind][0]
		d.hurt(roundf(f.STATS[m.kind][2]*m.damage_scale*f._difficulty),m.p,"遭遇"+name)
	d.view.quake(2.45 if m.elite else 1.2)
	Sound.fx("blast")


static func warning(f,c:CanvasItem,m:Dictionary,t:float)->void:
	if m.state!="strike":return
	if m.pattern in Hunt.SKILLS:
		Hunt.warning(f,c,m,t)
		return
	if m.pattern in Salvo.SKILLS:
		Salvo.paint(f,c,m,t)
		return
	var cam:Vector2=f.dive.view.cam
	var u:=clampf(1.0-m.timer/maxf(0.01,m.duration),0,1)
	var tint:=Color(HOMES[m.elite][3]) if m.elite else HONEY
	for line in lanes(f,m):
		var a:Vector2=line[0]-cam
		var b:Vector2=line[1]-cam
		var width:float=line[2]
		if a.distance_to(b)<0.5:continue
		var fade:=1.0-u
		Art.draw_seg(c,a,b,Art.MECH_DIR+"s3_beam_seg.png",width*2.2,Color(tint,0.52*fade))
		Art.draw_seg(c,a,b,Art.MECH_DIR+"s3_beam_seg.png",maxf(6.0,width*0.75),Color(WHITE,0.88*fade))
		Art.draw_sprite(c,Art.VFX_DIR+"vfx_impact_starburst.png",a,Vector2.ONE*(width*2.2*fade+8.0),t*6.0,Color(tint,fade))
		Art.draw_sprite(c,Art.VFX_DIR+"vfx_impact_starburst.png",b,Vector2.ONE*(width*2.4*fade+10.0),-t*6.0,Color(WHITE,fade))


static func crest(c:CanvasItem, p:Vector2, t:float, m:Dictionary)->void:
	Anchor.draw(c,p,m)
	Forms.crest(c,p,t,m)
	var head_lift := 56.0 if m.kind == "crab" else (62.0 if m.kind == "mole" else 64.0)
	var at:=p-Vector2(0,head_lift)
	var tone:=Color(HOMES[m.elite][3])
	var top:=at+Vector2(0,-9+1.1*sin(t*3))
	Art.halo(c,top,14,tone,0.42)
	Art.draw_sprite(c,Art.VFX_DIR+"vfx_elite_crown.png",top,Vector2(21.0,14.0),0.0,Color.WHITE.lerp(tone,0.18))
