extends RefCounted
## Optional dens use ordinary rooms. Merely looting the chamber never
## starts combat. The planet's seed selects both the den and its behavior.
const Art=preload("res://game/world/deep_hunt_art.gd")
const Fight=preload("res://game/world/deep_hunt_combat.gd")
const Voice=preload("res://game/audio/side_audio.gd")
const IDS:=["ram","bell","moth"]
const TITLES:=["裂角牦王","月潮伞母","双秒蝶后"]
const TACTICS:=[
	"跃过冲锋，引它撞墙。半血后再跳过折返的地裂，追击失衡的头角。",
	"先避开近身潮爆，涨潮时进入伞下攻击。半血后跟紧移动的潮伞。",
	"跃起击碎双翼晶。避开瞄准线，趁护盾变绿反击。半血后残影会瞄准上次的落点。"]
const TRAITS:=[
	["疾冲","急折返","崩岩"],
	["涨落","逆潮","离岸流"],
	["钳形","扇射","迟爆"]]
const SPOILS:=["D079","D068","D152"]
const PRIZES:=["chip","relic","carapace"]
const REWARDS:=["模组","遗物","首领甲核"]
const TREATS:=["霜原鲜乳","银铃羽枝","延时蝶粉"]
var dens:Array=[]
var active:Dictionary={}
var ashes:Array=[]

static func routes(s:Dictionary)->Array:
	var w:Dictionary=s.get("world",{})
	if not w.get("journey",false):return []
	var sites:Dictionary=w.get("sites",{})
	var layout:Array=sites.get("layout",[])
	if layout.is_empty():return []
	var place:=int(w.get("district",0))
	var star:=int(s.seed_id)
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(star,place,778))
	var deck:=IDS.duplicate()
	if not w.get("continent",{}).get("story",false) or place>0:
		for j in range(2,0,-1):
			var pick:=rng.randi_range(0,j)
			var swap:String=deck[j]
			deck[j]=deck[pick]
			deck[pick]=swap
	var options:=[]
	for row in layout:
		if not row is Array or row.size()<4 or row[0]<=2:continue
		var room:="R%03d"%int(row[0])
		if sites.get("trail",{}).has(room):continue
		options.append(row)
	var result:=[]
	for j in 3:
		var depth:int=[35,76,115][j]+rng.randi_range(-6,6)
		var best:=[]
		var score:=INF
		for row in options:
			var gap:=absf(row[2]+6.0-depth)+rng.randf()*4.5
			if gap<score:
				score=gap
				best=row
		if best.is_empty():continue
		options.erase(best)
		var id:String=deck[j]
		var k:=IDS.find(id)
		var mark:="R%03d"%int(best[0])
		var variant:=rng.randi_range(0,2)
		var target_x:=int(best[1])+12*int(best[3])
		result.append({"id":id,"rank":j,"title":TITLES[k],"room":mark,"variant":variant,
			"x":target_x,"y":int(best[2])+6,"hint":TACTICS[k],
			"trait":TRAITS[k][variant],"reward":REWARDS[j]+" · "+TREATS[k],
			"done":w.get("hunt_marks",{}).has(id)})
	return result


func setup(f)->void:
	active={}
	dens=routes(Game.s)
	if dens.is_empty():return
	for m:Dictionary in f.mobs:
		if m.has("hunt"):
			active=m
			break


func running()->bool:
	return not active.is_empty() and active.hp>0


static func visible(d,cell:Vector2i)->bool:
	if not d.surveyed(cell):return false
	var i:int=cell.y*d.cave.width+d.cave.half_width+cell.x
	return i>=0 and i<d.sight.visible.size() and d.sight.visible[i]!=0


static func _opened(r:Dictionary)->bool:
	return r.state.get("open",false) and r.state.get("looted",false)


static func _glyph(d,r:Dictionary)->Vector2:
	# Place the seal beside, not over, the stove.
	return d.center_of(r.chest)+Vector2(-19*r.dir,-21)


