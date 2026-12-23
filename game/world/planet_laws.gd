extends RefCounted
## A chart has two strata and one orbit. The same star always has the
## same rules, while local seeds vary the location and phase of each site.
enum {WIND, TIDE, BLOOM, LIGHTNING, MAGMA, SAND}
const NAMES:=["风琴峡","呼吸海","蜜孢林","雷晶岭","黑曜泉","陷沙谷"]
const TINT:=[Color("a0efdd"),Color("6ad6ff"),Color("c7f576"),Color("d5acff"),Color("ff9c58"),Color("ffcb77")]
const MINERALS:=["crystal","ore","stone","chip","crystal","relic"]
const FOOD:=["spice","eel","cap","eel","spice","cap"]
const ORBITS:=["轻引力","重引力","富氧带","凝晶带"]
const GRAVITY:=[287.0,427.0,392.0,392.0]
const CURRENT_RULES:=["腾空更远","下坠加快，喷气回充快","造氧口储量翻倍","蓝晶与矿脉易凿"]
const TRADE:=["顺风升空","入水补氧","停火愈合","引雷充能","热岩易凿","沙下藏珍"]
const RISK:=["风口腾空","水下换气","开火惊孢","横雷扫地","沸浆破壁","松沙掩埋"]
const GEAR:=["喷气背包","氧气瓶","防毒面具","避雷针","隔热甲","氧气瓶"]
const GIFTS:=["D069","D090","D110","D129","D150","D030"]
const MIN_DEPTH:=[24,48,62,80,100,34]
const CHALLENGES:=["借风跃升两格","潜入气泡补氧","无毒时凿下两片岩板","装避雷针接住横雷","凿开顶盖避开落浆","切断承托侧身避沙"]
const ACTIONS:=[
	"跃入上升气流，滑翔时回充喷气。",
	"潜到气泡中补氧。凿穿池底会流失氧泉。",
	"停火靠近花苞修复机身，开火会激出毒雾。",
	"跳过横雷，或装避雷针引雷回充。",
	"岩浆烘烤的岩层容易凿穿。小心泄漏。",
	"砂柱压着遗物。先从侧面卸沙。"]
const PERIOD:=3.6
const Records=preload("res://game/field/records.gd")

static func profile(planet_seed:int)->Dictionary:
	var roll:=RandomNumberGenerator.new()
	roll.seed=hash(Vector2i(planet_seed,63741))
	var family:=roll.randi_range(0,NAMES.size()-1)
	var other:=posmod(family+roll.randi_range(1,NAMES.size()-1),NAMES.size())
	var orbit:=roll.randi_range(0,ORBITS.size()-1)
	return {"trait":family,"other":other,"current":orbit,"gravity":GRAVITY[orbit],
		"name":NAMES[family]+" · "+NAMES[other],"boon":TRADE[family],"hazard":RISK[other],
		"gear":GEAR[other],"material":MINERALS[family],"pantry":FOOD[other],
		"divide":roll.randi_range(6,10),"bank":1 if roll.randi_range(0,1) else -1}


static func hint(planet_seed:int)->String:
	var info:=profile(planet_seed)
	return "%s  ·  %s\n%s  ·  %s\n%s  ·  %s"%[ORBITS[info.current],CURRENT_RULES[info.current],
		NAMES[info["trait"]],TRADE[info["trait"]],NAMES[info.other],TRADE[info.other]]


static func guide(s:Dictionary,kind:int)->String:
	var reward:String=Records.row(GIFTS[kind]).name
	var key:=str(kind)
	if s.world.get("atlas",{}).get("law_discoveries",{}).has(key):
		return "本星已采获  ·  "+reward
	var mark:Array=s.world.get("law_marks",{}).get(key,[])
	var line:="下井后可定位"
	if mark.size()==2:
		line="%s %d 格 · 深 %d 米"%["东" if mark[0]>0 else "西",absi(mark[0]),Game.depth_meters(int(mark[1]))]
	var study:="" if s.get("discoveries",{}).has("law/"+key) else "。首次记录，工艺 +3"
	return line+"  ·  "+CHALLENGES[kind]+"，可得"+reward+study


static func terrain(law:Dictionary,band:int,x:int)->int:
	if law.is_empty() or band<2:return -1
	var upper:bool=band<law.divide
	if x*law.bank < 0:upper=not upper
	return law["trait"] if upper else law.other


