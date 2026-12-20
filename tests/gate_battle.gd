extends "res://tests/story_campaign.gd"
## --chapters --from=7 --checkpoints=/path --export-door=/tmp/gate.sav
## --door=/tmp/gate.sav [--stand] [--trace] [--sample=120]
## --door=/tmp/gate.sav --sample=10 --reenter plays a normal retreat,
## serves that evening, reloads the morning and descends to the same gate.
## Save a real approach from a campaign morning. No fixture equipment,
## damage callbacks, clock jumps or writes to the guardian's health.
var verbose:=false
var stand:=false
var limit:=0
var destination:=""


func _door(path:String)->bool:
	if not _check(path.is_absolute_path() and sections.first>0 and sections.resume(self),"Campaign morning for the recorded approach"):return false
	var shaft:=Dive.Caverns.vault_column(Game.cave_seed(),true)
	if not await _enter(shaft):return false
	var d=dive
	var sorted:=false
	for frame in 5400:
		if d.hp<=0 or d.fauna.boss_active or not d.card.is_empty() or d.depth>=d.cave.gate.y-2:break
		if d.hp<d.hp_max*.48 and Game.s.consumables.med>0:d.use_supply("med")
		if d.oxygen<24 and Game.s.consumables.air>0:d.use_supply("air")
		if not sorted and d.depth>=129:
			if not await _make_room(d):return false
			sorted=true
		_shaft_step(d)
	if not _check(d.hp>0 and d.depth>=d.cave.gate.y-2 and not d.fauna.boss_active,"Reach the gate before engaging"):return false
	return _export(d,path)


func _export(d,path:String)->bool:
	d.sync_save()
	if not _check(Game.storage.write(2,Game.s,true),"Save the dive at the requested frame"):return false
	if not _check(DirAccess.copy_absolute(ProjectSettings.globalize_path(Game.storage._path(2)),path)==OK,"Write the replay checkpoint"):return false
	print("GATE SAVE ",Game.s.day," ",Game.s.warden," depth ",d.depth," hp ",d.hp," oxygen ",d.oxygen," elapsed ",d.elapsed," gear ",Game.s.gear," supplies ",Game.s.consumables," at ",path)
	return true


func _campaign()->bool:
	var target:=""
	var source:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--export-door="):target=arg.trim_prefix("--export-door=")
		if arg.begins_with("--door="):source=arg.trim_prefix("--door=")
		if arg.begins_with("--sample="):limit=roundi(float(arg.trim_prefix("--sample="))/DT)
		if arg.begins_with("--export-bout="):destination=arg.trim_prefix("--export-bout=")
		if arg=="--stand":stand=true
		if arg=="--trace":verbose=true
	if not target.is_empty():return await _door(target)
	if not _check(source.is_absolute_path() and DirAccess.copy_absolute(source,ProjectSettings.globalize_path(Game.storage._path(2)))==OK,"Load the gate replay"):return false
	if not _check(Game.read_slot(2) and not Game.storage.recovered and Game.s.phase=="dive" and not Game.s.boss_dead,"Read original dive"):return false
	dive=Dive.new()
	dive.size=Vector2(1440,810)
	add_child(dive)
	dive.set_physics_process(false)
	for i in 480:
		if dive.fauna.boss_active:break
		_shaft_step(dive)
	if not _check(dive.fauna.boss_active and dive.hp>0,"Enter the actual arena"):return false
	var reenter:bool="--reenter" in OS.get_cmdline_user_args()
	if reenter and not _check(limit>0 and not stand,"Take a timed sample before the retreat"):return false
	if not await _bout(dive):return false
	return await _reenter() if reenter else true


