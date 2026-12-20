extends RefCounted
## Local playtest ledger. Seconds per visit, excluding menus which stop
## the simulation, focus loss, scene changes, travel and prolonged idling.
## Input events only refresh a short countdown. Never store input or dates.
const GRACE:=20.0
const GROUPS:=["explore","combat","dinner","base"]
const LABELS:=["探索","战斗","营业","地表"]
var folder:="user://"
var _path:=""
# Diagnostics are subsets of the existing timer, never additional time.
# b0..b7 use real-time depth. Action keys separate on-site work from travel.
const BUCKETS:=["b0","b1","b2","b3","b4","b5","b6","b7"]
const REEF:=["kelp","kiln","city","king","nest"]
const WILDS:=["root","shoal","drift","crown"]
const ACTIONS:=["beacon","tow","intercept","reentry","chapter","echo"]+WILDS+REEF
const EDGES:=[20,40,65,90,110,130,160]
var _visits:Dictionary={}
var _field:Dictionary={}
var _remaining:=0.0
var _last_us:=0
var _dirty:=false
var problem:=false


static func eligible(main:Node)->bool:
	return not Game.test_mode and DisplayServer.get_name()!="headless" and not OS.has_feature("web") \
		and main.get_tree().current_scene==main and main.scene_file_path=="res://game/main.tscn"


func begin(slot:int,fresh:bool,can_write:bool=true)->void:
	suspend()
	_visits={}
	_field={}
	_dirty=fresh and can_write
	problem=not can_write
	if not can_write:
		_path=""
		return
	_path=folder.path_join("active-%d.json"%slot)
	if fresh:
		flush()
		return
	if not FileAccess.file_exists(_path):return
	var file:=FileAccess.open(_path,FileAccess.READ)
	if not file or file.get_length()>4*1024*1024:
		problem=true
		return
	var json:=JSON.new()
	if json.parse(file.get_as_text())!=OK:
		problem=true
		return
	var data:Variant=json.data
	if not data is Dictionary or data.get("version")!=1 or not data.get("visits") is Dictionary:
		problem=true
		return
	for key:String in data.visits:
		var row:Variant=data.visits[key]
		if not row is Dictionary:continue
		var clean:Dictionary={}
		for kind:String in GROUPS:
			var n:Variant=row.get(kind)
			if (n is float or n is int) and is_finite(n) and n>0:clean[kind]=n
		if not clean.is_empty():_visits[key]=clean
	if not data.get("field") is Dictionary:return
	for key in data.field:
		if not _visits.has(key) or not data.field[key] is Dictionary:continue
		var clean:={}
		for code in BUCKETS+ACTIONS:
			var n:Variant=data.field[key].get(code)
			if (n is float or n is int) and is_finite(n) and n>0:clean[code]=n
		if not clean.is_empty():_field[key]=clean


func flush()->void:
	if not _dirty or _path.is_empty():return
	# Replacement is independent of save rotation. Errors must never affect
	# the player's campaign or claim a write succeeded.
	var file:=FileAccess.open(_path+".tmp",FileAccess.WRITE)
	problem=true
	if not file:return
	file.store_string(JSON.stringify({"version":1,"visits":_visits,"field":_field},"\t"))
	file.flush()
	var ok:=file.get_error()==OK
	file.close()
	if ok and DirAccess.rename_absolute(_path+".tmp",_path)==OK:
		_dirty=false
		problem=false


func suspend()->void:
	_remaining=0.0
	_last_us=0


func listen(event:InputEvent)->void:
	if event is InputEventMouseMotion:
		if event.relative.length_squared()>=4.0:_remaining=GRACE
	elif event is InputEventJoypadMotion:
		if absf(event.axis_value)>.35:_remaining=GRACE
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		if event.is_pressed() and not event.is_echo():_remaining=GRACE


static func _key(s:Dictionary)->String:
	return "%s:%d:%d"%[s.mode,s.visited,s.seed_id]


static func operation(d)->String:
	if d.convoy.part and d.convoy.stage<3:
		if not d.convoy.part.task.is_empty():return "echo" if d.convoy.detour else ACTIONS[d.convoy.stage]
		if d.express.limit>0. and d.vel.y>0 and d.rope.length<d.express.limit and absf(d.actor.x-d.rope.anchor.x)<10.:
			return "reentry"
	if "reef" in d:
		for i in d.reef.parts:
			var task:Dictionary=d.reef.parts[i].task
			if not task.is_empty() and not task.get("returning",false):return REEF[i]
	if "wilds" in d:
		for i in d.wilds.parts:
			var active:Dictionary=d.wilds.parts[i].task
			if not active.is_empty() and not active.get("returning",false):return WILDS[i]
	for i in d.saga.parts:
		var state:Dictionary=d.saga.parts[i].task
		if not state.is_empty() and not state.get("returning",false):return "chapter"
	return ""