static func _shelf(c,plan,p:Vector2i,kind:String)->void:
	# Reserve the tile before ordinary vein growth, release the real
	# material in stock(). Only edible plants grow back.
	c._put(p.x,p.y,plan.MARKER)
	if kind in ["spice","eel","cap"]:plan._samples[p]=kind
	else:plan._supports[p]=kind


static func _stamp(c,plan,origin:Vector2i,family:int,rng:RandomNumberGenerator)->void:
	var face:=1 if rng.randi_range(0,1) else -1
	var x:=origin.x
	var y:=origin.y
	# An undercut shoulder on each side connects the entrance to the
	# passage. Do not replace the natural ceiling above short ledges.
	for u in range(-5,6):
		var h:=4 if family==WIND else 2 if absi(u)<4 else 1
		if absi(u)>=4 and h>2:h=2
		for v in range(-h,1):c._put(x+u,y+v,"air")
		c._put(x+u,y+1,"rock")
	var anchor:=origin+Vector2i.DOWN
	var socket:="dense"
	_shelf(c,plan,anchor,socket)
	match family:
		WIND:
			# A side lip above the jet carries a seam of blue glass.
			for u in [2,3]:
				_shelf(c,plan,origin+Vector2i(face*u,-2),"crystal")
				_shelf(c,plan,origin+Vector2i(-face*u,1),"spice")
		TIDE:
			for u in range(-3,4):
				for v in range(0,2):
					if absi(u)<3:c._put(x+u,y+v,"water")
					else:_shelf(c,plan,origin+Vector2i(u,v),"ore")
				c._put(x+u,y+2,"rock")
			plan._supports.erase(anchor)
			anchor=origin+Vector2i(0,2)
			_shelf(c,plan,anchor,socket)
			_shelf(c,plan,origin+Vector2i(face,2),"eel")
		BLOOM:
			for u in [-1,1]:
				_shelf(c,plan,origin+Vector2i(u,1),"stone")
				_shelf(c,plan,origin+Vector2i(u*2,1),"cap")
		LIGHTNING:
			for u in [-3,3]:
				_shelf(c,plan,origin+Vector2i(u,1),"crystal")
				_shelf(c,plan,origin+Vector2i(u,-2),"crystal")
			_shelf(c,plan,origin+Vector2i(2*face,1),"chip" if y>=80 else "ore")
		MAGMA:
			# Actual sealed lava, not a fake overlay. Cut the dense plug
			# under the cap and ordinary fluid simulation takes over.
			for u in range(-3,4):
				c._put(x+u,y-4,"rock")
				c._put(x+u,y-3,"lava" if absi(u)<3 else "rock")
				_shelf(c,plan,origin+Vector2i(u,-2),"dense" if u==0 else "rock")
			for u in [-2,-1,1,2]:
				_shelf(c,plan,origin+Vector2i(u,1),"spice" if u*face>0 else "crystal")
			anchor=origin+Vector2i(0,-2)
		SAND:
			for u in range(-1,2):
				for v in [-4,-3]:c._put(x+u,y+v,"sand")
				_shelf(c,plan,origin+Vector2i(u,-2),"dense" if u==0 else "rock")
			for u in [-2,-1,1,2]:
				_shelf(c,plan,origin+Vector2i(u,1),"cap" if u*face>0 else ("relic" if y>=52 else "ore"))
			anchor=origin+Vector2i(0,-2)
	c.law_sites.append({"kind":family,"cell":origin,"anchor":anchor,"socket":socket,
		"key":str(y*c.width+c.half_width+x),"phase":rng.randf_range(0.0,PERIOD)})


