extends RefCounted
## Chamber ambushes belong to the local district, with species determined by
## the original ruin identity even when a different planet shuffles its layers.
const IDS:=["","C006","C014","C027","C040","C049","C058","C066","C076","C089",
	"C097","C106","C116","C130","C138","C149","C159"]
const NAMES:=["","假伞蛛","铅锤虾","新月铲蟹","孔雀锯螳","喷泉鹭","画扇章","摆钟蛛","冰弓花",
	"剪影旗鱼","撞钟羊","两面狐","瓶嘴葵","避雷狮","麻花钻虫","砧尾龙","分刻貘"]
const ADVICE:=["","离开丝网，再反击","侧移躲落锤","跃过地面的沙浪","避开扑斩和回刃",
	"侧移躲开水柱","穿过三股墨流的间隙","远离蛛丝摆动的弧线","冰箭加速前移开",
	"旗鱼蓄力时喷气起跳","避开冲角，远离落点","避开两道幻影","毒雾散尽前别回头",
	"在电柱之间落脚","避开旋钻，别追尾迹","逆着火浪跳过裂口","先离开中心，等回响消退"]
const TINT:=[Color.WHITE,Color("d8ff96"),Color("ffb578"),Color("ffd15d"),Color("94ffad"),
	Color("81daff"),Color("ed89fc"),Color("d3c4ff"),Color("b0f5ff"),Color("66ddfb"),
	Color("fa96ef"),Color("f083c2"),Color("adfa56"),Color("ecbbff"),Color("f5b875"),
	Color("ff8150"),Color("78fae7")]


static func name_for(zone:int)->String:
	return NAMES[zone] if zone>0 and zone<NAMES.size() else ""


static func zone_of(key:Variant)->int:
	if not key is String or key.length()!=4 or not key.begins_with("R"):return 0
	var index:=int(key.substr(1))
	if index<2 or index>32 or key!="R%03d"%index:return 0
	return (index+1)/2


static func cleared(world:Dictionary,room:Dictionary)->bool:
	return world.get("keepers",{}).has(room.id)


static func valid(world:Dictionary)->bool:
	var ledger:Variant=world.get("keepers",{})
	if not ledger is Dictionary or ledger.size()>31:return false
	for key in ledger:
		if zone_of(key)==0 or not ledger[key] is bool or not ledger[key]:return false
	return true


static func valid_save(s:Dictionary)->bool:
	var foes:Variant=s.dive.get("foes",[])
	if not foes is Array:return false
	var found:={}
	for m in foes:
		if not m is Dictionary:return false
		if not m.has("keeper"):continue
		if zone_of(m.keeper)==0 or found.has(m.keeper) or s.world.get("keepers",{}).has(m.keeper):return false
		if m.get("kind")!="crab" or m.get("elite")!=0 or m.has("hunt") or m.has("familiar"):return false
		if not m.get("hp") is int or m.hp<=0 or not m.get("struck") is bool:return false
		found[m.keeper]=true
	return true

const Art=preload("res://game/field/life_art.gd")
const Shapes=preload("res://game/field/life_shapes.gd")
const PALE:=Color("fff9cf")
const OPEN:=Color("80ffec")
const SPAN:=[0.,.90,.55,.55,.75,.58,.69,.80,.60,.34,.64,.85,1.25,.68,.85,1.12,1.12]
var rooms:={}
var previous:=Vector2i(-999,-999)
var dust:=[]


func setup(d)->void:
	rooms.clear()
	previous=Vector2i(-999,-999)
	dust.clear()
	if not Game.s.get("world",{}).get("continent",{}).has("relief"):return
	if not "sites" in d.cave or not d.cave.sites:return
	for r in d.cave.sites.rooms:
		if r.micro or r.mode=="district" or cleared(Game.s.world,r):continue
		var iv:int=int(r.area.size.y)-2
		for v in range(1,iv+1):
			var y:int=r.origin.y+v
			rooms.get_or_add(y,[]).append(r)


func check_entry(f,dt:float)->void:
	for i in range(dust.size()-1,-1,-1):
		dust[i].age+=dt
		if dust[i].age>=.78:dust.remove_at(i)
	if rooms.is_empty():return
	var d=f.dive
	var p:Vector2i=d.tile_at(d.actor)
	if previous==p:return
	previous=p
	# No new body, loot or target is present until a side entry. Falling
	# through a damaged roof in a winch column must remain safe.
	if not rooms.has(p.y) or absi(p.x-Game.s.site_x)<4 or d.major_combat():return
	for r in rooms[p.y]:
		var u:int=(p.x-r.origin.x)*r.dir
		var iv:int=int(r.area.size.y)-2
		if u<(5 if r.mode=="step" else 4) or u>9 or r.state.open or cleared(Game.s.world,r):continue
		for body in f.mobs:
			if body.get("keeper")==r.id:return
		for dx in [6,5,7,8,4,9]:
			var q:Vector2i=r.origin+Vector2i(dx*r.dir,iv)
			if absi(dx-u)<2 or not f._free(d.center_of(q)):continue
			summon(f,r.id,q)
			return


