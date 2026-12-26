extends RefCounted
## Each looted reliquary can be relit on site. A short sequence of four
## hand-authored mechanics, driven by biome, ruin culture and local geology.
## Each round has two fronts, heat cycles, and a distinct physical objective.
const Outfit=preload("res://game/core/outfit.gd")
const Dial=preload("res://game/world/dive_instruments.gd")
const Cinders=preload("res://game/art/cast.gd")
const Stage=preload("res://game/world/warden_stage.gd")
const UI=preload("res://game/ui/ui.gd")
const NAMES:=["铁雨","鸣雷","引火","护种","回潮","结霜","飞烬","熔脉"]
const HINTS:=["离开落石区","躲开十字雷","接住绿色火种","守在绿圈内","跃过潮线","移动破冰","金光合拢时出击","避开环形火带"]
const TONES:=["ffad72","8ee7ff","ffcf60","68f7ad","83defd","c6edff","ff9954","fa7053"]
const FOES:=["bat","slime","crab","mole","golem"]
# Order favours the local food chain. The second sequence is an alternate
# counter-route, so knowing one chamber never solves its opposite bank.
const SCORE:=[
	[2,3,0,4,5,7],[0,4,2,6,7,1],[7,0,6,2,4,3],[3,2,1,0,7,4],
	[4,0,5,3,2,1],[4,3,1,5,2,6],[2,5,3,6,1,0],[5,1,0,4,7,6],
	[4,6,3,2,0,1],[1,5,6,7,3,0],[3,7,5,1,2,4],[3,4,0,7,6,1],
	[1,0,6,3,5,7],[6,1,0,2,3,5],[7,6,0,4,2,1],[1,7,4,6,5,3]]
const DROPS:=["cap","stone","spice","cap","eel","meat","spice","crystal","eel","crystal","cap","spice","chip","relic","ore","chip"]
const ROUNDS:=4
const CYCLE:=12.0
const RANGE:=168.0
const SAFE:=Color("80ffce")
const HEAT:=Color("ff785a")
var task:Dictionary={}
var rooms:Dictionary={}
var center:=Vector2.ZERO
var phase:=0
var rule:=0
var chart:Array=[]
var current:Dictionary={}
var home:=Vector2i.ZERO

static func plan(seed_id:int,district:int,number:int,region:int)->Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(seed_id,district,number))
	var row:Array=SCORE[(number-1)/2]
	var spare:Array=row.duplicate()
	var local:int=SCORE[clampi(region,1,16)-1][0]
	var notes:=[]
	for i in ROUNDS:
		var k:int=local if i==1 and local in spare else spare[rng.randi_range(0,spare.size()-1)]
		spare.erase(k)
		# Ground predators approach from the nearest available floor.
		var a:=rng.randi_range(0,4)
		var b:=posmod(a+1+rng.randi_range(0,3),5)
		notes.append([k,a,b,(-1 if rng.randi_range(0,1)==1 else 1),rng.randi_range(0,4)])
	return notes


static func score(world:Dictionary)->int:
	var total:=0
	for steps in world.get("hearths",{}).values():
		if int(steps)>=ROUNDS:total+=1
	return total


func setup(d,save:Dictionary)->void:
	if not Game.s.world.has("atlas"):return
	for room in d.cave.sites.rooms:rooms[room.id]=room
	if not save.is_empty() and rooms.has(save.get("id","")):
		_bind_room(d,rooms[save.id])
		if phase<ROUNDS:task=save


func _bind_room(d,room:Dictionary)->void:
	current=room
	home=room.chest
	center=d.center_of(home)
	var w:Dictionary=Game.s.world
	chart=plan(d.cave.seed_id,w.get("district",0),int(room.id.substr(1)),w.get("theme",1))
	phase=w.get("hearths",{}).get(room.id,0)
	if phase<ROUNDS:rule=chart[phase][0]


func _near(d,p:Vector2,range_px:float)->Dictionary:
	for room in rooms.values():
		if not room.state.looted:continue
		var origin:Vector2=d.center_of(room.chest)
		var index:int=room.chest.x+d.cave.half_width+room.chest.y*d.cave.width
		if index<0 or index>=d.sight.visible.size() or not d.sight.visible[index]:continue
		var button:=origin-Vector2(0,19)
		if (origin.distance_squared_to(p)<=range_px*range_px or button.distance_squared_to(p)<=196) and d.surveyed(room.chest):return room
	return {}


