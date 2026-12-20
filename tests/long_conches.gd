extends "res://tests/story_trace.gd"
## Five expeditions from the day 27 rail checkpoint, before the final gate.
## Use --chapters --convoy --crossroads --wilds --all-hands --reef --from=7
## --checkpoints=/absolute/mornings --out=/absolute/new-directory
## Pack out/trace with story_pack. Continue long_side from out/after.
## The first three shells are already in storage. The other twelve come
## from drilling crystal seams. The story route covers B014 separately.
const SHAFTS := [120,0,-120,-80,-20]
const GUARDS := [[1,2,3],[4,5,6],[7,8,9],[10,11,12],[13,15,16]]
var outcomes:Array[Dictionary]=[]


func _campaign()->bool:
	var out:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):out=arg.trim_prefix("--out=").simplify_path()
	if not _check(out.is_absolute_path(),"Provide an absolute --out directory"):return false
	if not _check(sections.first==7 and not film.enabled and Game.replay_sink==null,"Capture from morning 07"):return false
	if not _check(sections.resume(self) and Game.s.day==27,"Day 27 story checkpoint"):return false
	dest=out.path_join("trace")
	var after:=out.path_join("after")
	var ledger:=out.path_join("ledger.json")
	if not _check(not DirAccess.dir_exists_absolute(dest) and not DirAccess.dir_exists_absolute(after)
			and not FileAccess.file_exists(ledger),"Use a fresh --out directory"):return false
	if not _check(DirAccess.make_dir_recursive_absolute(dest)==OK,"Create trace directory"):return false
	for index in SHAFTS.size():
		var ok:=await _outing(index)
		Game.replay_sink=null
		if not ok:return false
	_flush()
	if not _check(outcomes.size()==15 and Game.s.day==32,"Fifteen victories and five shifts"):return false
	if not _check(DirAccess.make_dir_recursive_absolute(after)==OK,"Create continuation directory"):return false
	sections.folder=after
	if not _check(sections.boundary(self,sections.first),"Keep chapter 7 for the next outing"):return false
	var file:=FileAccess.open(ledger,FileAccess.WRITE)
	return _check(file!=null and file.store_string(JSON.stringify(outcomes," ",false,true)),"Write fight ledger")


func _supply(d)->void:
	if d.hp<d.hp_max*.5 and Game.s.consumables.med>0:d.use_supply("med")
	if d.oxygen<28. and Game.s.consumables.air>0:d.use_supply("air")


func _shoot(d,priority:Dictionary={})->Vector2:
	if d.strike_cooldown>DT:return Vector2.ZERO
	var aim:=Vector2.ZERO
	var best:=INF
	for enemy in d.fauna.mobs:
		if not enemy.wake or enemy.hp<=0:continue
		if enemy.kind=="boss" and not enemy.has("field_boss"):continue
		for target in d.fauna._preferred_targets(enemy,true):
			var p:=Vector2(target.x,target.y)
			if not d.fauna._target_visible(enemy,p):continue
			var score:float=p.distance_to(d.actor)
			if score>d.weapon_stats().reach+target.z:continue
			if is_same(enemy,priority):score-=250.
			if score<best:
				best=score
				aim=d.actor.direction_to(p)
	return aim


func _duel(d,m:Dictionary)->bool:
	var center:float=d.actor.y
	var tick0:int=current.ticks
	var full:int=m.total
	var kills:int=Game.s.stats.get("kills",0)
	var g=d.fauna.free_guard
	if not _check(m.hp==full and full>=700 and not m.has("gate_pool") and d.combat_tuning.is_empty(),"Full field health"):return false
	for i in 3200:
		if d.hp<=0. or g.active.is_empty() or not d.card.is_empty():break
		_supply(d)
		var shot:=_shoot(d,m)
		var reel:bool=d.actor.y>center+45. or (d.climbing and d.actor.y>center-39.)
		if m.state=="charge" and m.timer<.47 and d.reflector.ready(d):_press(d,KEY_E)
		if m.state=="charge" and m.timer<.58 and d.grounded and i%8==0:_press(d,KEY_SPACE)
		d.advance(DT,0,false,reel,Vector2.ZERO,shot,not shot.is_zero_approx())
	if not _check(d.hp>0. and m.hp<=0 and g.active.is_empty() and Game.s.stats.get("kills",0)>kills,"Defeated "+m.warden):return false
	outcomes.append({"name":m.field_title,"id":m.warden,"day":Game.s.day,"dive":seq,
		"start":tick0,"end":current.ticks,"hp":full,"called":m.called,"robot":d.hp,"air":d.oxygen})
	print("FIELD ",m.warden," · ",m.field_title," · day ",Game.s.day," · ",tick0,"–",current.ticks)
	# Stay in the field through the death sequence and collect the drops.
	for j in 165:
		var shot:=_shoot(d)
		var reel:bool=d.actor.y>center+50. or (d.climbing and d.actor.y>center)
		d.advance(DT,0,false,reel,Vector2.ZERO,shot,not shot.is_zero_approx())
	return true


func _call_guard(d,number:int)->bool:
	var g=d.fauna.free_guard
	for i in 1800:
		if d.hp<=0. or not d.card.is_empty() or d.actor.y<=245.:break
		_supply(d)
		var shot:=_shoot(d)
		d.advance(DT,0,false,true,Vector2.ZERO,shot,not shot.is_zero_approx())
	if not _check(d.actor.y<=245. and g.active.is_empty(),"Reach the open shaft"):return false
	for i in 16:
		if Game.s.get("tide_target",1)==number:break
		_press(d,KEY_5)
		for k in 8:d.advance(DT)
	var shells:int=g.count()
	for i in 100:
		if not g.active.is_empty():break
		if i%10==0:_press(d,KEY_4)
		if g.active.is_empty():d.advance(DT,0,false,d.actor.y>220.)
	var id:="B%03d"%number
	if not _check(g.active.get("called",false) and g.active.warden==id and g.count()==shells-1,"Spend one conch for "+id):return false
	return _duel(d,g.active)


func _outing(index:int)->bool:
	var shaft:int=SHAFTS[index]
	var guards:Array=GUARDS[index]
	goal_no=150+guards[0]
	place="唤潮螺 · 第%d次远征"%(index+1)
	if not await _enter(shaft):return false
	var d=dive
	var g=d.fauna.free_guard
	var initial_shells:int=g.count()
	if not _check(initial_shells==(3 if index==0 else 0),"Carry shells across shifts"):return false
	for j in 3600:
		if d.hp<=0. or not d.card.is_empty() or not g.active.is_empty():break
		if d.depth>=13 and g.count()>=guards.size():break
		_supply(d)
		_shaft_step(d)
	if not _check(g.count()==guards.size() and d.depth>=13,"Drill for conches at "+str(shaft)):return false
	print("SHAFT ",shaft," · depth ",d.depth," · mined ",g.count()-initial_shells)
	for number:int in guards:
		if not _call_guard(d,number):return false
	depth_time+=d.elapsed
	var haul:Dictionary=Game.s.bag.duplicate()
	for item in haul:harvested[item]=int(harvested.get(item,0))+haul[item]
	_press(d,KEY_R)
	_press(d,KEY_ENTER)
	for i in 90:
		d._physics_process(DT)
		if Game.s.phase=="base":break
	if not _check(Game.s.phase=="base" and Game.s.evening and Game.s.debrief.haul==haul and not Game.s.debrief.dead,"Bank this trip"):return false
	_note("banked",[haul,d.hp,d.elapsed,d.deepest])
	d.free()
	if not await _dinner():return false
	return _save()