static func summon(f,id:String,q:Vector2i)->Dictionary:
	# The compact ground collider reuses the normal weapon, save and
	# environmental damage paths. Appearance and tactics use the atlas ID.
	var m:Dictionary=f.add("crab",q)
	var z:=zone_of(id)
	m.keeper=id
	m.total=roundi((29.+q.y*.7+q.y*q.y*.0032)*f._difficulty)
	m.hp=m.total
	m.wake=true
	m.cool=.24
	m.facing=1 if f.dive.actor.x>m.p.x else -1
	f.dive.view.ring(m.p,TINT[z],17,.36)
	f.dive.view.burst(m.p,TINT[z],7,39)
	f.dive.hud.float_text(m.p+Vector2.UP*17,name_for(z),TINT[z])
	Sound.fx("hiss")
	return m


func defeat(f,m:Dictionary)->void:
	var d=f.dive
	var ledger:Dictionary=Game.s.world.get_or_add("keepers",{})
	if ledger.has(m.keeper):return
	ledger[m.keeper]=true
	# A sealed room may lose the water or weight needed to power its
	# mechanism. The guardian carries a second key, never an extra chest.
	for r in d.cave.sites.rooms:
		if r.id==m.keeper and not r.micro and r.mode!="district":
			d.cave.sites._open(d,r)
			break
	var z:=zone_of(m.keeper)
	var code:String=IDS[z]
	Game.inc("kills")
	Game.observe(code)
	d.issue_ammo("kill",m.p)
	d.award("D"+code.substr(1),1,m.p)
	d.view.ring(m.p,TINT[z],30,.36)
	d.view.burst(m.p,TINT[z],14,68)
	d.view.quake(1.4)
	dust.append({"zone":z,"p":m.p,"facing":m.facing,"age":0.})
	Sound.fx("break")


static func hint(m:Dictionary)->String:
	var z:=zone_of(m.keeper)
	return "%s   %d / %d\n%s"%[name_for(z),m.hp,m.total,ADVICE[z]]


static func _begin(f,m:Dictionary)->void:
	m.target=f.dive.actor
	m.cast_x=m.p.x
	m.cast_y=m.p.y
	m.facing=1 if m.target.x>m.p.x else -1
	m.state="omen"
	m.struck=false
	m.duration=clampf(1.-m.home.y/10000.,.64,.97)
	m.timer=m.duration
	m.round+=1
	m.vel=Vector2.ZERO
	Sound.fx("charge",clampf((m.p.x-m.target.x)/207.,-1.,1.))


static func _finish(f,m:Dictionary)->void:
	m.state="idle"
	m.vel=Vector2.ZERO
	m.cool=1.07
	if not m.struck:
		m.exposed=.78
		f.dive.view.ring(m.p,OPEN,14,.28)
		f.dive.hud.float_text(m.p+Vector2.UP*16,"破绽",OPEN)


static func _from(m:Dictionary)->Vector2:
	return Vector2(m.cast_x,m.cast_y)


# Locked launch coordinates; strike and warning share the same path.
# u is normalized attack time. The dashed warning samples future contacts.
static func _path(z:int,m:Dictionary,u:float)->Vector2:
	var a:=_from(m)
	var b:Vector2=m.target
	match z:
		2:return a.lerp(b,minf(1.,u*1.35))+Vector2.UP*34.*maxf(0.,sin(u*1.35*PI))
		3:return a.lerp(Vector2(b.x+22.*m.facing,a.y),u)
		4:return a.lerp(b,1.-absf(u*2.-1.))
		7:return a.lerp(b,sin(u*PI))+Vector2.UP*14.*absf(sin(2.*u*PI))
		8:return a.lerp(b,u*u)
		9:return a.lerp(b,u*1.25)
		10:return a.lerp(b,minf(1.,u*1.65))
		14:return a.lerp(b,minf(1.,u*1.35))+Vector2.UP*absf(sin(u*TAU*2.))*3.
	return b


