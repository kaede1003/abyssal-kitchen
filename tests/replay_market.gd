extends "res://tests/story_campaign.gd"
## Record a separate expedition from the rail checkpoint, optionally
## following the chapters recorded by replay_salvage.tscn.
## --chapters --checkpoints=/abs/run --from=7 --salvage=/abs/rescue.akrep --output=/abs/combined.akrep
const Gems=preload("res://game/world/gems.gd")
const Tape=preload("res://game/replay/tape.gd")
var deck:=preload("res://game/replay/capture.gd").new()


func _campaign()->bool:
	var salvage:=""
	var output:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--salvage="):salvage=arg.trim_prefix("--salvage=")
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
	if not _check(output.is_absolute_path() and not FileAccess.file_exists(output),"Need a new absolute --output"):return false
	if not _check(sections.first>0 and sections.resume(self),"Need a verified morning checkpoint"):return false
	if not await _enter(10):return false
	if not _check(deck.begin("dive"),deck.failed):return false
	var ok:=salvage.is_empty() or _prepend(salvage)
	if ok:
		deck.part.title="第%d天 · 铜矿换焰心石 · 脉冲枪镶嵌"%Game.s.day
		Game.replay_sink=deck
		ok=_trade()
		Game.replay_sink=null
	if not ok:
		deck.cancel()
		return false
	var title:="井道补给机与镶嵌台" if salvage.is_empty() else "克隆、寻回与宝石镶嵌 · 两段旅程"
	if not _check(deck.export_to(output,title),deck.failed):return false
	print("MARKET ",deck.writer.info.total," ticks · ",deck.writer.info.parts.size()," parts")
	return true


func _prepend(path:String)->bool:
	var source:=Tape.new()
	if not _check(source.open(path),source.error):return false
	for i in source.info.parts.size():
		var part:=source.get_part(i)
		if not _check(not part.is_empty(),source.error) or not _check(deck.writer.append(part),deck.writer.error):return false
	source.close()
	return true


func _button(code:Key,span:int)->void:
	# Record the actual key edges while the menu pauses field simulation.
	# Suppress duplicate high-level actions from the same input.
	Game.replay_sink=null
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		deck.event("press",[code,down,false,0])
		get_viewport().push_input(e,true)
		for i in (2 if down else span-2):deck.event("hold",[])
	Game.replay_sink=deck


func _trade()->bool:
	var d=dive
	if not _check(not d.shops.sites.is_empty() and Gems.unlocked(Game.s,"ember"),"Ember vendor unlocked"):return false
	if not _check(Game.count("ore",true)==0 and Gems.count(Game.s,"ember")==0,"No starting ore or ember"):return false
	var site:Dictionary=d.shops.sites[0]
	var target:Vector2=d.center_of(d.shops.center(site))
	for i in 1460:
		if Game.count("ore",true)>=2:break
		d.advance(DT,0,true,false,Vector2.DOWN)
	var ore:=Game.count("ore",true)
	if not _check(ore>=2,"Mine two copper ore"):return false
	for i in 1380:
		if d.shops.near(d,site):break
		var delta:Vector2=target-d.actor
		if delta.y< -17.:
			d.advance(DT,0,false,true)
			continue
		d.jet_held=delta.y< -12. and d.vel.y> -60.
		d.advance(DT,int(delta.x>10.),false,false,Vector2.RIGHT if delta.x>35. else Vector2.DOWN)
	d.jet_held=false
	if not _check(d.shops.near(d,site),"Winch up and approach the supplier"):return false
	var cash:int=Game.s.credits
	_button(KEY_E,61)
	if not _check(d.card=="shop","Open counter"):return false
	_button(KEY_UP,90)
	_button(KEY_ENTER,78)
	if not _check(Game.s.credits==cash-120 and Game.count("ore",true)==ore-2 and Gems.count(Game.s,"ember")==1,"Pay cash and ore"):return false
	_button(KEY_E,24)
	if not _check(d.card.is_empty(),"Leave counter"):return false
	_button(KEY_C,72)
	_button(KEY_X,66)
	_button(KEY_R,78)
	_button(KEY_1,132)
	if not _check(Gems.installed(Game.s,"pulse")==["ember"],"Socket the purchased ember"):return false
	_button(KEY_R,45)
	_button(KEY_SPACE,68)
	_button(KEY_X,24)
	_button(KEY_C,15)
	if not _check(d.card.is_empty(),"Close equipment"):return false
	for i in 36:d.advance(DT)
	_press(d,KEY_R)
	for i in 41:deck.event("hold",[])
	_press(d,KEY_ENTER)
	for i in 120:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	deck.part.extra["field_end"]=[d.actor.x,d.actor.y,d.hp,d.oxygen,d.elapsed]
	return _check(Game.s.phase=="base" and not Game.s.debrief.dead and Gems.installed(Game.s,"pulse")==["ember"],"Bank equipped gem")
