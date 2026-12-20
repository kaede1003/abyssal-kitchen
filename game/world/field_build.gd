extends RefCounted
const Parts=preload("res://game/core/field_builds.gd")
const Cast=preload("res://game/art/cast.gd")
const CELLS:=3
const RECOVER:=.85
var main:=""
var aux:=""
var cells:=CELLS
var cooldown:=0.0
var dash:=0.0
var heading:=1
var shield:=0.0
var _wave:=0.0
var _flash:=0.0
var _cast:=Vector2.ZERO

func setup(_d,saved:Dictionary)->void:
	main=Parts.selected(Game.s,"primary")
	aux=Parts.selected(Game.s,"aux")
	cells=clampi(saved.get("cells",CELLS),0,CELLS)
	cooldown=clampf(saved.get("cooldown",0),0,RECOVER)
	dash=clampf(saved.get("dash",0),0,.20) if main=="wing" else 0.0
	heading=-1 if saved.get("heading",1)<0 else 1
	shield=clampf(saved.get("shield",0),0,1) if aux=="shell" else 0.0


func active()->bool:
	return not main.is_empty()


func packed()->Dictionary:
	return {"cells":cells,"cooldown":cooldown,"dash":dash,"heading":heading,"shield":shield}


# Direct contact uses the same sight and collision checks as ordinary attacks.
# A live boss, armoured elite or buried target cannot be shoved out of combat.
func _crowd(d)->Array:
	var near:=[]
	var reach:=80.0 if main=="drum" else 60.0
	for m in d.fauna.mobs:
		if m.kind=="boss" or m.has("hunt") or m.elite or m.has("sand_air") or m.hp<=0:continue
		if d.actor.distance_squared_to(m.p)>reach*reach:continue
		if d.fauna._target_visible(m,m.p):near.append(m)
	return near


func _push(d,m:Dictionary,bind:bool)->void:
	var face:=Vector2.RIGHT.rotated(d.actor.angle_to_point(m.p))
	m.wake=true
	m.stun=maxf(m.stun,1.6 if bind else .46)
	m.state="stun"
	m.timer=0.0
	m.cool=maxf(m.cool,m.stun+.21)
	m.vel=Vector2.ZERO
	if m.kind=="mole":m.echo=0.0
	if main=="drum":
		# Displace in two-pixel steps. Never snap through a thin partition.
		for i in 9:
			var spot:Vector2=m.p+face*2.0
			if not d.fauna._free(spot):break
			m.p=spot
	if bind:
		d.view.ring(m.p,Parts.COLORS[3],16,.42)
		d.view.burst(m.p,Parts.COLORS[3],8,35)
	else:
		m.vel=face*68
		d.view.burst(m.p,Parts.COLORS[0],7,28)


func _boreable(d,p:Vector2i)->bool:
	if p.y<0 or p.y>=d.cave.depth or absi(p.x)>=d.cave.half_width:return false
	if d.field_kit and not d.field_kit.allows(d,p,true):return false
	var material:String=d.cave.tile(p.x,p.y)
	if material=="gate" or material=="bedrock" or material.begins_with("site_"):return false
	return not d.cave.solid(p.x,p.y) or d.cave.hardness(p.x,p.y)>0.0


func _wedge(d)->bool:
	var origin:Vector2i=d.tile_at(d.actor)
	var heading_cell:=Vector2i(d.facing,0)
	if d.drill_cell!=d.NONE:
		heading_cell=Vector2i(0,signi(roundi(d.aim.y))) if absf(d.aim.y)>absf(d.aim.x) else Vector2i(d.facing,0)
	var side:=Vector2i(-heading_cell.y,heading_cell.x)
	var cuts:Array[Vector2i]=[]
	for depth in range(1,4):
		var first:=origin+heading_cell*depth
		if not _boreable(d,first):break
		if d.cave.solid(first.x,first.y):cuts.append(first)
		for sign_x in [-1,1]:
			for n in range(1,depth):
				var cell:Vector2i=first+side*n*sign_x
				if not _boreable(d,cell):break
				if d.cave.solid(cell.x,cell.y):cuts.append(cell)
	if cuts.is_empty():return false
	for cell in cuts:d._excavate(cell,true)
	d.rope.polish()
	d.drill_cell=d.NONE
	d.drill_part=0.0
	d.view.quake(2.0)
	# Trace the actual outermost broken row. A blocked ray never appears
	# to keep tunnelling beyond a sealed tile.
	var end:Vector2i=cuts.back()-origin
	var row:=heading_cell.x*end.x+heading_cell.y*end.y
	for cell in cuts:
		if heading_cell.x*(cell.x-origin.x)+heading_cell.y*(cell.y-origin.y)==row:
			d.view.beam(d.actor,d.center_of(cell),Parts.COLORS[1],1.45,.17)
	return true


