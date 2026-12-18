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
static var _mist:GradientTexture2D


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
				d.view.burst(tip,MaterialArt.Cool if s.ice else MaterialArt.Violet,3,42)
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
	var count:=clampi(ceili(volume*17.0),6,20) if splash else (5 if kind=="sand" else 12)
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



func _cloud(c:CanvasItem,at:Vector2,r:float,col:Color)->void:
	if not _mist:
		_mist=GradientTexture2D.new()
		var g:=Gradient.new()
		g.offsets=PackedFloat32Array([0,.35,.72,1])
		g.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.78),Color(1,1,1,.18),Color(1,1,1,0)])
		_mist.gradient=g
		_mist.fill=GradientTexture2D.FILL_RADIAL
		_mist.fill_from=Vector2(.5,.5)
		_mist.fill_to=Vector2(1,.5)
		_mist.width=28
		_mist.height=28
	var radius:=Vector2(r,r*.8)
	c.draw_texture_rect(_mist,Rect2(at-radius,radius*2),false,col)


func paint(c:CanvasItem,d,cam:Vector2)->void:
	for f in clouds:
		var at:Vector2=(f.p-cam).round()
		var fade:float=1.0-float(f.age)/f.life
		var col:Color=f.color
		if f.cloud:
			var r:float=maxf(1,f.size*(1.8-fade*.97))
			_cloud(c,at,r,Color(col,.26*fade))
		else:
			var dir:Vector2=f.v.normalized()
			c.draw_line(at,at-dir*(4 if f.splash else 2),Color(col,fade),1.0)
			c.draw_rect(Rect2(at,Vector2(1,.75)),Color(col.lightened(.4),fade))
	for s in d.cave._world.get("splinters",[]):
		var pos:Vector2=(Vector2(s.x,s.y)-cam).snapped(Vector2(.5,.5))
		if not Rect2(-16,-16,512,302).has_point(pos):continue
		var tint:Color=MaterialArt.Cool if s.ice else MaterialArt.Violet
		var blade:int=3 if s.vx==0 else 2
		var angle:=3-roundi(s.vx*.085)
		if Game.settings.motion:
			var trail:=Vector2(s.vx,s.vy)*.045
			c.draw_line(pos,pos-trail,Color(tint,.45),.8)
			_cloud(c,pos+Vector2(0,s.size*.4),8,Color(tint,.21))
		MaterialArt.crystal(c,pos,blade,s.size,s.ice,angle,true)
		var glint:=pos+Vector2(-1,s.size*(.38+.18*sin(s.age*39.0)))
		c.draw_line(glint-Vector2(1,0),glint+Vector2(1,0),Color("ffffffcf"),.5)
	if buried>0.0:_bury(c,d.cave,cam,d.actor,false)
	for m in d.fauna.mobs:
		if m.has("sand_air") and Rect2(cam,Vector2(480,270)).has_point(m.p):
			_bury(c,d.cave,cam,m.p,true)


func _bury(c:CanvasItem,mine,cam:Vector2,actor:Vector2,small:bool)->void:
	# Cut the visible sand from exactly the same world-space texture that
	# lies behind the character. Limit occlusion to settled, occupied sand.
	if not MaterialArt._dust:return
	var radius:=9 if small else 11
	var half:=7 if small else 9
	var feet:=floori(actor.y+half)
	for x in range(floori(actor.x)-radius,floori(actor.x)+radius+1):
		var u:=absf(actor.x-x)/radius
		var opacity:=1-smoothstep(.56,1.0,u)
		if opacity<.01:continue
		var h:=absi(hash(Vector2i(x,feet)))
		var crest:=roundi(actor.y+.9+u*u*2.7+sin(x*.53)*.66+.3*(h%3))
		var column:=floori(x/20.0)
		for row in range(floori(crest/20.0),floori(feet/20.0)+1):
			if mine.tile(column,row)!="sand" or not mine.physics.placed.has(row*mine.width+mine.half_width+column):continue
			var top:=maxi(crest,row*20)
			var depth:=mini(feet+1,(row+1)*20)-top
			var at:=Vector2(x,top)-cam
			var uv:=Vector2(posmod(x,100)*2,posmod(top,60)*2)
			var volume:=Vector2(1,depth)
			var shade:=Color(.82,.78,.8,opacity)
			c.draw_texture_rect_region(MaterialArt._dust,Rect2(at,volume),Rect2(uv+Vector2(.015625,.015625),volume*2),shade)
			if top!=crest:continue
			c.draw_rect(Rect2(at,Vector2(1,.5)),Color(Color("f6b874"),opacity*.79))
			c.draw_rect(Rect2(at+Vector2(0,.5),Vector2(1,.5)),Color(Color("ca7c45"),opacity*.8))
			if h%3==0:c.draw_rect(Rect2(at+Vector2(0,1.5),Vector2(.5,.5)),Color(Color("ffce90"),opacity*.77))