static func carve(c,plan)->void:
	if c.laws.is_empty():return
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(c.seed_id,38167))
	# Prioritise the first available site at or below each sample depth.
	# Do this before _detours or ordinary nurseries can fill narrow bands.
	var reserved:={}
	for family:int in [c.laws["trait"],c.laws.other]:
		var found:=false
		for band in range(2,16):
			var y:int=(plan.starts[band]+plan.starts[band+1])/2
			if y<MIN_DEPTH[family]:continue
			var near:int=c.laws.bank*(1 if band<c.laws.divide else -1)
			if family==c.laws.other:near=-near
			for side in [near,-near]:
				if reserved.has(side*band):continue
				var x:int=plan._open_zone(band,side,5)
				if not x:continue
				reserved[side*band]=true
				_stamp(c,plan,Vector2i(x,y),family,rng)
				found=true
				break
			if found:break
	for band in range(2,16):
		var near:int=c.laws.bank*(1 if band<c.laws.divide else -1)
		for side in [near,-near]:
			if reserved.has(side*band):continue
			if side!=near and rng.randf()<.38:continue
			var x:int=plan._open_zone(band,side,5)
			if not x:continue
			var y:int=(plan.starts[band]+plan.starts[band+1])/2
			_stamp(c,plan,Vector2i(x,y),terrain(c.laws,band,x),rng)


static func intact(c,site:Dictionary)->bool:
	var p:Vector2i=site.anchor
	return c.tile(p.x,p.y)==site.socket


static func hardness(c,x:int,y:int,kind:String)->float:
	var factor:=.73 if c.laws.current==3 and kind in ["ore","crystal"] else 1.0
	if y>=14 and MAGMA in [c.laws["trait"],c.laws.other]:
		for site:Dictionary in c.law_sites:
			if site.kind!=MAGMA:continue
			var q:Vector2i=site.cell
			if absi(q.x-x)<=4 and absi(q.y-y)<=4 and intact(c,site):return factor*.58
	return factor


static func _taken(c,kind:int)->bool:
	return c._world.get("atlas",{}).get("law_discoveries",{}).has(str(kind))


static func _viable(c,site:Dictionary)->bool:
	if site.cell.y<MIN_DEPTH[site.kind] or not intact(c,site):return false
	var p:Vector2i=site.cell
	match site.kind:
		TIDE:return c.tile(p.x,p.y)=="water"
		MAGMA:return c.tile(p.x,p.y-3)=="lava"
		SAND:return c.tile(p.x,p.y-3)=="sand"
		BLOOM:return c.tile(p.x-1,p.y+1)=="stone" or c.tile(p.x+1,p.y+1)=="stone"
	return true


static func markers(c)->void:
	# Refresh the directions on a return trip if a spring has been
	# drained or a valve destroyed. The one-time award is planet-wide.
	var marks:={}
	for site:Dictionary in c.law_sites:
		if _taken(c,site.kind) or not _viable(c,site):continue
		var key:=str(site.kind)
		var p:Vector2i=site.cell
		if not marks.has(key) or marks[key][1]>p.y:marks[key]=[p.x,p.y]
	c._world.law_marks=marks


static func tip(c,point:Vector2i)->String:
	for site:Dictionary in c.law_sites:
		var p:Vector2i=site.cell
		if absi(point.x-p.x)>3 or point.y<p.y-3 or point.y>p.y+2:continue
		if intact(c,site):
			var info:String=NAMES[site.kind]+"  ·  "+ACTIONS[site.kind]
			if not _taken(c,site.kind):
				if site.cell.y<MIN_DEPTH[site.kind]:return info+"\n稀有样本在 %d 米以下"%MIN_DEPTH[site.kind]
				info+="\n"+CHALLENGES[site.kind]+"  ·  可获"+Records.row(GIFTS[site.kind]).name
			return info
	return ""


static func _claim(d,site:Dictionary)->void:
	var family:int=site.kind
	if site.cell.y<MIN_DEPTH[family] or not d.cave._world.has("atlas") or _taken(d.cave,family):return
	# Physical cargo. Overflow is cached by the normal award routine and
	# the sample can still be lost in a failed expedition.
	d.cave._world.atlas.get_or_add("law_discoveries",{})[str(family)]=d.cave.day
	var p:Vector2=d.center_of(site.cell)
	d.award(GIFTS[family],1,p)
	d.view.ring(p,TINT[family],34,.54)
	d.view.burst(p,TINT[family],16,42)
	var game=d.get_node_or_null("/root/Game")
	if game:game.log_line(NAMES[family]+"  ·  "+Records.row(GIFTS[family]).name)