func use(d)->bool:
	if not active() or d.recovering or d.finished or not d.card.is_empty() or d.hp<=0:return false
	if cells==0:
		d.hint("遗物已耗尽  ·  回船充能",1.4)
		return false
	if cooldown>0 or d._braked:return false
	var pulse:=(main=="drum")
	var nearby:=_crowd(d) if (pulse or aux=="lock") else []
	match main:
		"drum":
			if nearby.is_empty():
				d.hint("声浪范围内没有可击退的目标",1.4)
				return false
			_wave=.36
			_cast=d.actor
			d.view.ring(_cast,Parts.COLORS[0],80,.36)
			Sound.fx("seal")
		"wedge":
			if not _wedge(d):
				d.hint("楔尖前没有可凿岩层",1.4)
				return false
			Sound.fx("break")
		"wing":
			heading=d.facing
			var first:Vector2=d.actor+Vector2(heading*3,0)
			var bend:Vector2=d.rope.bends[-1]
			var overreach:bool=d.rope.length>=d.rope.max_length-.2 and bend.distance_to(first)>bend.distance_to(d.actor)
			if d.debris.buried>0 or not d.rope.fits(first) or overreach:
				d.hint("前方受阻",1.2)
				return false
			dash=.18
			d.vel.x=0
			Sound.fx("thruster")
		_:return false
	cells-=1
	cooldown=RECOVER
	for m in nearby:
		var bind:bool=aux=="lock" and d.actor.distance_squared_to(m.p)<=3600.0
		_push(d,m,bind)
	match aux:
		"shell":
			shield=1.0
			d.invincible=maxf(d.invincible,shield)
		"flare":
			# Does not refill magazines, alter reserves or bypass a reload.
			d.jet_fuel=d.JET_CAPACITY
			d.strike_cooldown=0.0
			d.view.ring(d.actor,Parts.COLORS[5],27,.31)
	_flash=.3
	d.view.burst(d.actor,Parts.COLORS[Parts.IDS.find(main)],12,44.0)
	return true


func tick(d,dt:float)->void:
	if not active():return
	cooldown=maxf(0.0,cooldown-dt)
	_wave=maxf(0.0,_wave-dt)
	_flash=maxf(0.0,_flash-dt)
	shield=maxf(0.0,shield-dt)
	if dash<=0:return
	if d.recovering or d._braked or d.climbing or d.debris.buried>0:
		dash=0
		return
	var stride:=minf(dt,dash)*336.0
	dash=maxf(0.0,dash-dt)
	var left:=stride
	while left>0:
		var travel:=minf(left,2.0)
		var at:Vector2=d.actor
		# End the burst at the first contact. Continuing to push against
		# a taut rope can turn horizontal motion into a vertical swing.
		d.rope.taut=false
		if d.rope.move_axis(0,travel*heading) or d.rope.taut or d.actor.distance_squared_to(at)<.0001:
			dash=0
			break
		left-=travel
	if Game.settings.motion:d.view.burst(d.actor,Parts.COLORS[2],2,14)


func _satellite(d)->Vector2:
	# Follow the upper left shoulder, clear of the aim line and the tether.
	return d.actor+Vector2(-17, -17+(sin(d.elapsed*3.1)*1.55 if Game.settings.motion else 0.0))


func tip(d,p:Vector2)->String:
	if not active() or _satellite(d).distance_squared_to(p)>81:return ""
	var name:String=Parts.NAMES[Parts.IDS.find(main)]
	if not aux.is_empty():name+="  ·  "+Parts.NAMES[Parts.IDS.find(aux)]
	var status:="回船充能" if cells==0 else "剩余 %d 次"%cells
	return name+"    Z\n"+Parts.ACTIONS[Parts.IDS.find(main)]+"\n"+status


func click(d,p:Vector2)->bool:
	if not active() or _satellite(d).distance_squared_to(p)>81.0:return false
	use(d)
	return true


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not active():return
	var head:=Parts.IDS.find(main)
	var tone:Color=Parts.COLORS[head]
	var tint:Color=Parts.COLORS[Parts.IDS.find(aux)] if aux else tone
	var center:Vector2=d.actor-cam
	if _wave>0:
		var age:=1.0-_wave/.36
		for i in 3:
			var a:=TAU*i/3+age*.8
			c.draw_arc(_cast-cam,9+60*age,a,a+1.85,28,Color(tone,1-age),1.1,true)
	if dash>0:
		for n in [-1,0,1]:
			var tail:=center+Vector2(0,n*4)
			c.draw_line(tail,tail+Vector2((-26 if n==0 else -15)*heading,n*1.8),Color(tone,.76),1,true)
	if shield>0:
		for i in 6:
			var a:=TAU*i/6+(t*.65 if Game.settings.motion else 0.)
			c.draw_arc(center,17,a,a+.88,9,Color(tint,minf(.9,shield*4)),1.25,true)
	var sat:=_satellite(d)-cam
	var ink:=Color("091521")
	c.draw_circle(sat,7.5,ink,true,-1,true)
	c.draw_circle(sat,6.5,tone if not cooldown and cells>0 else Color("415065"),true,-1,true)
	c.draw_circle(sat,5,Color("122436"),true,-1,true)
	if _flash>0:c.draw_arc(sat,8+(.3-_flash)*21,0,TAU,24,Color(tone,_flash*3),1.1,true)
	if cooldown>0:c.draw_arc(sat,6.75,-PI*.5,-PI*.5+TAU*(1-cooldown/RECOVER),26,Color.WHITE,1,true)
	Cast.item(c,sat,["bell","drill","shuttle"][head],.88)
	c.draw_rect(Rect2(sat+Vector2(-6,6), Vector2(12,4)),ink)
	for j in CELLS:
		c.draw_rect(Rect2(sat+Vector2(-5+j*3.5,7),Vector2(3,2)),tint if cells>j else Color("475565"))
