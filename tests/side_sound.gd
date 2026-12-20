extends "res://tests/side_counters.gd"
## Check actual combat callbacks against the clips entering the FX pool.
## An isolated bay keeps the check short, including the citadel's finale.
const Voice=preload("res://game/audio/side_audio.gd")
const Den=preload("res://game/world/deep_hunt.gd")
const Shrimp=preload("res://game/world/intercept_run.gd")
const Owl=preload("res://game/world/wild_crown.gd")

class Perch extends Owl:
	func visible(_d,_p:Vector2)->bool:return true

class Basin extends Bay:
	var hp:=100.
	var elapsed:=3.
	var recovering:=false
	var reef:Basin:
		get:return self

	func quake(_size)->void:pass
	func issue_ammo(_kind,_p)->void:pass
	func transfer(_d,_index)->void:pass
	func hint(_label,_seconds)->void:pass
	func _trace(p:Vector2,dir:Vector2,span:float)->Vector2:return p+dir.normalized()*span
	func weapon_stats()->Dictionary:return {"id":"pulse","ranged":true,"power":25,"reach":152.}


func _reset()->void:
	for player in Sound._voices:player.stop()
	Voice._recent.clear()


func _expect(no:int,cue:String)->void:
	var id:="S%03d_%s.ogg"%[no,cue]
	var count:=0
	for player in Sound._voices:
		if not player.playing:continue
		var path:String=player.stream.resource_path
		if path==Voice.FOLDER+id:count+=1
		check(path.begins_with(Voice.FOLDER+"S%03d_"%no),"Unexpected layer with "+id+"  "+path)
	check(count==1,"One "+id)
	_reset()


func _clips()->void:
	var paths:={}
	for no in range(1,8):
		for cue:String in Voice.CUES:
			var clip:=Voice.stream(no,cue)
			check(clip!=null,"Missing S%03d %s"%[no,cue])
			if not clip:continue
			var path:=clip.resource_path
			check(path==Voice.FOLDER+"S%03d_%s.ogg"%[no,cue] and not paths.has(path),"Exclusive "+path)
			paths[path]=true
			check(Voice.stream(no,cue)==clip and not clip.loop,"Cached one-shot "+path)
			for i in 3:Voice.play(no,cue,Vector2.RIGHT*90.,Vector2.ZERO)
			_expect(no,cue)
	check(paths.size()==49,"Seven independent banks")
	check(Voice.stream(0,"death")==null and Voice.stream(8,"attack")==null and Voice.stream(4,"unknown")==null,"Never fall back to a different boss")
	for levels in [Vector2(0.,1.),Vector2(1.,0.)]:
		Sound.set_levels(levels.x,0.,levels.y)
		Voice.play(3,"attack",Vector2.ZERO,Vector2.ZERO)
		check(Voice._recent.is_empty(),"Mute before allocating an FX slot")
	Sound.set_levels(.85,0.,1.)
	Voice.play(1,"death",Vector2.RIGHT*601.,Vector2.ZERO)
	check(Voice._recent.is_empty(),"Distant events stay silent")


func _dens(bay:Basin)->void:
	var den:=Forge.new()
	for i in 3:
		var m:={"hunt":Den.IDS[i],"hunt_type":i,"hp":0,"p":bay.actor+Vector2(80.,0.),
			"variant":0,"timer":0.,"target":bay.actor+Vector2(0.,70.),"weak":false}
		den.active=m
		match i:
			0:
				m.phase="wind"
				Den.Fight._ram(bay,m,bay,0.)
				_expect(1,"dash")
			1:
				m.phase="ebb"
				Den.Fight._bell(bay,m,bay,0.)
				_expect(2,"attack")
			2:
				m.phase="cast"
				Den.Fight._moth(bay,m,bay,0.)
				_expect(3,"attack")
		den.defeat(bay,m)
		den.defeat(bay,m)
		_expect(i+1,"death")
	var core:={"hunt":"forge","hp":0,"fins":[0,0],"p":bay.actor+Vector2.RIGHT*44.,"home":bay.actor}
	den.active=core
	den._aim(core,bay,"echo")
	_expect(4,"windup")
	core.target=bay.actor+Vector2.RIGHT*100.
	den._flash(bay,core,bay)
	_expect(4,"attack")
	den.defeat(bay,core)
	_expect(4,"death")


func _chapters(bay:Basin)->void:
	var shrimp:=Shrimp.new()
	shrimp.anchor=bay.actor
	shrimp.site={"cargo":0,"rail":0,"dock":0,"title":"pier"}
	shrimp.task={"elapsed":.1,"target":-58.,"turn":0,"hp":1}
	shrimp._launch(bay)
	_expect(5,"windup")
	shrimp._slam(bay)
	_expect(5,"impact")
	shrimp._injure(bay,bay.weapon_stats(),1,Vector2.UP,shrimp.head())
	_expect(5,"death")
	var owl:=Perch.new()
	owl.anchor=bay.actor
	owl.site={"variant":0}
	owl.task={"returning":false,"phase":"lure","span":68,"side":1,"age":.3,"rise":0,"sac":1,"crown":0}
	owl._pounce(bay)
	_expect(6,"dash")
	owl._stun(bay)
	_expect(6,"impact")
	owl.on_shot(bay,bay.actor.direction_to(owl.weak()),144.)
	_expect(6,"death")
	var king:=King.new()
	king.anchor=bay.actor
	king.site={"title":"citadel","index":3,"choices":["spare","strike"]}
	king.task={"rise":0,"age":.2,"x":60.,"side":1,"phase":"pin"}
	king._charge(bay)
	_expect(7,"dash")
	king._finish(bay,1)
	_expect(7,"death")
	King.Stage.cue(king,bay,1,2.43,2.45)
	_expect(7,"impact")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0.,0.,0.)
	Game.new_game("story")
	Sound.set_levels(.85,0.,1.)
	_reset()
	_clips()
	var bay:=Basin.new()
	_dens(bay)
	_chapters(bay)
	await Sound.shutdown()
	print("SIDE SOUND · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))
