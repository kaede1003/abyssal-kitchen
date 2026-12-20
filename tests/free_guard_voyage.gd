extends "res://tests/depth_events.gd"
## Two dives on untouched terrain, using the normal input recorder.
## --export=<new absolute path.akrep> keeps the tape after verification.
## --shots=<folder> captures selected live frames with a graphics adapter.

const Capture=preload("res://game/replay/capture.gd")
const Actions=preload("res://game/replay/actions.gd")
var recorder:=Capture.new()
var destination:=""
var shaft:=-10
var events:={}
var expected:=[]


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
	Game.s.site_x=shaft
	for id in Game.s.gear:Game.s.gear[id]=4
	Expedition.Arsenal.fit(Game.s,"pulse",["siphon","overdrive"],3)
	Game.go("base")
	check(Game.start_dive(),"Deploy")
	mount()


func _journey()->void:
	_begin("01  ·  唤潮螺与追猎")
	for i in 600:
		if d.depth>=13:break
		_step(0,true,Vector2.DOWN)
	for i in 65:_step()
	check(d.fauna.free_guard.count()==1,"12 m gift")
	await photo("01-conch")
	for j in 7:
		key(KEY_5)
		for i in 11:_step()
	print("REQUEST ",d.fauna.free_guard.selection()," at ",d.actor)
	key(KEY_4)
	if check(not d.fauna.free_guard.active.is_empty(),"Summon"):
		await _duel(true)
	_end()
	d.free()
	shaft=40
	_start()
	for i in 1600:
		if d.depth>=31:break
		_step(0,true,Vector2.DOWN)
	for i in 1800:
		if d.elapsed>13.3:break
		_step(0,false,Vector2.ZERO,_aim(false) if d.fauna.combat else Vector2.ZERO)
	print("SECOND ",d.actor," ",d.hp," depth ",d.depth," time ",d.elapsed)
	d.sync_save()
	d.free()
	mount()
	_begin("02  ·  地下偶遇")
	for i in 250:
		if not d.fauna.free_guard.active.is_empty():break
		if i==62:key(KEY_SPACE)
		_step(-1)
	if check(not d.fauna.free_guard.active.is_empty(),"Natural"):
		await _duel(false)
	_end()
	if failures==0:
		var path:=destination if not destination.is_empty() else ProjectSettings.globalize_path(Game.storage.folder.path_join("voyage.akrep"))
		if check(recorder.export_to(path,"唤潮螺与地下偶遇"),recorder.failed):
			_verify(path)


func _begin(title:String)->void:
	check(recorder.begin("dive"),"Capture")
	recorder.part.title=title
	Game.replay_sink=recorder


func _end()->void:
	Game.replay_sink=null
	print("END ",d.actor," ",d.hp," ticks ",recorder.part.ticks," kills ",Game.s.stats.get("kills",0))
	expected.append([d.actor,d.hp,Game.s.stats.get("kills",0)])
	check(recorder.seal(),"Seal")


func _step(move:=0,down:=false,mine:=Vector2.ZERO,shot:=Vector2.ZERO,jet:=false)->void:
	d.jet_held=jet
	d.advance(DT,move,down,false,mine,shot)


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


func _duel(called:bool)->void:
	var m:Dictionary=d.fauna.free_guard.active
	check(m.called==called,"Summoned and natural encounters must stay distinct")
	print("START ",m.field_title," ",m.warden," p ",m.p," player ",d.actor," hp ",m.hp)
	var left:float=d.actor.x
	var right:=left
	var pursuit:=0.
	var walked:=0.
	events={}
	for i in 1850:
		if d.hp<=0 or d.fauna.free_guard.active.is_empty():break
		var move:=0
		var jet:=false
		if called:
			if i in [78,204,445,677,971,1126]:key(KEY_SPACE)
			move=-1 if i<52 or (i>=166 and i<236) or (i>=432 and i<770) else 1
			if i<21 or i>=52 and i<78 or i>=135 and i<166:move=0
			if i>=500 and i<618:move=1 if i<532 else 0
			if i>770:move=1 if d.actor.x<-330 else (-1 if d.actor.x>-130 else 0)
			if i>=971:move=-1 if i<1010 or i>1110 else 1
			if i>=1380:move=1 if i<1445 or i>1610 else -1
			jet=i in range(219,231) or i in range(537,554) or i in range(728,741) or i in range(980,994)
		else:
			if i in [28,155,315,450,780]:key(KEY_SPACE)
			move=1 if i>28 and i<81 or i>260 and i<416 or (i>555 and i<650) else -1
			if i>=81 and i<155:move=0
			if i>=511 and i<638:move=1 if d.actor.x<789 else (-1 if d.actor.x>808 else 0)
			jet=i in range(199,218) or i in range(454,472) or i in range(711,726)
		var attack:=i>168 and (i%103<53 or i>496)
		if called:attack=i>211 and (i%160<26 or i>1030)
		# Cut through the lower ledge after the return jump. The hart
		# can follow through the pilot's shaft or break its own opening.
		var bore:bool=called and i>=815 and i<1025 and d.actor.y<709.
		var shot:=_aim(i>295) if attack else Vector2.ZERO
		var from:Vector2=m.p
		if bore:_step(0,true,Vector2.DOWN)
		else:_step(move,false,Vector2.ZERO,shot,jet)
		left=minf(left,d.actor.x)
		right=maxf(right,d.actor.x)
		var tag:="02" if called else "03"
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
			if pursuit>(68. if called else 37.) and not events.has("chase"):
				events.chase=i
				await photo(tag+"-chase")
			if called and pursuit>305. and not events.has("shaft"):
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
	if called:
		check(events.has("leap") and walked>30.,"A ground guardian runs and leaps")
		check(events.has("catch") and events.has("shaft") and m.p.y-m.home.y>220.,"Pursuit across two ledges")
	for i in 82:_step()


func _verify(path:String)->void:
	var tape:=Capture.Tape.new()
	if not check(tape.open(path),"Read replay"):return
	Game.replay_playing=true
	for i in 2:
		var clip:=tape.get_part(i)
		d.free()
		Game.s=clip.state
		Game._prepare_biomes()
		mount()
		var idx:=0
		var held:Array=[]
		for frame in clip.ticks:
			while idx<clip.events.size() and clip.events[idx][0]==frame:
				var row:Array=clip.events[idx]
				if not Actions.valid("dive",row[1],row[2]):
					check(false,"Invalid event")
					return
				if row[1]=="d":held=row[2]
				elif row[1]=="dive":Expedition.Track.command(d,row[2])
				idx+=1
			Expedition.Track.step(d,held)
		print("VERIFY ",i+1," ",d.actor," ",d.hp," kills ",Game.s.stats.get("kills",0))
		check(d.actor==expected[i][0] and d.hp==expected[i][1] and Game.s.stats.get("kills",0)==expected[i][2],"Same end state")
	Game.replay_playing=false
	tape.close()