func _nearest(d,at:Vector2)->Dictionary:
	for den in dens:
		if den.done:continue
		var r:Dictionary=d.hearth.rooms.get(den.room,{})
		if r.is_empty() or not visible(d,r.chest):continue
		if at.is_finite():
			if _glyph(d,r).distance_squared_to(at)>121:continue
		elif d.center_of(r.chest).distance_to(d.actor)>46:continue
		return den
	return {}


func tip(f,at:Vector2)->String:
	if dens.is_empty() or running():return ""
	var d=f.dive
	var den:=_nearest(d,at)
	if den.is_empty():return ""
	var room:Dictionary=d.hearth.rooms[den.room]
	if not _opened(room):return "巢穴封印  ·  解开机关，打开宝箱。"
	return den.title+" · "+den.trait+"  ·  N 追猎\n"+den.reward


func summon(f,at:Vector2)->bool:
	if dens.is_empty() or running() or f.boss_active:return false
	var d=f.dive
	if d.recovering or d.hp<=0.0 or not d.hearth.task.is_empty():return false
	var den:=_nearest(d,at)
	if den.is_empty():return false
	var room:Dictionary=d.hearth.rooms[den.room]
	var target:Vector2=d.center_of(room.chest)
	if not _opened(room) or d.actor.distance_to(target)>46 or not f._visible(d.actor,target):return false
	var k:=IDS.find(den.id)
	var point:=Vector2.INF
	# The ordinary hallway is reachable even if the player opened a single
	# tile path through a collapsed roof. Prefer an unobstructed high perch.
	for rise in [[0],[1,0],[2,1,0]][k]:
		for offset in [5,4,6,3,7,8,9]:
			var cell:Vector2i=room.chest-Vector2i(room.dir*offset,rise)
			var p:Vector2=d.center_of(cell)
			if d.cave.solid(cell.x,cell.y) or not f._visible(d.actor,p):continue
			if p.distance_to(d.actor)<48:continue
			point=p
			break
		if point.is_finite():break
	if not point.is_finite():
		d.hint("巢穴被遮住了  ·  凿开箱前的走廊",2.4)
		return false
	var m:Dictionary=f.add("hunt",d.tile_at(point))
	m.hunt=den.id
	m.hunt_title=den.title
	m.trait_name=den.trait
	m.hunt_hint=den.hint
	m.hunt_type=k
	m.room_id=den.room
	m.variant=den.variant
	m.wake=true
	m.p=point
	m.home=point
	m.floor_y=target.y
	m.den_x=target.x-room.dir*110.0
	m.facing=room.dir
	m.target=d.actor
	m.elapsed=0.0
	m.phase="notice"
	m.timer=.58
	m.duration=.58
	m.guard_time=0.0
	m.feral=false
	m.weak=false
	m.path_len=0.
	m.plates_den=[60,60] if k==2 else []
	m.total=roundi((234+38*den.rank)*f._difficulty)
	m.hp=m.total
	m.force=roundi((24+5*den.rank)*f._difficulty)
	active=m
	d.view.ring(point,Art.COL[k],48,.48)
	d.view.burst(point,Art.COL[k],23,61)
	d.view.quake(2.2)
	Voice.play(Voice.DENS[m.hunt],"dash",point,d.actor,-3.)
	d.hint(den.title+"   ·   "+den.trait,1.3)
	return true


func leave(f)->void:
	if active.is_empty():return
	f.dive.view.burst(active.p,Art.COL[active.hunt_type],18,50)
	f.mobs.erase(active)
	active={}


func target_parts(m:Dictionary)->Array[Vector3]:
	var parts:Array[Vector3]=[]
	if m.hunt=="moth" and not m.weak:
		for wing in 2:
			if m.plates_den[wing]<=0:continue
			var p:=Fight.crystal(m,wing)
			parts.append(Vector3(p.x,p.y,6.5))
	else:
		parts.append(Vector3(m.p.x,m.p.y,14.0))
	return parts