func tick(s:Dictionary,dt:float,kind:String,held:bool=false,depth:=-1,action:="")->void:
	if _path.is_empty() or kind not in GROUPS or dt<=0.0 or dt>1.0:
		suspend()
		return
	if held:_remaining=GRACE
	if _remaining<=0.0:return
	var row:Dictionary=_visits.get_or_add(_key(s),{})
	var elapsed:=minf(_remaining,dt)
	row[kind]=float(row.get(kind,0.0))+elapsed
	if depth>=0 and kind in ["explore","combat"]:
		var detail:Dictionary=_field.get_or_add(_key(s),{})
		var code:String=BUCKETS[EDGES.bsearch(depth,false)]
		detail[code]=float(detail.get(code,0.))+elapsed
		if action in ACTIONS:detail[action]=float(detail.get(action,0.))+elapsed
	_remaining-=elapsed
	_dirty=true


func frame(main)->void:
	if Game.test_mode or not Game.playing or main.changing or main.get_tree().paused or not main.get_window().has_focus():
		suspend()
		return
	# A fast/slow simulation or debugger stop must not scale playtime.
	var now:=Time.get_ticks_usec()
	var before:=_last_us
	_last_us=now
	if before==0:return
	var dt:=(now-before)/1000000.0
	var kind:String=main.phase
	var held:=false
	if kind=="dive":
		var d=main.screen
		if not d.card.is_empty() or d.finished or d.recovering or ("reef" in d and d.reef.performance()!=null):
			suspend()
			return
		var job:=operation(d)
		kind="combat" if job in ["intercept","king","nest"] or (job=="crown" and d.wilds.parts[3].combat()) or d.fauna.combat or d.fauna.boss_active or not d.hearth.task.is_empty() or d.firing>0 else "explore"
		# Holding a drill, movement key or trigger need not emit repeat events.
		held=d.firing>0 or d.drill_cell!=d.NONE or d.jet_held or main.pad.move.length()>.35
		if not held:
			for key in [KEY_A,KEY_D,KEY_W,KEY_S,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
				if Input.is_key_pressed(key):
					held=true
					break
		tick(Game.s,dt,kind,held,d.depth,job)
		return
	tick(Game.s,dt,kind,held)


func diagnostics(s:Dictionary)->Dictionary:
	return _field.get(_key(s),{}).duplicate()


func visit(s:Dictionary)->Dictionary:
	return _visits.get(_key(s),{}).duplicate()


static func total(row:Dictionary)->float:
	var value:=0.0
	for n in row.values():value+=n
	return value


static func duration(seconds:float)->String:
	var t:=int(seconds)
	if t<3600:return "%d 分 %02d 秒"%[t/60,t%60]
	return "%d 时 %02d 分"%[t/3600,t/60%60]


func details(s:Dictionary)->String:
	var row:=visit(s)
	var text:="本次停靠 · "+duration(total(row))
	for i in GROUPS.size():text+="\n"+LABELS[i]+"    "+duration(row.get(GROUPS[i],0.0))
	var story:=0.0
	var planet:=0.0
	for key:String in _visits:
		if key.begins_with("story:"):story+=total(_visits[key])
		if key.begins_with(s.mode+":") and key.ends_with(":"+str(s.seed_id)):planet+=total(_visits[key])
	if planet>total(row):text+="\n本星历次    "+duration(planet)
	if s.mode!="story" and story>0:text+="\n故事航程    "+duration(story)
	var field:=diagnostics(s)
	var train:=0.
	for code in ["beacon","tow","intercept","echo"]:train+=field.get(code,0.)
	if train>0:text+="\n专列现场    "+duration(train)
	var ecology:=0.
	for code in WILDS:ecology+=field.get(code,0.)
	if ecology>0:text+="\n逐潮现场    "+duration(ecology)
	var harbor:=0.
	for code in REEF:harbor+=field.get(code,0.)
	if harbor>0:text+="\n沉城现场    "+duration(harbor)
	if field.has("reentry"):text+="\n沿旧井下行    "+duration(field.reentry)
	text+="\n暂停、失焦、闲置超过 20 秒时停计。"
	if problem:text+="\n本地计时文件读写异常。"
	return text