func tip(d,p:Vector2)->String:
	var room:=_near(d,p,17)
	if room.is_empty():return ""
	var rank:=int(Game.s.world.get("hearths",{}).get(room.id,0))
	if rank>=ROUNDS:return room.title+" · 炉火重燃"
	if not task.is_empty():
		if task.id!=room.id:return "已有炉心点火中"
		return NAMES[rule]+" · "+HINTS[rule]+"\n击退两波敌人，守住炉心。完成一轮即保存。"
	return room.title+" · 遗灶\n靠近点击或按 Y 复燃。守住炉心并完成四轮考验。"


func light(d,p:=Vector2.INF)->bool:
	if rooms.is_empty() or d.recovering:return false
	var room:=_near(d,p if p.is_finite() else d.actor,17.0 if p.is_finite() else 45.0)
	if room.is_empty():return false
	if not task.is_empty() or d.fauna.boss_active or d.fauna.hunting():return false
	var target:Vector2=d.center_of(room.chest)
	if d.actor.distance_to(target)>46 or not d.fauna._visible(d.actor,target):return false
	_bind_room(d,room)
	if phase>=ROUNDS:return false
	_start(d)
	return true


func _start(d)->void:
	rule=chart[phase][0]
	task={"id":current.id,"t":0.0,"waves":0,"hits":0,"charge":0.0,"pulses":0,
		"warn":1.36,"mark_x":d.actor.x,"mark_y":d.actor.y,"angle":0.0,
		"last_x":d.actor.x,"last_y":d.actor.y,"moved":0.0,"armed":false,"spawn":.6}
	d.view.ring(center,SAFE,37,.5)
	Sound.fx("seal")
	d.hint(NAMES[rule]+"  ·  "+HINTS[rule],1.7)


func _clear(d)->void:
	for m in d.fauna.mobs.duplicate():
		if m.has("hearth"):
			d.view.burst(m.p,Color("84cec9"),7,27)
			d.fauna.mobs.erase(m)
	task={}


func _next(d)->void:
	_clear(d)
	var w:Dictionary=Game.s.world
	if not w.has("hearths"):w.hearths={}
	phase+=1
	w.hearths[current.id]=phase
	d.oxygen=minf(d.air_max,d.oxygen+12.0)
	d.view.burst(center,SAFE,22,52)
	if phase<ROUNDS:
		_start(d)
		return
	var k:=(int(current.id.substr(1))-1)/2
	var prize:String=DROPS[k]
	d.award(prize,2,center)
	d.award("relic" if k>=8 else "chip",1,center)
	d.issue_ammo("chest",center)
	d.view.ring(center,Color("ffe287"),90,.66)
	Game.inc("hearths")
	if preload("res://game/core/shore_suppers.gd").nourish(d,w):
		d.view.ring(d.actor,SAFE,26,.45)
		d.view.burst(d.actor,Color("86ffd4"),12,42)
		if is_instance_valid(d.hud):d.hud.float_text(d.actor+Vector2(0,-18),"+6 生命  +24s 氧",SAFE)
		d.hint("饭盒补给  ·  生命与氧气恢复",3)
	else:
		d.hint("余火相传  ·  "+current.title,3)
	Sound.fx("win")


func _foe(d,k:int,side:int)->bool:
	var fallback:=Vector2i(-999,-999)
	var wet:=Vector2i(-999,-999)
	var at:Vector2i=d.tile_at(d.actor)
	for sign_x in [side,-side]:
		for distance in range(6,1,-1):
			for dy in [0,-1,1,-2,2,-3]:
				var cell:=at+Vector2i(distance*sign_x,dy)
				var dest:Vector2=d.center_of(cell)
				if dest.distance_squared_to(center)>RANGE*RANGE or dest.distance_squared_to(d.actor)<2401:continue
				if cell.y<3 or d.cave.solid(cell.x,cell.y-1):continue
				if not d.fauna._visible(d.actor,dest):continue
				var terrain:String=d.cave.tile(cell.x,cell.y)
				if terrain in ["water","swamp"] and wet.x==-999:wet=cell
				if terrain!="air":continue
				if d.cave.solid(cell.x,cell.y+1):
					_send(d,cell,k)
					return true
				if fallback.x==-999:fallback=cell
	if fallback.x!=-999:
		_send(d,fallback,0)
		return true
	if wet.x!=-999:
		_send(d,wet,1)
		return true
	return false