static func cut(c,cell:Vector2i)->void:
	# Only explicit cuts are eligible. Falling blocks call _release
	# separately and cannot claim a vein on the player's behalf.
	if not c._world.get("air",{}).has("springs"):return
	var springs:Dictionary=c._world.air.springs
	for site in c.law_sites:
		var p:Vector2i=site.cell
		if p.y<MIN_DEPTH[site.kind] or _taken(c,site.kind):continue
		if site.kind==BLOOM and cell.y==p.y+1 and absi(cell.x-p.x)==1:
			var flag:=1 if cell.x<p.x else 2
			springs.cuts[site.key]=int(springs.cuts.get(site.key,0))|flag
		elif site.kind in [SAND,MAGMA] and site.anchor==cell and _viable(c,site):
			springs.spills[site.key]=.0


static func _transfer(d,bank:Dictionary,site:Dictionary,dt:float,health:bool)->void:
	var key:String=site.key
	var available:float=bank.get(key,24.0 if health else 55.0)
	var space:float=d.hp_max-d.hp if health else d.air_max-d.oxygen
	var amount:=minf(available,minf(space,dt*(6.0 if health else 16.0)))
	if amount<=0:return
	bank[key]=maxf(0.0,available-amount)
	if health:d.hp+=amount
	else:
		d.oxygen+=amount
		if bank[key]<=50:_claim(d,site)


static func _lightning(d,site:Dictionary,p:Vector2,dt:float,rod:bool)->void:
	# The visual front and impact are driven by the saved dive clock.
	if fposmod(d.elapsed+site.phase,PERIOD)>=dt:return
	if absf(d.actor.y-p.y)>11 or absf(d.actor.x-p.x)>64:return
	if not d.rope.clear(p,d.actor,Vector2.ONE):return
	d.view.ring(d.actor,TINT[LIGHTNING],24,.25)
	if rod:
		d.jet_fuel=d.JET_CAPACITY
		d.hud.float_text(d.actor-Vector2(0,18),"引雷回充",TINT[LIGHTNING])
		_claim(d,site)
	else:
		d.hurt(7.0,p,"自然横雷")


static func _spill(d,site:Dictionary,springs:Dictionary,dt:float)->void:
	if not springs.spills.has(site.key):return
	var time:float=springs.spills[site.key]+dt
	var delta:Vector2=d.actor-d.center_of(site.cell)
	if time>2.2 or delta.length()>98 or d.debris.buried>0 or d.exposure=="lava":
		springs.spills.erase(site.key)
		return
	springs.spills[site.key]=time
	if time>=.38 and absf(delta.x)>=24 and absf(delta.y)<45:
		springs.spills.erase(site.key)
		_claim(d,site)


static func tick(d,air,dt:float,springs:Dictionary,rod:bool)->void:
	if d.cave.laws.current==1 and d.grounded and not d.suspended:
		d.jet_fuel=minf(d.JET_CAPACITY,d.jet_fuel+dt*.8)
	if d.depth<13 or d.fauna.boss_active or not d.hearth.task.is_empty():return
	var tile:Vector2i=d.tile_at(d.actor)
	for site:Dictionary in d.cave.law_sites:
		var spot:Vector2i=site.cell
		if not springs.spills.is_empty():_spill(d,site,springs,dt)
		if absi(spot.y-tile.y)>3 or absi(spot.x-tile.x)>3:continue
		if not intact(d.cave,site):continue
		var p:Vector2=d.center_of(spot)
		if not d.rope.clear(p,d.actor,Vector2.ONE):continue
		match int(site.kind):
			WIND:
				if d.grounded or d.climbing or d.wet() or absf(d.actor.x-p.x)>28:continue
				if d.vel.y<0.0:
					d.vel.y=maxf(-177.0,d.vel.y-dt*355)
					if d.actor.y<=p.y-37 and springs.launch.get(site.key,-10.0)>d.elapsed-1.25:_claim(d,site)
					if d.actor.y>=p.y-8:springs.launch[site.key]=d.elapsed
				elif d.vel.y>60:d.vel.y=move_toward(d.vel.y,60.0,dt*730.0)
				d.jet_fuel=minf(d.JET_CAPACITY,d.jet_fuel+dt*1.45)
			TIDE:
				if d.intake=="water" and p.distance_to(d.actor)<42:
					_transfer(d,springs.bank,site,dt,false)
			BLOOM:
				if p.distance_to(d.actor)>47:continue
				if d.firing>0.0 and not air.gas.has(spot):
					air._emit(spot,true)
				elif not air.gas.has(spot):
					if springs.cuts.get(site.key,0)==3:
						_claim(d,site)
						springs.cuts.erase(site.key)
					if d.grounded and d.vel.length_squared()<1.0 and d.drill_cell==d.NONE:
						_transfer(d,springs.bank,site,dt,true)
				else:springs.cuts.erase(site.key)
			LIGHTNING:_lightning(d,site,p,dt,rod)