func damage(f,m:Dictionary,amount:int,at:Vector2,source:Vector2)->void:
	if not running() or not is_same(active,m) or not at.is_finite():return
	if not f._target_visible(m,at,source):return
	var d=f.dive
	var index:=-1
	if m.hunt=="moth" and not m.weak:
		for wing in 2:
			if m.plates_den[wing]>0 and at.distance_to(Fight.crystal(m,wing))<1.0:index=wing
		if index<0:return
	elif m.p.distance_to(at)>1.0:return
	if not Fight.can_hurt(d,m,index):
		if m.guard_time<=0:
			# The boss meter already shows the required action. Let the
			# impact flash show where the shot met the shield.
			m.guard_time=.46
			d.view.burst(at,Art.GOLD,6,30)
			d.view.ring(at,Art.GOLD,11,.16)
			Voice.play(Voice.DENS[m.hunt],"impact",at,d.actor,-5.,"armor")
		return
	var loss:=mini(m.hp,amount)
	var half:=floori(m.total*.5)
	var turning:bool=index==-1 and m.hp>half and m.hp-loss<=half
	if turning:loss=m.hp-half
	var broken:=false
	if index!=-1:
		loss=mini(loss,m.plates_den[index])
		m.plates_den[index]-=loss
		broken=m.plates_den[index]<=0
		if broken:
			m.weak=m.plates_den.count(0)==2
			if m.weak:d.hud.float_text(m.p+Vector2.UP*28,"双翼破封",Art.GOLD)
			d.view.ring(at,Art.GOLD,33,.35)
			d.view.quake(2.3)
			Voice.play(Voice.DENS[m.hunt],"break",at,d.actor,-1.)
	m.hp-=loss
	# On a shuffled star the butterfly may occupy a shallow den. Its two
	# intact crystals can then account for slightly over half its health.
	if turning or (broken and m.weak and m.hp<=half):Fight.awaken(f,m)
	m.hurt=.14
	var shade:Color=Art.COL[m.hunt_type]
	d.view.burst(at,shade,16 if broken else 6,66)
	d.hud.guardian_hit(at,loss,"",Color("f0ffe1"))
	d.view.quake(.86)
	if not broken and m.hp>0:Voice.play(Voice.DENS[m.hunt],"impact",at,d.actor,-8.,"armor")
	if m.hp<=0:f._defeat(m)


func defeat(f,m:Dictionary)->void:
	if not is_same(m,active):return
	active={}
	var d=f.dive
	var tone:Color=Art.COL[m.hunt_type]
	ashes.append({"age":0.0,"m":m.duplicate(true)})
	d.view.burst(m.p,tone,34,118)
	d.view.ring(m.p,Art.GOLD,65,.55)
	d.view.quake(3.8)
	Voice.play(Voice.DENS[m.hunt],"death",m.p,d.actor)
	var marks:Dictionary=Game.s.world.get_or_add("hunt_marks",{})
	if marks.has(m.hunt):return
	marks[m.hunt]=Game.s.day
	for den in dens:
		if m.hunt!=den.id:continue
		den.done=true
		Game.inc("kills")
		Game.inc("den_victories")
		d.issue_ammo("elite",d.actor)
		d.award(PRIZES[den.rank],1,d.actor)
		d.award(SPOILS[m.hunt_type],1,d.actor)
		Game.observe("C"+SPOILS[m.hunt_type].substr(1))
		Game.log_line("巢穴追猎 · "+den.title+"  "+den.reward)
		d.hint(den.title+"  ·  "+den.reward,2.6)
		break


func tick(f,dt:float,in_vault:bool)->void:
	for i in range(ashes.size()-1,-1,-1):
		ashes[i].age+=dt
		if ashes[i].age>=.72:ashes.remove_at(i)
	if not running():return
	var d=f.dive
	if in_vault or active.home.distance_squared_to(d.actor)>222*222 or not f.mobs.has(active):
		leave(f)
		return
	f.combat=true
	Fight.tick(f,active,dt)


func paint(f,c:CanvasItem,cam:Vector2,t:float)->void:
	if dens.is_empty():return
	var d=f.dive
	for event in ashes:Art.scatter(c,event,cam)
	if running():return
	for den in dens:
		if den.done:continue
		var r:Dictionary=d.hearth.rooms.get(den.room,{})
		if r.is_empty() or not visible(d,r.chest):continue
		if not _opened(r):continue
		Art.seal(c,_glyph(d,r)-cam,t,IDS.find(den.id))