func _send(d,cell:Vector2i,k:int)->void:
	var mob:Dictionary=d.fauna.add(FOES[k],cell)
	mob.hearth=task.id
	mob.wake=true
	mob.cool=.7
	mob.hp=maxi(10,roundi(mob.total*(.65+.08*phase)))
	mob.total=mob.hp
	d.view.burst(mob.p,Color(TONES[rule]),8,43)
	d.view.ring(mob.p,Color("fff4b4"),14,.28)


func fallen(m:Dictionary)->void:
	if not task.is_empty() and m.get("hearth","")==task.id:task.hits+=1


func _mark(d)->void:
	var direction:int=chart[phase][3]*(-1 if task.pulses%2 else 1)
	var target:Vector2=d.actor
	if rule==2:
		# Give the wisp a clear path on the same side of any standing door.
		for delta in [Vector2(direction*40,0),Vector2(-direction*40,0),Vector2(0,-32),Vector2(0,28)]:
			if d.fauna._visible(d.actor,d.actor+delta) and (d.actor+delta).distance_to(center)<RANGE-2:
				target+=delta
				break
	elif rule==3:target=center
	task.mark_x=target.x
	task.mark_y=target.y
	task.armed=true
	task.warn=1.15 if rule!=2 else 2.15


func _resolve(d)->void:
	var dx:float=absf(d.actor.x-task.mark_x)
	var dy:float=absf(d.actor.y-task.mark_y)
	var r:=Vector2(dx,dy).length()
	var hit:=false
	match rule:
		0:hit=dx<19.0
		1:hit=dx<12 or dy<10
		2:hit=r>25.0
		3:hit=d.actor.distance_to(center)>60.0
		4:hit=dy<16
		5:hit=r<31
		6:hit=d.firing<=0 and d.strike_cooldown<=0
		7:hit=r>=16 and r<=51
	var spot:=Vector2(task.mark_x,task.mark_y)
	# A gallery on the far side of a surviving wall cannot be hit by
	# this hearth. The wisp and tending objectives still need a visit.
	if rule in [0,1,4,7] and hit and not d.fauna._visible(spot,d.actor):hit=false
	if hit:
		var damage:int=8+mini(10,d.depth/14)+phase
		if rule==1:damage-=2*Outfit.level(Game.s,"rod")
		if rule in [6,7]:damage-=2*Outfit.level(Game.s,"shell")
		d.hurt(maxi(3,damage),d.actor,"遗灶回燃")
		d.view.ring(spot,HEAT,28,.24)
	else:
		task.charge+=1.0
		d.view.burst(spot,SAFE,7,31)
		d.jet_fuel=minf(d.JET_CAPACITY,d.jet_fuel+.15)
	task.warn=1.10+.13*int(chart[phase][4])
	task.pulses+=1
	task.armed=false


func tick(d,dt:float)->void:
	if task.is_empty():return
	if d.actor.distance_squared_to(center)>RANGE*RANGE or d.fauna.boss_active:
		_clear(d)
		d.hint("余火暂熄 · 已保留完成的炉次",1.8)
		return
	d.fauna.combat=true
	var gathered:float=d.actor.distance_to(Vector2(task.last_x,task.last_y))
	task.moved+=minf(gathered,5.0)
	task.last_x=d.actor.x
	task.last_y=d.actor.y
	task.t+=dt
	task.spawn-=dt
	if task.spawn<=0 and task.waves<2:
		var wave:int=task.waves
		var phase_plan:Array=chart[phase]
		if _foe(d,phase_plan[1+wave],phase_plan[3]*(1 if wave==0 else -1)):
			task.waves+=1
			task.spawn=5.7
		else:
			_clear(d)
			d.hint("炉膛受阻 · 排出熔岩或凿开岩层后重新点火",2.5)
			return
	task.warn-=dt
	if task.warn<=0:
		if task.armed:_resolve(d)
		else:_mark(d)
	if d.hp<=0:return
	# If a burrower or collapsing floor strands a quest enemy, replace it
	# without paying for the despawn. Never award progress for waiting.
	for m in d.fauna.mobs.duplicate():
		if m.get("hearth","")!=task.id:continue
		if m.p.distance_to(center)>RANGE+60 or (task.t>18.0 and not d.fauna._visible(d.actor,m.p) and m.state!="tunnel"):
			d.fauna.mobs.erase(m)
			task.waves=maxi(0,task.waves-1)
			task.spawn=.7
	if task.t>=CYCLE and task.hits>=2 and task.charge>=2:
		_next(d)

