extends RefCounted
## Persistent hazards are derived from settled cells or stored in the world.
## Dust and liquid droplets are visual-only, so reloading cannot hit twice.
const MaterialArt=preload("res://game/world/loose_strata.gd")
const TONES:={"water":"90edff","swamp":"c5e85d","lava":"ff983d","dense":"9eacbf","sand":"ffbd6c","icicle":"d4f5fc","spire":"b091f5"}
const SAND_DRAIN:=19.0
var buried:=0.0
var clouds:Array[Dictionary]=[]
var _rng:=RandomNumberGenerator.new()
var _warning:=0.0


func _init()->void:
	_rng.seed=71133


static func cover(cave,at:Vector2,half:Vector2)->Vector2i:
	var lo:=Vector2i(((at-half+Vector2(.01,.01))/20.0).floor())
	var hi:=Vector2i(((at+half-Vector2(.01,.01))/20.0).floor())
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			if cave.tile(x,y)=="sand" and cave.physics.placed.has(y*cave.width+cave.half_width+x):
				return Vector2i(x,y)
	return Vector2i(-999,-999)


func _breath(d,dt:float)->void:
	var covered:bool=cover(d.cave,d.actor,Vector2(5,9))!=d.NONE
	if covered:
		buried+=dt
		d.oxygen=maxf(0.0,d.oxygen-SAND_DRAIN*dt)
		if _warning<=0.0 and d.hud:
			d.hint("埋沙  ·  钻开身边的沙层",1.5)
			_warning=2.0
	else:
		buried=0.0
	_warning=maxf(0.0,_warning-dt)
	# Body and remaining air travel with each enemy's standard save record.
	for m in d.fauna.mobs.duplicate():
		if m.kind=="boss":continue
		if cover(d.cave,m.p,Vector2(6,7))==d.NONE:
			if m.has("sand_air"):
				m.erase("sand_air")
				m.state="idle"
			continue
		m.vel=Vector2.ZERO
		m.state="buried"
		m.sand_air=float(m.get("sand_air",2.0))-dt
		if m.sand_air<=0.0:
			m.sand_air=.6
			d.fauna._damage(m, maxi(4,ceili(m.total*.23)),false,true)


func tick(d,dt:float)->void:
	for j in range(clouds.size()-1,-1,-1):
		var f:=clouds[j]
		f.age+=dt
		if f.age>=f.life:
			clouds.remove_at(j)
			continue
		f.v.y+=f.gravity*dt
		f.p+=f.v*dt
		if f.cloud:
			f.v*=exp(-dt*2.3)
		elif d.cave.solid(floori(f.p.x/20),floori(f.p.y/20)):
			clouds.remove_at(j)
	var shards:Array=d.cave._world.get("splinters",[])
	if not shards.is_empty():_splinters(d,shards,dt)
	if d.cave.physics.placed.is_empty() and buried<=0.0 and not _had_sand:return
	_breath(d,dt)
	_had_sand=not d.cave.physics.placed.is_empty()


var _had_sand:=false


func _splinters(d,shards:Array,dt:float)->void:
	for j in range(shards.size()-1,-1,-1):
		var s:Dictionary=shards[j]
		s.age+=dt
		s.vy=minf(305,s.vy+467*dt)
		s.y+=s.vy*dt
		s.x+=s.vx*dt
		var tip:=Vector2(s.x,s.y+s.size)
		var cell:=Vector2i((tip/20).floor())
		var hit:bool=d.cave.solid(cell.x,cell.y) or s.age>3.0
		if not hit and s.vy>40:
			if absf(d.actor.x-tip.x)<=6 and absf(d.actor.y-tip.y)<=10:
				d.hurt(14 if s.ice else 17,d.actor,"冰锥坠落" if s.ice else "晶棱穿刺")
				hit=true
			else:
				for m in d.fauna.mobs:
					if m.kind!="boss" and m.p.distance_squared_to(tip)<72.0:
						d.fauna._damage(m,18 if s.ice else 23,false,true)
						hit=true
						break
		if hit:
			if tip.distance_squared_to(d.actor)<75000:
				d.view.burst(tip,MaterialArt.Cool if s.ice else MaterialArt.Violet,8,56)
				Sound.fx("hit")
			shards.remove_at(j)


