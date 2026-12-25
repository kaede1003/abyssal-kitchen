extends RefCounted
## A local-day roster, separate from combat enemies. Neither reading a slot
## nor moving the surface winch deals another day's harvest.
const Habitats=preload("res://game/field/life_habitat.gd")
const Motion=preload("res://game/field/life_motion.gd")
const Wildlife=preload("res://game/field/life_art.gd")
const Data=preload("res://game/field/records.gd")
const Kit = preload("res://game/core/descent_kit.gd")
const DISTANCE:=41.5
var last_pick:=-1.0
var pick_point:=Vector2.ZERO
var actors:Array[Dictionary]=[]
var _source:WeakRef
var _world:Dictionary
var _day:Dictionary
var _climate:int
var _next_note:=0.0
var _next_cue:=0.0
const Native=preload("res://game/world/planet_fauna.gd")
const SPECIES:={"sun_tail":"C025","fruit_ape":"C039","skater":"C078","hound":"C108","mole":"C015","crab":"C008","bat":"C013","slime":"C052","golem":"C149"}


func setup(dive) -> void:
	_source=weakref(dive)
	_world=Game.s.world
	_climate=clampi(int(Game.s.get("climate",0)),0,7)
	_day=_world.get("life",{})
	var known:Dictionary=Game.s.get("book",{}).get("seen",{})
	var local:=Native.native(Game.s)
	if int(_day.get("day",-1))!=dive.cave.day or int(_day.get("planet",-1))!=dive.cave.seed_id:
		var census:=Habitats.new().reserve(dive.cave,dive.fauna.mobs,_climate,known,Native.NUM.get(local,0))
		_day={"version":1,"day":dive.cave.day,"planet":dive.cave.seed_id,"roster":census,"taken":{}}
		_world["life"]=_day
	actors.clear()
	for slot in _day.roster:
		if _day.taken.has(slot.id) or _day.get("casualties",{}).has(slot.id):continue
		if not local.is_empty() and slot.id==Native.SPECIES[local]:
			Native.install(dive,slot,local)
			continue
		if slot.id=="C108" and dive.cave.continental:
			dive.fauna.Hound.install(dive,slot)
			continue
		var record:=Data.row(slot.id)
		if record.is_empty():continue
		var m:=Motion.actor(slot,record)
		if m.kind==5 and not slot.has("freshwater"):
			slot.freshwater=dive.cave.tile(slot.x,slot.y)=="water"
		m.known=known.has(slot.id)
		actors.append(m)
		Motion.pose(dive,m,dive.elapsed,_climate)


# Environmental deaths never count as a harvest, a catalogue unlock
# or a combat kill. The local-day census is also used on reload.
func poisoned(index:int)->void:
	if not _day.has("casualties"):_day.casualties={}
	_day.casualties[actors[index].id]=true
	actors.remove_at(index)


func arm_lock()->float:
	return float(_day.get("arm_lock",0.0))


func lock_arm(duration:float)->void:
	_day.arm_lock=duration


func tick(dive,_dt:float) -> void:
	if _day.has("arm_lock"):
		_day.arm_lock-=_dt
		if _day.arm_lock<=0:_day.erase("arm_lock")
	var time:float=dive.elapsed
	# Test rooted specimens before the animal retreat solver. A plant
	# cannot float in mid-air if mined beneath, nor step sideways from spills.
	for j in range(actors.size()-1,-1,-1):
		var herb:=actors[j]
		if herb.kind!=0:continue
		var cell:Vector2i=herb.home
		if not dive.cave.solid(cell.x,cell.y+1):
			var center:=Vector2(cell*20)+Vector2(10,10)
			if herb.awake or dive.actor.distance_squared_to(center)<=260.0*260.0:
				destroy(dive,j,true)
			else:
				poisoned(j)
			continue
		if "flora" in dive and dive.flora:
			var liquid:String=dive.cave.tile(cell.x,cell.y)
			if liquid!="lava" and liquid!="swamp":continue
			var at:=Vector2(cell*20)+Vector2(10,20)
			var p:Vector2=dive.flora.Decay.contact(dive.cave,cell,at,herb.size.y,false)
			if not p.is_finite():continue
			poisoned(j)
			herb.awake=false
			dive.flora.decay.start(dive,p,at,herb.size.y,false,liquid=="lava",herb.no,
				Wildlife.ATLAS,herb.src,herb.size)
	if not dive.fauna.boss_active:
		for m in actors:
			Motion.pose(dive,m,time,_climate)
	if time>=_next_note and "sight" in dive:
		_next_note=time+.12
		_note_visible(dive)


# An encounter only inks a sketch. Collection credit, drops, job completion
# and medals continue to use book.seen, awarded by the actual interaction.
static func _in_view(dive,p:Vector2i)->bool:
	var field=dive.cave
	if absi(p.x)>field.half_width or p.y<0 or p.y>field.depth:return false
	var i:int=p.y*field.width+p.x+field.half_width
	return i<dive.sight.visible.size() and dive.sight.visible[i]!=0


func _note_visible(dive)->void:
	var book:Dictionary=Game.s.book
	if not book.get("encounters") is Dictionary:book.encounters={}
	var notes:Dictionary=book.encounters
	if dive.fauna.boss_active:
		notes[Game.s.warden]=true
	else:
		for m in actors:
			if m.awake and not notes.has(m.id) and _in_view(dive,dive.tile_at(m.p)):
				notes[m.id]=true
	for m in dive.fauna.mobs:
		if not SPECIES.has(m.kind) or notes.has(SPECIES[m.kind]):continue
		if _in_view(dive,dive.tile_at(m.p)):notes[SPECIES[m.kind]]=true
	if dive.cave.sites:
		var focus:Vector2i=dive.tile_at(dive.actor)
		for room in dive.cave.sites.rooms:
			if notes.has(room.id) or not room.area.grow(16).has_point(focus):continue
			for part in room.parts:
				if _in_view(dive,part.p):
					notes[room.id]=true
					break