const TEX_BRAZIER: Texture2D = preload("res://game/art/v38/props/hearth_brazier.png")
const TEX_FLAME: Texture2D = preload("res://game/art/v38/vfx/hearth_flame.png")
const TEX_SHOCK_RING: Texture2D = preload("res://game/art/v38/vfx/shockwave_ring.png")
const TEX_SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")


func _beacon(c,at:Vector2,dt:float,complete:int)->void:
	var lit_all:bool=complete>=ROUNDS
	var tint:=Color("ffb75e") if lit_all else SAFE
	var glow_col:=Color("ff9e42") if lit_all else Color("5ef2c2")
	var p:=at+Vector2(0,-12)
	var pulse:=0.86+0.14*sin(dt*5.5)
	var gr:=23.0 if lit_all else 19.0
	c.draw_texture_rect(TEX_SOFT_GLOW,Rect2(p-Vector2(gr,gr+6.0),Vector2(gr*2.0,gr*2.0)),false,Color(glow_col,(0.52 if lit_all else 0.38)*pulse))
	# Grounded ornate bronze reliquary brazier on carved stone plinth
	var bh:=27.0
	var bw:=bh*(float(TEX_BRAZIER.get_width())/maxf(1.0,float(TEX_BRAZIER.get_height())))
	c.draw_texture_rect(TEX_BRAZIER,Rect2(p.x-bw*0.5,p.y-bh*0.56,bw,bh),false,Color("fff2de") if lit_all else Color("d8eef2"))
	# Layered animated sacred fire plume rising from the cauldron basin
	var fh:=(20.0 if lit_all else 15.5)*(0.93+0.11*sin(dt*7.8))
	var fw:=fh*(0.92+0.07*cos(dt*6.2))
	var sway:=sin(dt*4.8)*0.075
	var bowl_top:=Vector2(p.x,p.y-bh*0.36)
	c.draw_set_transform(bowl_top,sway,Vector2.ONE)
	c.draw_texture_rect(TEX_FLAME,Rect2(-fw*0.5,-fh*0.92,fw,fh),false,Color(glow_col.lerp(Color.WHITE,0.22),0.96))
	c.draw_texture_rect(TEX_FLAME,Rect2(-fw*0.32,-fh*0.64,fw*0.64,fh*0.64),false,Color("fffbe4",0.78*pulse))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	# Rising ember motes above the cauldron flame
	for s in 3:
		var u:=fposmod(dt*.82+float(s)*.33,1.0)
		var sp:=bowl_top+Vector2(sin(dt*4.0+float(s)*2.4)*4.5,-8.0-u*12.0)
		Stage.dot(c,sp,.75,Color(tint,(1.0-u)*.90))
	# Four lit gem progress pips aligned along the carved stone plinth sockets
	var ink:=Color("101325")
	for k in ROUNDS:
		var v:=p+Vector2(-5.4+3.6*float(k),8.2)
		c.draw_circle(v,1.65,ink)
		c.draw_circle(v,1.05,tint if k<complete else Color("3b4e60"))


# Trace out from the marked gap and terminate the warning in the last
# visible square. No strip is drawn through the fog or behind a solid wall.
func _reach(d,dir:Vector2i)->float:
	var p:=Vector2(task.mark_x,task.mark_y)
	var a:Vector2i=d.tile_at(p)
	for n in range(1,11):
		var b:=a+dir*n
		if b.y<0 or b.y>d.cave.depth or absi(b.x)>d.cave.half_width:break
		if d.cave.solid(b.x,b.y) or not d.sight.visible[b.y*d.cave.width+b.x+d.cave.half_width]:
			var end:Vector2=d.center_of(b)-Vector2(dir)*10.
			return maxf(1.,(end-p).dot(Vector2(dir)))
	return RANGE


