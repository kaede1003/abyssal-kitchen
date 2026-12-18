extends RefCounted
## A local-day roster, separate from combat enemies. Neither reading a slot
## nor moving the surface winch deals another day's harvest.
const Habitats=preload("res://game/field/life_habitat.gd")
const Motion=preload("res://game/field/life_motion.gd")
const Wildlife=preload("res://game/field/life_art.gd")
const Data=preload("res://game/field/records.gd")
const DISTANCE:=41.5
var actors:Array[Dictionary]=[]
var _source:WeakRef
var _world:Dictionary
var _day:Dictionary
var _climate:int


func setup(dive) -> void:
	_source=weakref(dive)
	_world=Game.s.world
	_climate=clampi(int(Game.s.get("climate",0)),0,7)
	_day=_world.get("life",{})
	var known:Dictionary=Game.s.get("book",{}).get("seen",{})
	if int(_day.get("day",-1))!=dive.cave.day or int(_day.get("planet",-1))!=dive.cave.seed_id:
		var census:=Habitats.new().reserve(dive.cave,dive.fauna.mobs,_climate,known)
		_day={"version":1,"day":dive.cave.day,"planet":dive.cave.seed_id,"roster":census,"taken":{}}
		_world["life"]=_day
	actors.clear()
	for slot in _day.roster:
		if _day.taken.has(slot.id) or _day.get("casualties",{}).has(slot.id):continue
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


func tick(dive,_dt:float) -> void:
	if dive.fauna.boss_active:return
	var time:float=dive.elapsed
	for m in actors:
		Motion.pose(dive,m,time,_climate)


func paint(c:CanvasItem,cam:Vector2,_t:float) -> void:
	var dive=_source.get_ref()
	if not dive or dive.fauna.boss_active:return
	for m in actors:
		if m.awake:Wildlife.draw(c,m,cam,dive.actor)


func _pick(dive,cell:Vector2i,interacting:bool) -> int:
	if dive.fauna.boss_active:return -1
	var near:bool=cell==dive.NONE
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
		if interacting and (d>DISTANCE*DISTANCE or not dive.rope.clear(dive.actor,m.p,Vector2.ONE*.45)):continue
		choice=j
		best=d
	return choice


func use(dive,cell:Vector2i) -> bool:
	var which:=_pick(dive,cell,true)
	if which<0:return false
	return take(dive,which,true)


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
	var head:="%s   ·   %s"%[name,m.spec.body]
	if m.kind==0:
		var warning:String=dive.flora.grove.warning(m) if "flora" in dive and dive.flora else ""
		return head+"\n"+warning+"近身采收或手动攻击  ·  "+str(m.spec.item)
	return head+"\n"+str(m.spec.habit)+"\n靠近后按 E 或左键采收  ·  "+str(m.spec.item)