func paint(c:CanvasItem,cam:Vector2,_t:float) -> void:
	var dive=_source.get_ref()
	if not dive or dive.fauna.boss_active:return
	for m in actors:
		if m.awake:Wildlife.draw(c,m,cam,dive.actor)


# All cave critters, moths, squirrels, and mushrooms are destructible by weapon
# attacks or drilling; no "no-damage / press E" cue is shown.
func pulse_cue(_dive,_a:Vector2,_b:Vector2)->void:
	return


func _pick(dive,cell:Vector2i,interacting:bool) -> int:
	if dive.fauna.boss_active:return -1
	var near:bool=cell==dive.NONE
	var reach:=DISTANCE+(Kit.EXTRA_REACH if interacting and Kit.current(Game.s)=="light" else 0.0)
	var best:float=INF
	var choice:=-1
	for j in actors.size():
		var m:=actors[j]
		if not m.awake:continue
		var current:Vector2i=dive.tile_at(m.p)
		if not near and current!=cell:continue
		if dive.cave.solid(current.x,current.y) or dive.cave.falling_at(current.x,current.y)!="air":continue
		var d:float=dive.actor.distance_squared_to(m.p)
		if d>=best:continue
		if interacting:
			if d>reach*reach or not dive.rope.clear(dive.actor,m.p,Vector2.ONE*.45):continue
			if d>DISTANCE*DISTANCE and not _in_view(dive,current):continue
		choice=j
		best=d
	return choice


func use(dive,cell:Vector2i) -> bool:
	var which:=_pick(dive,cell,true)
	if which<0:return false
	var target:=actors[which]
	var used:=take(dive,which,true)
	if used and Kit.current(Game.s)=="light" and _day.taken.has(target.id):
		last_pick=dive.elapsed
		pick_point=target.p
	return used


func destroy(dive,which:int,uprooted:bool=false)->bool:
	if which<0 or which>=actors.size():return false
	var m:=actors[which]
	if _day.taken.has(m.id):return false
	if not uprooted and m.kind==0 and "flora" in dive and dive.flora and dive.flora.grove.defend(dive,m):
		return true
	_day.taken[m.id]=true
	actors.remove_at(which)
	Game.observe(m.id)
	var pos:Vector2=m.p if m.p!=Vector2.ZERO else Vector2(m.home*20)+Vector2(10,12)
	if m.kind==0:
		dive.view.burst(pos,Color(m.spec.tag),10,56)
		dive.view.burst(pos,Color("ffcd76") if m.no==1 else m.light,8,44)
	dive.view.burst(pos,m.light,10,38)
	dive.view.ring(pos,m.light,16,.28)
	Sound.fx("break",clampf((pos.x-dive.actor.x)/225.0,-1.0,1.0))
	# Probabilistic physical material drop (guaranteed for active quest item or first-ever discovery!)
	var quest_need:bool=(not Game.s.quest.is_empty() and str(Game.s.quest.get("item",""))==str(m.raw))
	var seed_h:=absi(hash(Vector3i(dive.cave.seed_id,dive.cave.day*31+actors.size(),hash(str(m.id)))))
	var roll:=float(seed_h%100)/100.0
	var dropped:=false
	if quest_need or not bool(m.get("known",false)) or roll<0.82:
		dive.spawn_drop(str(m.raw),1,pos,m.light)
		dropped=true
	var bonus_roll:=float((seed_h/100)%100)/100.0
	if bonus_roll<0.26:
		var bonus_id:String="cap" if m.kind==0 else ("spice" if pos.y>760.0 else "meat")
		dive.spawn_drop(bonus_id,1,pos+Vector2(4,-3),Color("ffdb80"))
		dropped=true
	if not dropped:
		dive.hud.float_text(pos+Vector2.UP*10,"碎裂",Color("8ea8ba"))
	return true


func take(dive,which:int,collect:bool)->bool:
	var m:=actors[which]
	if _day.taken.has(m.id):return false
	if m.kind==0 and "flora" in dive and dive.flora and dive.flora.grove.defend(dive,m):
		return true
	# Commit the sample before triggering notifications and saving callbacks.
	# award routes excess weight/volume to a physical crate at this point.
	_day.taken[m.id]=true
	actors.remove_at(which)
	if collect:
		Game.observe(m.id)
		dive.award(m.raw,1,m.p)
	if m.kind==0:
		dive.view.burst(m.p,Color(m.spec.tag),9,53)
		dive.view.burst(m.p,Color("ffcd76") if m.no==1 else m.light,7,42)
	dive.view.burst(m.p,m.light,8,31)
	dive.view.ring(m.p,m.light,15,.26)
	return true


func tip(cell:Vector2i) -> String:
	var dive=_source.get_ref()
	if not dive:return ""
	var i:=_pick(dive,cell,false)
	if i<0:return ""
	var m:=actors[i]
	var name:String=m.spec.name
	if m.id in ["C008","C013","C015","C052","C149"]:name+="幼体"
	var head:="%s   %s"%[name,m.spec.body]
	if m.kind==0:
		var warning:String=dive.flora.grove.warning(m) if "flora" in dive and dive.flora else ""
		return head+"\n"+warning+"攻击或钻击破坏   概率掉落 "+str(m.spec.item)
	return head+"\n"+str(m.spec.look)+"\n攻击或钻击破坏   概率掉落材料（走近拾取）"
