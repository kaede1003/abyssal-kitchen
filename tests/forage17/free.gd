extends Node
## Several full days in one field. Only a fresh fog mask on the first day.
## No world reloads, automatic refills, gifted food or cash between outings.
const Dive:=preload("res://game/world/expedition.gd")
const Shift:=preload("res://game/food/shift.gd")
const Layers:=preload("res://game/world/habitats.gd")
const Runner:=preload("res://tests/forage17/runner.gd")
const Frontier:=preload("res://tests/forage17/frontier.gd")
const TRIPS:=4
const RELIEF:=107
var pilot:=Frontier.new()
var walked:={}
var previous:=PackedByteArray()
var trips:=[]


func _ready()->void:
	Game.test_mode=true
	Game.playing=true
	Sound.set_levels(0,0,0)
	var trace:=""
	var out:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--trace="):trace=arg.trim_prefix("--trace=")
		if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
	var path:=trace.path_join("0388-dive.json")
	var ok:=out.is_absolute_path() and FileAccess.file_exists(path)
	if ok:
		Game.s=Game.storage._as_ints(JSON.parse_string(FileAccess.get_file_as_string(path)).state)
		Game.s.world.continent.relief=RELIEF
		Game.s.world.atlas.crosscut=true
		Game._prepare_biomes()
		ok=Game.s.phase=="dive" and Game.s.world.get("seen","").is_empty() and Game.storage._valid(Game.s)
	for i in TRIPS:
		if not ok:break
		if i>0 and not _tomorrow():
			ok=false
			break
		ok=_trip()
		await get_tree().process_frame
	if ok:
		var report:={"trips":trips,"relief":RELIEF,"snapshot":FileAccess.get_sha256(path),"shaft":Game.cave_seed()}
		var f:=FileAccess.open(out,FileAccess.WRITE)
		ok=f!=null and f.store_string(JSON.stringify(report))
		if f:f.close()
	await Sound.shutdown()
	print("FREE TOURS ",trips.size()," OK ",ok)
	get_tree().quit(int(not ok))


func _tomorrow()->bool:
	if not Game.start_dinner():return false
	var shift:=Shift.new()
	if not shift.begin():return false
	for i in 1800:
		if shift.d.stage=="report":break
		shift.choose()
		shift.advance(.1)
	if shift.d.stage!="report":return false
	Game.finish_dinner(shift.d.report)
	return Game.start_dive() and Game.storage._valid(Game.s)


# One fraction per 10 m, in a 45 m swath on each side of the winch.
# No terrain lookup, no grade or object query, even for revealed rooms.
func _unknown(d,sign_x:int)->PackedFloat32Array:
	var rows:=PackedFloat32Array()
	var cap:=mini(floori(Game.attr("rope")*.85),d.field_kit.cap)
	for i in range(1+cap/10):
		var count:=0
		var fresh:=0
		for y in range(i*10+1,mini(i*10+11,d.cave.depth)):
			for dx in range(1,46):
				var x:int=Game.s.site_x+dx*sign_x
				if absi(x)>d.cave.half_width:continue
				count+=1
				if not d.seen[y*d.cave.width+x+d.cave.half_width]:fresh+=1
		rows.append(float(fresh)/maxi(1,count))
	return rows


func _key(d,key:Key)->void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=key
	d._unhandled_input(e)


func _trip()->bool:
	if not previous.is_empty() and previous!=Marshalls.base64_to_raw(Game.s.world.get("seen","")):
		push_error("Survey lost across game days")
		return false
	var d:=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_process(false)
	d.set_physics_process(false)
	pilot.depart(_unknown(d,-1),_unknown(d,1))
	var row:={"day":Game.s.day,"district":Game.s.world.district,"map":[d.cave.width,d.cave.depth],
		"planned":pilot.branch,"before":Game.s.consumables.duplicate(),"route":[]}
	var origin:int=Game.s.site_x
	var weight:=Game.attr("weight")
	var volume:=Game.attr("volume")
	var frames:=0
	var last:=Vector2i.ZERO
	print("FREE DAY ",Game.s.day," OPEN ",pilot.branch)
	while d.card.is_empty() and d.hp>0 and not d.finished:
		if d.hp<.60*d.hp_max and Game.s.consumables.med>0:d.use_supply("med")
		if d.oxygen<30 and Game.s.consumables.air>0:d.use_supply("air")
		var cell:=d.tile_at(d.actor)
		var cmd:=pilot.move(d.actor.x/d.TILE-origin-.5,d.depth,(d.rope.max_length-d.rope.length)/d.TILE,
				d.hp/d.hp_max,d.oxygen,maxf(Game.weight()/weight,Game.volume()/volume),
				Runner._score(d,cell,-1),Runner._score(d,cell,1),d.drill_part>0.,d.exposure in ["lava","swamp"])
		if cmd==Frontier.STOP:break
		var steer:=cmd if absi(cmd)==1 else 0
		var drill:=Vector2.DOWN if cmd==Frontier.DOWN else Vector2(steer,0)
		for k in 6:
			if not d.card.is_empty() or d.hp<=0:break
			d.advance(Runner.DT,steer,cmd==Frontier.DOWN or (steer!=0 and d.wet()),cmd==Frontier.REEL,drill)
			frames+=1
			var current:=d.tile_at(d.actor)
			if current.y>0 and current.y<d.cave.depth:walked[current]=true
			if current!=last:
				row.route.append([frames,current.x-origin,current.y])
				last=current
	row.why=pilot.why
	row.deep=d.deepest
	row.seconds=frames/60.
	row.after=Game.s.consumables.duplicate()
	row.hp=roundi(d.hp)
	row.oxygen=roundi(d.oxygen)
	if d.card!="death":_key(d,KEY_R)
	_key(d,KEY_ENTER)
	for i in 90:
		if d.finished:break
		d._physics_process(Runner.DT)
	var valid:bool=d.finished and Game.s.phase=="base" and Game.storage._valid(Game.s)
	if valid:
		previous=Marshalls.base64_to_raw(Game.s.world.seen)
		row.dead=Game.s.debrief.dead
		row.haul=Game.s.debrief.haul
		row.bands={}
		row.biome={}
		var field:=Game.cave_seed()
		for y in range(1,d.cave.depth):
			for x in range(-d.cave.half_width,d.cave.half_width+1):
				var seen:=int(previous[y*d.cave.width+x+d.cave.half_width]!=0)
				var stood:=int(walked.has(Vector2i(x,y)))
				_add(row.bands,y/20,seen,stood)
				_add(row.biome,Layers.zone_at(x,y,field,Game.s.climate),seen,stood)
		trips.append(row)
		print("FREE RETURN ",row.why," DEPTH ",row.deep," STEPS ",walked.size()," SURVEY ",previous.count(1)," TIME ",row.seconds)
	d.free()
	return valid


func _add(rows:Dictionary,k:int,seen:int,stood:int)->void:
	if not rows.has(k):rows[k]=[0,0,0]
	rows[k][0]+=seen
	rows[k][1]+=stood
	rows[k][2]+=1