func _lane(d,c,loc:Vector2,axis:Vector2i,span:int,body:Color,t:float)->void:
	var rear:=_reach(d,-axis)
	var front:=_reach(d,axis)
	var along:=Vector2(axis)
	var origin:=loc-along*rear
	var side:=Vector2(-axis.y,axis.x)
	var edge:=side*span
	var tip:=loc+along*front
	c.draw_colored_polygon(PackedVector2Array([origin-edge,origin+edge,tip+edge,tip-edge]),body)
	c.draw_dashed_line(origin,tip,Color("ffe1a470"),1.0,5.0)
	for s in [-1,1]:
		c.draw_line(origin+s*edge,tip+s*edge,Color("101325a0"),2.2)
		c.draw_line(origin+s*edge,tip+s*edge,Color(HEAT,.82),1.1)
		for n in 7:
			var portion:=fposmod(n/7.0+t*.8,1.)
			var pt:Vector2=origin.lerp(tip,portion)+s*edge*.77
			Stage.dot(c,pt,1.1,Color("ffe8b0"))


func paint(d,c,cam:Vector2,t:float)->void:
	for room in rooms.values():
		if not room.state.looted:continue
		var at:Vector2=d.center_of(room.chest)-cam
		if not Rect2(-20,-12,520,320).has_point(at) or not d.surveyed(room.chest):continue
		if not d.sight.visible[room.chest.y*d.cave.width+room.chest.x+d.cave.half_width]:continue
		_beacon(c,at.round(),t,Game.s.world.get("hearths",{}).get(room.id,0))
	if task.is_empty():return
	var tint:=Color(TONES[rule])
	var origin:=center-cam
	var liquid:=Color(tint,.72)
	c.draw_arc(origin,RANGE,0,TAU,88,Color(tint,.24),.9)
	for n in 4:
		var a:=t*.35+n*PI/2
		c.draw_arc(origin,RANGE,a,a+.16,7,Color("0e1424a0"),3.0)
		c.draw_arc(origin,RANGE,a,a+.16,7,liquid,1.6)
	for m in d.fauna.mobs:
		if m.has("hearth") and d.surveyed(d.tile_at(m.p)) and d.fauna._visible(d.actor,m.p):
			var p:Vector2=(m.p-cam).round()+Vector2(0,-20+sin(t*6.0)*1.2)
			var pts:=PackedVector2Array([p-Vector2(4.5,3.2),p+Vector2(0,1.0),p+Vector2(4.5,-3.2)])
			c.draw_polyline(pts,Color("0e1324"),3.2)
			c.draw_polyline(pts,tint,1.6)
			Stage.dot(c,p+Vector2(0,1.0),.8,Color("fff7d6"))
	if not task.armed:return
	var loc:=Vector2(task.mark_x,task.mark_y)-cam
	var total_warn:=2.15 if rule==2 else 1.15
	var k:=clampf(1.0-task.warn/total_warn,0,1)
	var hue:Color=SAFE if rule==2 or rule==3 else HEAT
	var alpha:=Color(hue,.12+.24*k)
	Stage.halo(c,loc,20.0+10.0*(1.0-k),hue,.24+.16*k)
	var ring_r:=8.0+21.0*(1.0-k)
	var ring_d:=ring_r*2.45
	c.draw_set_transform(loc,t*2.0,Vector2.ONE)
	c.draw_texture_rect(TEX_SHOCK_RING,Rect2(-ring_d*0.5,-ring_d*0.5,ring_d,ring_d),false,Color(hue.lerp(Color.WHITE,0.28),0.72))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	c.draw_arc(loc,ring_r,t*2,TAU+t*2,32,Color("0d132490"),2.5)
	c.draw_arc(loc,ring_r,t*2,TAU+t*2,32,Color(hue,.90),1.3)
	if rule in [0,1,4]:
		if rule!=4:_lane(d,c,loc,Vector2i.DOWN,19 if rule==0 else 12,alpha,t)
		if rule!=0:_lane(d,c,loc,Vector2i.RIGHT,10 if rule==1 else 16,alpha,t)
	elif rule==6:
		var ready_win:bool=task.warn<=.36
		for side in [-1,1]:
			var dist:=lerpf(74.0,9.0,k)
			var tip:=loc+Vector2(dist*side,0)
			var tail:=tip+Vector2(18.0*side,0)
			c.draw_line(tip,tail,Color("101325b0"),4.0)
			c.draw_line(tip,tail,Color("fff09e") if ready_win else tint,2.0)
			Stage.halo(c,tip,11.0,Color("ffd86b"),.55 if ready_win else .35)
			Stage.gem(c,tip,3.4,Color("fff6b8") if ready_win else tint,0.0 if side<0 else PI)
		if ready_win:
			Stage.halo(c,loc,22.0,Color("ffe77a"),.52)
			Stage.glint(c,loc,8.0,Color("fffbe0"))
	elif rule==7:
		c.draw_arc(loc,33.5,0,TAU,56,alpha,35)
		c.draw_arc(loc,16.0,0,TAU,36,Color(SAFE,.85),1.2)
		c.draw_arc(loc,51.0,0,TAU,56,Color(hue,.92),1.3)
		for j in 8:
			var a:=t*1.6+j*TAU/8.0
			Stage.dot(c,loc+Vector2.from_angle(a)*33.5,1.0,Color("ffd89a",.85))
	else:
		var radius:float={2:25.,3:60.,5:31.}[rule]
		c.draw_circle(loc,radius,alpha)
		c.draw_arc(loc,radius,0,TAU,44,Color("0e132480"),2.5)
		c.draw_arc(loc,radius,0,TAU,44,hue,1.4)
		if rule==2:
			Stage.halo(c,loc,18.0,SAFE,.48+.14*sin(t*7.0))
			Cinders.item(c,loc,"yeast",1.25)
			for j in 4:
				var u:=fposmod(t*.9+j*.25,1.0)
				Stage.dot(c,loc+Vector2(sin(t*3.5+j*2.1)*8.0,4.0-u*16.0),.8,Color("d0ffe8",1.0-u))
		elif rule==3:
			for j in 4:
				var a:=t*.6+j*PI*.5
				c.draw_arc(loc,radius-3.0,a,a+.45,10,Color("d5ffea",.75),1.3)
		elif rule==5:
			for j in 6:
				var a:=t*.9+j*TAU/6.0
				var p0:=loc+Vector2.from_angle(a)*radius
				var p1:=loc+Vector2.from_angle(a)*(radius-7.0)
				c.draw_line(p0,p1,Color("d8f3ff",.82),1.2)