# Keep the geology generator usable in pure SceneTree tests without
# loading the autoload-dependent atmospheric renderer.
static var _glow_texture:Texture2D
const INK:=Color("0d1425")

# Use quarter units for the same 4x per-texel scale as the new character
# sprites. Arcs have actual thickness and the edges of each shelf glow in
# the existing atmosphere layer, behind the actor and its tether.
static func _glow(c:CanvasItem,p:Vector2,radius:float,ink:Color,alpha:float)->void:
	c.draw_texture_rect(_glow_texture,Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color(ink,alpha))


static func _wind(c:CanvasItem,p:Vector2,t:float,tone:Color)->void:
	for side in [-1,1]:
		var foot:=p+Vector2(7*side,9)
		for j in 3:
			var stem:=foot+Vector2((3-j)*side,-j*.5)
			c.draw_line(stem,stem+Vector2(3*side,-4-j),INK,3)
			c.draw_line(stem,stem+Vector2(3*side,-4-j),tone.darkened(j*.23),1.5)
	for j in 12:
		var z:=fposmod(j*.382+t*.53,1.)
		var trail:=Vector2(sin(j*2.2+z*3.)*(6+z*16),-z*75+6)
		var start:=p+trail
		var end:=start+Vector2(2*cos(z*TAU+j),-4-j%5)
		var fade:=sin(z*PI)
		c.draw_line(start,end,Color(tone,.7*fade),.6)
		c.draw_circle(end,.85,Color(Color.WHITE,fade))
	for j in 2:
		var z:=fposmod(t*.74+.5*j,1.)
		var v:=p+Vector2(0,-z*48)
		var tw:=4+6*z
		var alpha:=sin(z*PI)
		c.draw_polyline(PackedVector2Array([v+Vector2(-tw,3),v,v+Vector2(tw,3)]),Color(tone,.5*alpha),1.1)


static func _ocean(c:CanvasItem,p:Vector2,t:float,tone:Color,banked:float)->void:
	var floor_at:=p+Vector2.DOWN*25
	if banked<=0:tone=tone.darkened(.62)
	for k in range(-2,3):
		var a:=floor_at+Vector2(k*4,6)
		var b:=a+Vector2(k+sin(t*2+k)*1.4,-8+absf(k)*1.5)
		c.draw_line(a,b,INK,3)
		c.draw_line(a,b,tone.lerp(Color("87ffcf"),.65),1.5)
	if banked<=0:return
	for j in 10:
		var f:=fposmod(t*(.42+.05*(j%3))+.31*j,1.)
		var at:=floor_at+Vector2(sin(t+j*3.6)*9,-31*f)
		var r:=.95+(j%3)*.52
		c.draw_arc(at,r,0,TAU,10,Color("a7f9ff"),.6)
		c.draw_circle(at+Vector2(-r*.4,-r*.5),.57,Color.WHITE)


static func _bloom(c:CanvasItem,p:Vector2,t:float,tone:Color,polluted:bool)->void:
	var heart:=p+Vector2(sin(t*1.8)*1.5,-7+sin(t*3))
	if polluted:tone=Color("f19aff")
	c.draw_line(p+Vector2.DOWN*10,heart,INK,4)
	c.draw_line(p+Vector2.DOWN*10,heart,tone.darkened(.42),2)
	for k in range(6):
		var a:=k*TAU/6.+.31*sin(2*t)
		var v:=Vector2.from_angle(a)
		var side:=v.orthogonal()
		var petal:=heart+v*(7.5+cos(3*t+a)*1.3)
		var wedge:=PackedVector2Array([heart,heart+v*4+side*3,petal,heart+v*4-side*3])
		c.draw_colored_polygon(wedge,tone.darkened(.27 if v.y>0 else .09))
		c.draw_line(heart,petal,tone.lightened(.25),.7)
	c.draw_circle(heart,3.4,INK)
	c.draw_circle(heart,2.6,Color("fdee8e"))
	for j in 6:
		var at:=p+Vector2(sin(j+t*.6)*22,-fposmod(j*6+t*9,30))
		c.draw_circle(at,.55+j%2*.32,Color(tone,.8))