func contact(d,cell:Vector2i,kind:String,p:Vector2,speed:float)->void:
	if kind=="sand":return
	d.fauna.rock_hit(cell,kind,speed)
	if absf(d.actor.x-p.x)>=14.8 or absf(d.actor.y-p.y)>=16.5:return
	var sharp:=kind in ["icicle","spire"]
	d.hurt(18 if sharp else (15 if kind=="dense" else 6),d.actor,"冰晶坠落" if sharp else "坠岩挤压")
	if not sharp:
		d.vel.y=minf(d.vel.y,-72.0)
		d.fall_distance=0.0


func settle(d)->void:
	# If a persistent keystone occupies the suit, lift it onto that stone
	# before asking the normal cable solver to repair the bends. Do not
	# push through an intact ceiling or move the pilot out of loose sand.
	if d.rope.fits(d.actor):return
	if cover(d.cave,d.actor,Vector2(5,9))!=d.NONE:return
	var cell:Vector2i=d.tile_at(d.actor)
	for delta in range(0,7):
		var y:=cell.y-delta
		var probe:=Vector2(d.actor.x,y*20-9)
		if d.rope.fits(probe) and d.rope.anchor.distance_to(probe)<=d.rope.max_length:
			d.rope.center=probe
			d.rope.polish()
			d.vel=Vector2.ZERO
			d.fall_distance=0.0
			return
		if d.cave.tile(cell.x,y-1) not in ["obsidian","dense","air","water","swamp","lava"]:return


func plume(origin:Vector2,kind:String,splash:=false,volume:=1.0)->void:
	var tint:=Color(TONES.get(kind,"bca48b"))
	var count:=clampi(ceili(volume*17.0),6,20) if splash else 12
	for k in count:
		if clouds.size()>=200:clouds.pop_front()
		var side:float=-1.0 if k%2==1 else 1.0
		var mote:=splash or k%4==0
		var scale:=clampf(volume,.25,1.0)
		var vx:=side*_rng.randf_range(12,86)
		var vy:float=-_rng.randf_range(76,163)*sqrt(scale) if splash else -_rng.randf_range(25,61)
		clouds.append({"p":origin+Vector2(side*_rng.randf_range(1,8),-1),
			"v":Vector2(vx,vy),"age":0.0,"life":_rng.randf_range(.4,.86),
			"color":tint.lerp(Color("fff6c4"),_rng.randf_range(.01,.31)),
			"size":_rng.randf_range(3.4,8.5),"gravity":334.0 if mote else 4.0,
			"cloud":not mote,"splash":splash})


func paint(c:CanvasItem,d,cam:Vector2)->void:
	for f in clouds:
		var at:Vector2=(f.p-cam).round()
		var fade:float=1.0-float(f.age)/f.life
		var col:Color=f.color
		if f.cloud:
			var r:=maxi(1,roundi(f.size*(1.3-fade*.76)))
			for j in range(-r,r+1,2):
				var span:=roundi(sqrt(r*r-j*j))
				c.draw_rect(Rect2(at+Vector2(-span,j),Vector2(2*span,2)),Color(col,.35*fade))
		else:
			var dir:Vector2=f.v.normalized()
			c.draw_line(at,at-dir*(5 if f.splash else 2),Color(col,fade),1.6)
			c.draw_rect(Rect2(at,Vector2(2,2)),Color(col.lightened(.4),fade))
	for s in d.cave._world.get("splinters",[]):
		var pos:Vector2=(Vector2(s.x,s.y)-cam).round()
		if Rect2(-16,-16,512,302).has_point(pos):
			MaterialArt.crystal(c,pos,2,s.size,MaterialArt.Cool if s.ice else MaterialArt.Violet,0)
	if buried>0.0:_mound(c,d.actor-cam)
	for m in d.fauna.mobs:
		if m.has("sand_air") and Rect2(cam,Vector2(480,270)).has_point(m.p):
			_mound(c,m.p-cam)


func _mound(c:CanvasItem,at:Vector2)->void:
	for j in range(8):
		var w:=4+j
		c.draw_rect(Rect2(at.round()+Vector2(-w,-5+j*2),Vector2(2*w,2)),MaterialArt.Sand.lerp(MaterialArt.Shadow,j*.09))
		c.draw_rect(Rect2(at.round()+Vector2(-w+1,-5+j*2),Vector2(2,1)),Color("ffeead"))