# Each hazard is a circle or capsule in world space. Impact zones must
# be visible to the caster and the target, even for delayed aftershocks.
static func hazards(z:int,m:Dictionary,u:float)->Array:
	var a:=_from(m)
	var b:Vector2=m.target
	var p:=_path(z,m,u)
	match z:
		1:return [[b,b,15.]]
		2:return [[p,p,18. if u>=.74 else 7.]]
		3:return [[p,p+Vector2.UP*5.,5.]]
		4:return [[p,p+Vector2(-m.facing*11.,-11. if u<.5 else 7.),6.]]
		5:return [[b+Vector2.DOWN*4,b+Vector2.UP*minf(49.,u*120.),7.]]
		6:
			var rows:=[]
			for j in [-1,0,1]:
				var drop:=a+(b-a).rotated(j*.37)*u
				rows.append([drop,drop,4.])
			return rows
		7:return [[p,p+Vector2.UP*14.,5.]]
		8:return [[p,p+(b-a).normalized()*10.,3.]]
		9:return [[p,p,8.]]
		10:return [[p,p,lerpf(8.,23.,smoothstep(.60,1.,u))]]
		11:
			var right:=Vector2.RIGHT*37.*(2.*u-1.)
			return [[b+right,b+right,7.],[b-right,b-right,7.]]
		12:return [[b,b,lerpf(5.,22.,u)]]
		13:
			var x:=Vector2.RIGHT*38.
			return [[b-x,b-x+Vector2.UP*46.,5.],[b,b+Vector2.UP*46.,5.],[b+x,b+x+Vector2.UP*46.,5.]]
		14:return [[p,p-(b-a).normalized()*28.,7.]]
		15:
			var toe:Vector2=b+Vector2.RIGHT*24.*m.facing*(minf(2.,floorf(u*3.))-1.)
			return [[toe,toe+Vector2.UP*27.,6.]]
		16:
			var spread:=Vector2.RIGHT*34.*sin(PI*u)
			return [[b-spread,b-spread,10.],[b+spread,b+spread,10.]]
	return []


# Scale from metres, not sprite position. Beyond the first two habitats
# an unshielded, correctly geared explorer should survive two mistakes.
static func strike_at(metres:float)->float:
	return 7.+.92*minf(metres,24.)+.25*maxf(0.,metres-24.)


static func _advance(f,m:Dictionary,z:int,u:float)->void:
	var d=f.dive
	if z in [2,4,7,9,10,14]:
		var destination:=_path(z,m,u)
		if f._free(destination) and f._visible(m.p,destination):
			m.p=destination
		else:
			_finish(f,m)
			return
	if m.struck:return
	for area in hazards(z,m,u):
		var close:=Geometry2D.get_closest_point_to_segment(d.actor,area[0],area[1])
		if d.actor.distance_squared_to(close)>pow(6.+area[2],2.):continue
		if not f._visible(_from(m),close) or not f._visible(close,d.actor):continue
		m.struck=true
		var scale:=1.
		var key:String={12:"mask",13:"rod",15:"shell"}.get(z,"")
		if key!="":scale-=.17*float(Game.s.get("protection",{}).get(key,0))
		d.hurt(roundf(strike_at(m.home.y/d.TILE)*f._difficulty*scale),m.p,name_for(z))
		d.view.burst(close,TINT[z],8,47)
		return


static func tick(f,m:Dictionary,dt:float,blocked:bool)->void:
	var d=f.dive
	m.exposed=maxf(0.,m.exposed-dt)
	if m.state=="stun":
		m.stun=maxf(0.,m.stun-dt)
		if m.stun<=0:m.state="idle"
		return
	if blocked or d.major_combat() or (m.state=="idle" and d.actor.distance_squared_to(m.home)>152.*152.):
		m.state="idle"
		m.cool=.45
		return
	var near:bool=f._target_visible(m,m.p)
	if near:f.combat=true
	if m.state=="idle":
		f._move(m,Vector2.ZERO,dt)
		if near and m.cool<=0.:_begin(f,m)
		return
	m.timer=maxf(0.,m.timer-dt)
	var z:=zone_of(m.keeper)
	if m.state=="omen":
		if m.timer>0.:return
		m.state="lunge"
		m.duration=SPAN[z]
		m.timer=m.duration
		d.view.ring(m.p,TINT[z],18,.25)
		Sound.fx("whoosh")
	if m.state=="lunge":
		_advance(f,m,z,1.-m.timer/m.duration)
		if m.timer<=0.:_finish(f,m)


static func _body(c:CanvasItem,feet:Vector2,z:int,t:float,face:int,angle:float,tint:Color)->void:
	var no:=int(IDS[z].substr(1))
	var rect:Rect2=Shapes.AREAS[no-1]
	var span:=rect.size*minf(25./rect.size.x,20./rect.size.y)
	var kind:=5 if no in Art.FIN else 0 if no in Art.VINES else 1
	Art._pose(c,{"src":rect,"size":span,"kind":kind,"step":t,"face":-face,
		"angle":angle,"no":no,"clip":1.},feet,tint)