static func _electric(c:CanvasItem,p:Vector2,clock:float,tone:Color)->void:
	var k:=fposmod(clock,PERIOD)
	for side in [-1,1]:
		var x:int=60*side
		var base:=p+Vector2(x,9)
		c.draw_line(base,base+Vector2.UP*10,INK,4)
		c.draw_line(base,base+Vector2.UP*10,tone.darkened(.23),2)
		var orb:=base+Vector2.UP*9
		c.draw_circle(orb,4,INK)
		c.draw_circle(orb,3,tone)
		c.draw_circle(orb,1.6,Color.WHITE)
	if k>PERIOD-1:
		var a:=k+1.-PERIOD
		c.draw_dashed_line(p-Vector2(60,0),p+Vector2(60,0),Color("ff9e97"),1,3)
		for side in [-1,1]:c.draw_circle(p+Vector2(60*(1.-a)*side,0),1.7,Color("ffe399"))
	if k<.20:
		var strip:=PackedVector2Array()
		for i in 25:
			strip.append(p+Vector2(i*5-60,0 if i%4==0 else sin(i*5.77+clock*49)*3))
		c.draw_polyline(strip,Color(tone,.38),5)
		c.draw_polyline(strip,Color("f3eeff"),1.2)


static func _valve(c:CanvasItem,p:Vector2,t:float,tone:Color,hot:bool)->void:
	var foot:=p-Vector2(0,30)
	var bright:=tone.lightened(.35)
	for i in range(-8,9):
		var k:=sin(i*2.04+t*1.7)
		var a:=foot+Vector2(i*2.5,-.7)
		c.draw_rect(Rect2(a,Vector2(2.5,1.5+k)),tone.darkened(.26))
		if k>.3:c.draw_rect(Rect2(a+Vector2(.5,0),Vector2(1,.75)),bright)
	for j in 6:
		var z:=fposmod(j*.66+t*(.69 if hot else .87),1.)
		var dx:=sin(j*6.02)*14
		var at:=foot+Vector2(dx+sin(z*5+.4*j)*2,z*z*30)
		c.draw_rect(Rect2(at,Vector2(1,2 if hot else .9)),Color(tone,1.-z*.8))
	if hot:_glow(c,foot,24,tone,.6)


static func paint(c:CanvasItem,d,cam:Vector2,t:float,springs:Dictionary,gas:Dictionary)->void:
	var session=d.get_node_or_null("/root/Game")
	var now:=t if session==null or session.settings.motion else 0.
	if not _glow_texture:_glow_texture=d.ambience.Art._halo()
	for site in d.cave.law_sites:
		var tile:Vector2i=site.cell
		var p:Vector2=d.center_of(tile)-cam
		if not Rect2(-72,-42,624,398).has_point(p):continue
		if not intact(d.cave,site) or not d.surveyed(tile):continue
		var index:int=tile.y*d.cave.width+tile.x+d.cave.half_width
		if index>=d.sight.visible.size() or d.sight.visible[index]==0:continue
		var tone:Color=TINT[site.kind]
		var rare:=not _taken(d.cave,site.kind) and _viable(d.cave,site)
		if rare:
			_glow(c,p,37,tone,.38)
			var star:=p+Vector2(14,-12+sin(2*now))
			c.draw_line(star-Vector2(2,0),star+Vector2(2,0),Color.WHITE,1)
			c.draw_line(star-Vector2(0,3),star+Vector2(0,3),tone,1)
		match int(site.kind):
			WIND:_wind(c,p,now,tone)
			TIDE:
				if d.cave.tile(tile.x,tile.y)=="water":_ocean(c,p,now,tone,springs.bank.get(site.key,55.))
			BLOOM:_bloom(c,p,now,tone,gas.has(tile))
			LIGHTNING:_electric(c,p,t+site.phase,tone)
			MAGMA,SAND:_valve(c,p,now,tone,site.kind==MAGMA)
