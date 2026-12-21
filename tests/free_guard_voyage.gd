extends "res://tests/depth_events.gd"
## Record the surface descent, then two branches from one prepared deep hall.
## Only an initial checkpoint and normal input are used inside each clip.
## --export=<new absolute path.akrep> keeps the tape after verification.
## --shots=<folder> captures selected live frames with a graphics adapter.

const Capture=preload("res://game/replay/capture.gd")
const Actions=preload("res://game/replay/actions.gd")
var recorder:=Capture.new()
var destination:=""
const SHAFT:=-10
var events:={}
var expected:=[]
var history:=[]


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://voyage-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):shots=arg.trim_prefix("--shots=")
		if arg.begins_with("--export="):destination=arg.trim_prefix("--export=")
		if arg=="--trace":trace=true
	_start()
	if not shots.is_empty():DirAccess.make_dir_recursive_absolute(shots)
	await _journey()
	Game.replay_sink=null
	recorder.cancel()
	d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("ROAMING · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func _start()->void:
	Game.new_game("endless",43)
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":3,"jet":3}
	Game.s.site_x=SHAFT
	for id in Game.s.gear:Game.s.gear[id]=4
	Expedition.Arsenal.fit(Game.s,"pulse",["ward","overdrive"],4)
	Game.go("base")
	check(Game.start_dive(),"Deploy")
	mount()


func _journey()->void:
	_begin("01  ·  初获唤潮螺")
	for i in 1200:
		if d.depth>=15:break
		_step(0,true,Vector2.DOWN)
	for i in 32:_step()
	var g=d.fauna.free_guard
	check(g.count()==1,"12 m gift")
	key(KEY_4)
	check(g.active.is_empty() and g.count()==1 and d.hint_text==g.SHRINE_HINT,"Keep shell in shallows")
	for i in 75:_step()
	await photo("01-conch")
	_end()

	# Excavate an approach outside recording. Mount the saved game exactly
	# as the in-game player will, including the cable and actual rock holes.
	if not check(preload("res://tests/warden_ruin.gd").enter(d),"Reach a generated deep hall"):return
	d.sync_save()
	var checkpoint:=Game.s.duplicate(true)
	for fight in [true,false]:
		d.free()
		Game.s=checkpoint.duplicate(true)
		mount()
		g=d.fauna.free_guard
		_begin("02  ·  遗迹追猎" if fight else "03  ·  另一选择 · 甩开守卫")
		for i in 30:_step()
		if fight:
			for j in 7:
				key(KEY_5)
				for i in 7:_step()
		check(g.active.is_empty() and g.count()==1,"No surprise field guard")
		print("REQUEST ",g.selection()," at ",d.actor," depth ",d.depth)
		key(KEY_4)
		if check(not g.active.is_empty() and g.active.called and g.count()==0,"Voluntary summon"):
			if fight:await _duel()
			else:await _escape()
		_end()
	if failures==0:
		var path:=destination if not destination.is_empty() else ProjectSettings.globalize_path(Game.storage.folder.path_join("voyage.akrep"))
		if check(recorder.export_to(path,"唤潮螺 · 遗迹追猎与脱战"),recorder.failed):
			_verify(path)


func _escape()->void:
	var g=d.fauna.free_guard
	for i in 95:_step()
	for i in 230:
		_step(0,false,Vector2.ZERO,Vector2.ZERO,false,true)
		if g.active.get("field_chasing",false):break
	if not check(g.active.get("field_chasing",false),"Break contact before escaping"):return
	key(KEY_4)
	check(g.active.get("field_escape",0.)>0.,"Escape confirmation")
	for i in 32:_step(0,false,Vector2.ZERO,Vector2.ZERO,false,true)
	await photo("03-escape")
	# Wildlife may fall to environmental hazards during the flight. Only
	# compare the settlement immediately across the second button press.
	var kills:int=Game.s.stats.get("kills",0)
	var bag:Dictionary=Game.s.bag.duplicate()
	key(KEY_4)
	check(g.active.is_empty() and g.count()==0 and Game.s.stats.get("kills",0)==kills and Game.s.bag==bag,
		"Escape without loot")
	for i in 55:_step()


func _begin(title:String)->void:
	check(recorder.begin("dive"),"Capture")
	history.append([])
	recorder.part.title=title
	Game.replay_sink=recorder


func _end()->void:
	Game.replay_sink=null
	print("END ",d.actor," ",d.hp," ticks ",recorder.part.ticks," kills ",Game.s.stats.get("kills",0))
	expected.append(_result())
	check(recorder.seal(),"Seal")


func _step(move:=0,down:=false,mine:=Vector2.ZERO,shot:=Vector2.ZERO,jet:=false,reel:=false)->void:
	d.jet_held=jet
	d.advance(DT,move,down,reel,mine,shot)
	history.back().append(_sample())


func _sample()->Array:
	var g=d.fauna.free_guard
	return [d.actor,d.hp,g.count(),g.active.get("warden",""),g.active.get("p"),g.active.get("hp"),g.active.get("state")]


func _aim(boss:bool)->Vector2:
	var target:=Vector2.ZERO
	var best:=INF
	for m in d.fauna.mobs:
		if not m.wake or m.hp<=0 or (m.kind=="boss" and not m.has("field_boss")):continue
		if m.p.distance_to(d.actor)>195.:continue
		for part in d.fauna._preferred_targets(m,true):
			var p:=Vector2(part.x,part.y)
			if not d.fauna._target_visible(m,p):continue
			var score:float=d.actor.distance_to(p)
			if boss and m.has("field_boss"):score-=240.
			if score<best:
				target=d.actor.direction_to(p)
				best=score
	return target


func _duel()->void:
	var m:Dictionary=d.fauna.free_guard.active
	check(m.warden=="B008" and m.called,"Called the hart")
	print("START ",m.field_title," ",m.warden," p ",m.p," player ",d.actor," hp ",m.hp)
	var left:float=d.actor.x
	var right:=left
	var pursuit:=0.
	var walked:=0.
	events={}
	var home:Vector2=d.actor
	var side:=signi(int(home.x)-SHAFT*d.TILE)
	for i in 2400:
		if d.hp<=0 or d.fauna.free_guard.active.is_empty():break
		if d.hp<d.hp_max*.53 and i%60==0:key(KEY_1)
		var reel:bool=i>=175 and i<440 and d.actor.distance_to(home)<563.
		var jet:bool=not reel and i%173 in range(38,61)
		if not reel and i%173==28:key(KEY_SPACE)
		var move:=0
		if i>440:
			var gap:float=(d.actor.x-home.x)*side
			var destination_x:float=-135. if i%200<100 else 53.
			move=side*signi(roundi(destination_x-gap)) if absf(destination_x-gap)>11. else 0
		var attack:bool=i>=115 and not reel and (i<175 or i%112<63 or i>950)
		var shot:=_aim(true) if attack else Vector2.ZERO
		var from:Vector2=m.p
		_step(move,false,Vector2.ZERO,shot,jet,reel)
		left=minf(left,d.actor.x)
		right=maxf(right,d.actor.x)
		var tag:="02"
		if i==14:await photo(tag+"-arrival")
		if m.state=="charge" and not events.has("cast"):
			events.cast=i
			await photo(tag+"-cast")
		var gait:String=m.get("gait",{}).get("action","")
		if gait=="leap" and not events.has("leap"):
			events.leap=i
			await photo(tag+"-leap")
		if gait=="walk":walked+=m.p.distance_to(from)
		if m.field_chasing:
			pursuit+=m.p.distance_to(from)
			if pursuit>68. and not events.has("chase"):
				events.chase=i
				await photo(tag+"-chase")
			if pursuit>305. and not events.has("shaft"):
				events.shaft=i
				await photo(tag+"-shaft")
		elif events.has("chase") and not events.has("catch"):
			events.catch=i
			await photo(tag+"-catch")
		if d.suspended:events.jet=i
		if d.grounded:events.ground=i
		for b in d.fauna.mobs:
			if b.has("familiar") and not events.has("adds"):
				events.adds=i
				await photo(tag+"-adds")
		if i>150 and m.state=="charge" and d.firing>0. and m.timer<.83 and not events.has("shot"):
			events.shot=i
			await photo(tag+"-hit")
		if i>100 and m.hp>0 and m.hp*2<=m.total and not events.has("half"):
			events.half=i
			await photo(tag+"-half")
		if trace and i%48==0:
			print("t ",i," p ",d.actor.round()," hp ",d.hp," boss ",m.p.round()," ",m.hp," ",m.state," ",gait," pursuit ",pursuit)
	print("DUEL ",events," travel ",right-left," damage ",m.total-m.hp," walking ",walked," pursuit ",pursuit)
	check(m.hp<=0 and d.hp>0,"Real victory")
	check(right-left>145.,"Travel")
	check(events.has("ground") and events.has("jet") and events.has("adds"),"Movement and escorts")
	check(events.has("leap") and walked>30.,"A ground guardian runs and leaps")
	check(events.has("catch") and events.has("chase"),"Pursuit through the approach")
	for i in 110:_step()


func _result()->Array:
	var g=d.fauna.free_guard
	return [d.actor,d.hp,Game.s.stats.get("kills",0),g.count(),g.active.get("warden",""),Game.s.bag.duplicate()]


func _verify(path:String)->void:
	var tape:=Capture.Tape.new()
	if not check(tape.open(path),"Read replay"):return
	Game.replay_playing=true
	for i in expected.size():
		var clip:=tape.get_part(i)
		d.free()
		Game.s=clip.state
		Game._prepare_biomes()
		mount()
		var idx:=0
		var held:Array=[]
		check(clip.ticks==history[i].size(),"Every recorded input advances the simulation once")
		for frame in clip.ticks:
			while idx<clip.events.size() and clip.events[idx][0]==frame:
				var row:Array=clip.events[idx]
				if not Actions.valid("dive",row[1],row[2]):
					check(false,"Invalid event")
					return
				if row[1]=="d":held=row[2]
				elif row[1]=="dive":check(Expedition.Track.command(d,row[2]),"Dispatch recorded action")
				idx+=1
			Expedition.Track.step(d,held)
			if not check(_sample()==history[i][frame],"Diverged at clip %d frame %d"%[i+1,frame]):break
		print("VERIFY ",i+1," ",d.actor," ",d.hp," kills ",Game.s.stats.get("kills",0))
		check(idx==clip.events.size() and _result()==expected[i],"Same inputs, pilot, rewards and field state")
	Game.replay_playing=false
	tape.close()