func _reenter()->bool:
	var day:int=Game.s.day
	var shaft:int=Game.s.site_x
	var entry:Dictionary=dive.fauna.guardian
	if not _check(not Game.s.boss_dead and not entry.is_empty() and entry.hp<entry.total and Game.count("core",true)==0,"An unfinished gate grants no core"):return false
	var left:int=entry.hp
	var plates:Array=entry.get("plates",[]).duplicate()
	var maximum:int=entry.total
	_press(dive,KEY_R)
	_press(dive,KEY_ENTER)
	for tick in 90:
		dive._physics_process(DT)
		if Game.s.phase=="base":break
	dive.free()
	if not _check(Game.s.phase=="base" and Game.s.evening and not Game.s.debrief.dead and Game.count("core")==0,"Live recall before victory"):return false
	if not await _dinner() or not _save():return false
	if not _check(Game.s.day==day+1 and Game.s.world.guardian_hp==left and Game.s.world.guardian_pool==maximum,"The bill and reload keep the progress"):return false
	if not await _enter(shaft):return false
	for tick in 5400:
		if dive.fauna.boss_active or dive.hp<=0 or not dive.card.is_empty():break
		if dive.hp<dive.hp_max*.48 and Game.s.consumables.med>0:dive.use_supply("med")
		if dive.oxygen<24 and Game.s.consumables.air>0:dive.use_supply("air")
		_shaft_step(dive)
	var resumed:Dictionary=dive.fauna.guardian
	if not _check(dive.fauna.boss_active and resumed.hp==left and resumed.total==maximum and resumed.get("plates",[])==plates,"Re-engage the same damaged guardian"):return false
	print("GATE REENTRY ",JSON.stringify({"before":day,"after":Game.s.day,"well":shaft,"pool":maximum,"left":left,"plates":plates,"descent":dive.elapsed,"core":Game.count("core",true)}))
	return await _bout(dive)


func _bout(d)->bool:
	var boss:Dictionary=d.fauna.guardian
	var stats:=GateTiming.new(d)
	var start:float=d.elapsed
	var status:=""
	var wall:=Time.get_ticks_msec()
	var allotted:=limit if limit>0 else Pilot.Gate.LIMIT
	print("GATE START ",Game.s.day," warden ",Game.s.warden," hp ",stats.initial," pilot ",d.hp," air ",d.oxygen," actor ",d.actor," center ",d.center_of(d.cave.vault)," controls ","stand" if stand else "pilot")
	for frame in allotted:
		if Game.s.boss_dead or d.hp<=0 or not d.card.is_empty():break
		var next:String=boss.state+"/"+boss.pattern
		if frame%1800==0 or verbose and (frame%120==0 or next!=status):
			print("GATE ",frame," · t ",snappedf(d.elapsed-start,.01)," · ",d.actor-d.center_of(d.cave.vault)," · ",next," hp ",snappedf(d.hp,.1)," air ",snappedf(d.oxygen,.1)," boss ",boss.hp," shots ",stats.shots," hits ",stats.hits," plate ",boss.get("plates",[])," fire ",snappedf(stats.effective,.01)," timer ",snappedf(boss.timer,.01)," move ",snappedf(boss.get("press_age",0.),.01)," wall ",(Time.get_ticks_msec()-wall)/1000.)
		status=next
		stats.before(d)
		if stand:
			var shot:Vector2=d.fauna.assist(Vector2(d.facing,0)) if d.strike_cooldown<=DT else Vector2.ZERO
			d.advance(DT,0,false,false,Vector2.ZERO,shot,true)
		elif d.fauna.boss_active:Pilot.run(d,DT)
		else:_shaft_step(d)
		stats.after(d)
		if film.due(DT):await film.sample()
	var report:=stats.report(d,stand)
	print("GATE RESULT ",JSON.stringify(report))
	if not _check(stats.shots>0 and stats.damage==stats.initial-boss.hp,"Real shots reconcile to remaining health"):return false
	if stand:return _check(d.hp<=0 and not Game.s.boss_dead and report.core==0,"A stationary player does not win")
	if not destination.is_empty() and not _export(d,destination):return false
	if limit>0 and not Game.s.boss_dead:return _check(d.hp>0 and stats.damage>0 and d.elapsed-start>=limit*DT-.001,"Survive the sample and deal actual damage")
	if boss.has("gate_pool") and stats.initial==boss.total and not _check(stats.effective>=600.,"Ten minutes of confirmed gate output"):return false
	return _check(d.hp>0 and Game.s.boss_dead and report.core==1 and boss.hp==0,"One core for a surviving victory")