func paint_dust(c:CanvasItem,cam:Vector2)->void:
	for trail in dust:
		var f:float=trail.age/.78
		var p:Vector2=trail.p-cam
		var tint:Color=TINT[trail.zone]
		var rise:=sin(f*PI)*9. if Game.settings.motion else 0.
		var turn:float=f*trail.facing*1.85 if Game.settings.motion else 0.
		var alpha:=1.-smoothstep(.23,.91,f)
		var fade:=Color.WHITE.lerp(tint,f)
		fade.a=alpha
		_body(c,p+Vector2(0,7.-rise),trail.zone,0.,trail.facing,turn,fade)
		if not Game.settings.motion:continue
		for j in 12:
			var arm:=Vector2.from_angle(j*2.39996+f)
			var pt:=p+arm*f*(18.+j)-Vector2.DOWN*f*16.
			c.draw_rect(Rect2(pt.round(),Vector2(1.,2.)),Color(tint,alpha))


static func _telegraph(f,c:CanvasItem,z:int,m:Dictionary,cam:Vector2,u:float)->void:
	var tint:Color=TINT[z]
	var ink:=Color("ff855d").lerp(tint,.36)
	var fade:=.32+.42*u
	var steps:=1 if z in [1,5,12,13] else 3 if z==15 else 11
	for i in steps:
		var phase:=(i+.5)/steps if steps>1 else 1.
		for area in hazards(z,m,phase):
			if not f._visible(_from(m),area[0]):continue
			var p:Vector2=area[0]-cam
			var q:Vector2=area[1]-cam
			if steps>3:
				c.draw_circle(p,1.38,Color(ink,fade))
			else:
				var r:float=area[2]
				if p!=q:c.draw_line(p,q,Color(ink,fade*.34),r*2)
				c.draw_arc(p,r,0,TAU,24,Color(ink,fade),1.)
				c.draw_arc(p,r+1.5,-PI*.5,TAU*u-PI*.5,24,Color(PALE,fade),.82)
	var mark:Vector2=m.target-cam
	for k in 4:
		var axis:=Vector2.from_angle(k*PI*.5+PI*.25)
		var pt:=mark+axis*(5.+(1.-u)*7.)
		c.draw_line(pt,pt+axis*3.,Color("ff9172"),1.4)


static func paint(f,c:CanvasItem,m:Dictionary,feet:Vector2,t:float)->void:
	var z:=zone_of(m.keeper)
	var cam:Vector2=f.dive.view.cam
	var tint:Color=TINT[z]
	var p:Vector2=m.p-cam
	var u:float=1.-m.timer/maxf(.001,m.duration)
	var angle:=sin(t*3.)*.045
	if m.state=="omen":
		_telegraph(f,c,z,m,cam,u)
		angle=-m.facing*u*.29
		Art.glow(c,p,18.,tint,.22+.23*u)
	elif m.state=="lunge":
		angle=.25*m.facing
		for area in hazards(z,m,u):
			if not f._visible(_from(m),area[0]):continue
			var a:Vector2=area[0]-cam
			var b:Vector2=area[1]-cam
			var r:float=area[2]
			Art.glow(c,a,r*2.1,tint,.50)
			if a!=b:
				c.draw_line(a,b,Color(tint,.43),r*2.)
				c.draw_line(a,b,tint,3.)
				c.draw_line(a,b,PALE,1.2)
				if z==13:
					for i in 7:
						var knot:=a.lerp(b,i/7.)+Vector2(4.*sin(i+t*54.),0.)
						c.draw_line(knot,a.lerp(b,(i+1.)/7.),PALE,1.)
			else:
				c.draw_circle(a,r,Color(tint,.34))
				c.draw_arc(a,r,0,TAU,20,tint,1.1)
				if z==1:
					for k in 6:c.draw_line(a,a+Vector2.from_angle(k*PI/3.)*r,Color(PALE,.72),.8)
				elif z==11:
					_body(c,a+Vector2.DOWN*7.,z,t,1 if a.x<m.target.x-cam.x else -1,0.,Color(tint,.68))
				elif z==12:
					for i in 6:c.draw_circle(a+Vector2.from_angle(i+t*3.)*r*.67,1.42,tint)
				elif z==16:
					c.draw_line(a,a+Vector2.from_angle(u*TAU+PI*.5)*r,PALE,1.)
	var burn:=Color(1.9,1.4,1.24) if m.hurt>0. else Color.WHITE
	_body(c,feet,z,t,m.facing,angle,burn)
	if m.exposed>0.:
		for k in 3:c.draw_circle(p+Vector2(7.*sin(t*8.+k*2.1),-14.),1.,OPEN)