func meter(c)->void:
	if task.is_empty():return
	var tint:=Color(TONES[rule])
	var box:=Rect2(478,126,484,68)
	var shadow:=box
	shadow.position.y+=3
	c.draw_style_box(UI.box(Color("03081690"),Color.TRANSPARENT,14,0),shadow)
	c.draw_style_box(UI.box(Color("081526ec"),Color(tint,.78),14,2),box)
	c.draw_line(box.position+Vector2(18,2),Vector2(box.end.x-18,box.position.y+2),Color("d9ecf555"),1.0)
	var tag:String=NAMES[rule]+"  ·  "+HINTS[rule]
	if task.t>=CYCLE:tag="击退剩余来敌" if task.hits<2 else HINTS[rule]
	Dial.caption(c,Vector2(720,149),tag,20,tint,3)
	# Left: defeated waves (敌 0/2), Right: countered hazards (灶 0/2)
	Dial.caption(c,Vector2(501,149),"敌",15,Color("b4ccd9"),2)
	Dial.caption(c,Vector2(939,149),"灶",15,Color("b4ccd9"),2)
	for i in 2:
		var lp:=Vector2(525+i*18,149)
		var rp:=Vector2(897+i*18,149)
		c.draw_circle(lp,7.2,Color("060d18"))
		c.draw_circle(lp,5.5,SAFE if i<task.hits else Color("3b5169"))
		if i<task.hits:c.draw_circle(lp-Vector2(1.4,1.4),1.8,Color("e6fff5"))
		c.draw_circle(rp,7.2,Color("060d18"))
		c.draw_circle(rp,5.5,Color("ffd378") if i<task.charge else Color("3b5169"))
		if i<task.charge:c.draw_circle(rp-Vector2(1.4,1.4),1.8,Color("fff7d6"))
	# Bottom: four-round segmented hearth progress track
	for j in ROUNDS:
		var seg:=Rect2(498+j*112,175,104,7)
		c.draw_style_box(UI.box(Color("1e2c40"),Color("08101c"),3,1),seg)
		var fraction:=1.0 if j<phase else minf(1.0,task.t/CYCLE) if j==phase else 0.0
		if fraction>0.01:
			var fill:=Rect2(seg.position+Vector2(1,1),Vector2(maxf(4.0,(seg.size.x-2.0)*fraction),seg.size.y-2.0))
			c.draw_rect(fill,tint)
			c.draw_rect(Rect2(fill.position,Vector2(fill.size.x,2.0)),tint.lightened(.32))
