extends "res://tests/story_campaign.gd"
## A paired expedition. Load the same real morning twice, through the campaign
## save reader. Follow the same inputs to the fork, then make different choices.
## --chapters --convoy --crossroads --wilds --all-hands --reef --from=7 --checkpoints=/absolute/mornings --output=/absolute/Vein.akrep
const Sample=preload("res://game/world/assay.gd")
const SHAFT:=60
const FORK:=103
const EAST:=26
const PRIZES:=["crystal","chip","relic"]
var take:=preload("res://game/replay/capture.gd").new()
var branch:=false
var checkpoint:=""
var prefix:=[]
var plain:=0
var extent:=0.
var explored_before:=0


func _campaign()->bool:
	var output:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
	if not _check(output.is_absolute_path() and sections.first==7,"Specify output and morning 07"):return false
	Game.settings.motion=true
	for alternative in [false,true]:
		branch=alternative
		var ok:=await _route()
		Game.replay_sink=null
		if not ok:
			take.cancel()
			return false
	if not _check(take.export_to(output,"百米支脉"),"Publish "+take.failed):return false
	print("VEIN REEL ",take.writer.info.total," ticks · ",take.writer.info.parts.size()," scenes")
	return true


func _note(label:String,_args:Array=[])->void:
	if label!="dive":return
	if not _check(take.begin("dive"),"Begin field "+take.failed):return
	take.part.title="百米支脉 · 向东探矿" if branch else "对照 · 沿井直下"
	Game.replay_sink=take


func _show(d,key:Key,frames:int)->void:
	_press(d,key)
	for i in frames:take.event("hold",[])
	_press(d,key)


func _route()->bool:
	if not _check(sections.resume(self),"Resume genuine morning"):return false
	var assays:Dictionary=Game.s.world.atlas.get(Sample.BANK,{}).duplicate(true)
	if not branch:checkpoint=sections._identity()
	if not _check(sections._identity()==checkpoint,"Same day, state and equipment"):return false
	if not await _enter(SHAFT):return false
	var d=dive
	var start:int=d.seen.count(1)
	for i in 2500:
		if d.depth>=FORK or d.hp<=0. or not d.card.is_empty():break
		_aid(d)
		_shaft_step(d)
	if not _check(d.depth>=FORK and d.hp>0 and d.card.is_empty(),"Reach fork alive"):return false
	var history:=[take.part.ticks,take.part.events.duplicate(true),d.actor,d.hp,d.oxygen,Game.s.bag.duplicate(true)]
	if not branch:prefix=history
	if not _check(history==prefix,"Identical inputs and state at fork"):return false
	print("FORK ",d.actor," t ",d.elapsed," hp ",d.hp," haul ",Game.s.bag)
	_show(d,KEY_TAB,116)
	if branch:
		if not _follow(d):return false
		_show(d,KEY_TAB,218)
		_show(d,KEY_B,135)
	var bag:Dictionary=Game.s.bag.duplicate(true)
	var worth:=0
	var rare:=0
	for id in bag:
		if id in Game.Catalog.ITEMS:worth+=int(bag[id])*int(Game.Catalog.ITEMS[id][4])
		if id in PRIZES:rare+=int(bag[id])
	var explored:int=d.seen.count(1)-start
	print("CARGO ",bag," value ",worth," rare ",rare," seen ",explored," span ",extent)
	if not branch:
		plain=worth
		explored_before=explored
	elif not _check(extent>=20 and rare>=3 and explored>explored_before and worth>plain,"Side route reaches richer ground"):return false
	_press(d,KEY_R)
	for i in 40:take.event("hold",[])
	_press(d,KEY_ENTER)
	for i in 120:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	Game.replay_sink=null
	if not _check(Game.s.phase=="base" and not Game.s.debrief.dead and Game.s.debrief.haul==bag,"Bring back all cargo"):return false
	var awards:Dictionary=Game.s.world.atlas.get(Sample.BANK,{})
	var deep:=false
	for k in awards:
		if not assays.has(k):
			print("ASSAY ",k," ",awards[k]," bonus ",Sample.REAGENT[int(k)])
			if awards[k][1]>=95:deep=true
	if not _check(deep==branch,"New deep sample from east branch only"):return false
	take.part.extra.merge({"haul":bag,"elapsed":d.elapsed,"hp":d.hp,"depth":d.deepest,
		"field_end":[d.actor.x,d.actor.y,d.hp,d.oxygen,d.elapsed]})
	print("RETURN ",d.elapsed,"s · ",d.deepest,"m · ",d.hp," hp · ",d.oxygen," air · ",take.part.ticks)
	d.free()
	if not _check(take.seal() and take.begin("base"),"Save field "+take.failed):return false
	take.part.title="东支脉 · 样本入库" if branch else "直井 · 返航清单"
	take.part.ticks=190
	take.event("story",["dismiss"])
	take.part.ticks+=200
	return _check(take.seal(),"Save receipt "+take.failed)


func _aid(d)->void:
	if d.hp<d.hp_max*.54 and Game.s.consumables.med>0:d.use_supply("med")
	if d.oxygen<30. and Game.s.consumables.air>0:d.use_supply("air")


func _threat(d)->Vector2:
	if d.strike_cooldown>DT:return Vector2.ZERO
	var best:=INF
	var shot:=Vector2.ZERO
	for mob in d.fauna.mobs:
		if not mob.wake or mob.hp<=0 or mob.kind=="boss" and not mob.has("field_boss"):continue
		for point in d.fauna._preferred_targets(mob,true):
			var p:=Vector2(point.x,point.y)
			var distance:float=d.actor.distance_to(p)
			if distance>minf(d.weapon_stats().reach+point.z,155. if mob.kind=="boss" else 68.):continue
			if distance>=best or not d.fauna._target_visible(mob,p):continue
			best=distance
			shot=d.actor.direction_to(p)
	return shot


# Only choose ore that the live helmet lamp has revealed, with a small bias
# towards mineral samples not yet recorded in this planet's journal.
func _look(d)->Vector2i:
	var best:=-INF
	var cell:Vector2i=d.NONE
	for i in d.sight._live:
		var p:=Vector2i(i%d.cave.width-d.cave.half_width,i/d.cave.width)
		var k:String=d.cave.tile(p.x,p.y)
		if k not in PRIZES or not d.surveyed(p):continue
		var delta:Vector2=d.center_of(p)-d.actor
		if delta.x< -26 or delta.y< -55 or delta.y>68 or delta.length()>136:continue
		var bonus:=110. if Sample.district_sample(d,p,k)>0 else 0.
		var score:=float(Game.Catalog.ITEMS[k][4])+bonus-delta.length()*.6
		if score>best:
			best=score
			cell=p
	return cell


func _follow(d)->bool:
	var origin:float=(SHAFT+.5)*20.
	var target:Vector2i=d.NONE
	var expires:=0
	var avoid:={}
	for tick in 2700:
		if d.hp<=0 or not d.card.is_empty() or d.oxygen<8.:break
		_aid(d)
		var x:float=(d.actor.x-origin)/20.
		extent=maxf(extent,x)
		if tick%120==0:print("LATERAL ",tick," · ",x," · ",d.actor," · ",d.hp," · ",d.exposure," · ",d.fauna.free_guard.hint()," target ",target," · ",Game.s.bag)
		if x>=EAST and d.fauna.free_guard.active.is_empty() and Game.s.world.has(Sample.PENDING):return true
		if target!=d.NONE and (d.cave.tile(target.x,target.y) not in PRIZES or tick>=expires):
			if tick>=expires:avoid[target]=true
			target=d.NONE
		if target==d.NONE and tick%5==0:
			var found:=_look(d)
			if found!=d.NONE and not avoid.has(found):
				target=found
				expires=tick+90
		var shot:=_threat(d)
		var dir:=1
		var down:bool=d.actor.y<2090. and d.wet()
		var aim:=Vector2.RIGHT
		if down and d.actor.y<2050.:aim=Vector2(1,1).normalized()
		if target!=d.NONE:
			var delta:Vector2=d.center_of(target)-d.actor
			if absf(delta.x)<14:dir=0
			elif delta.x<0:dir=-1
			aim=delta.normalized()
			down=delta.y>15 and (d.wet() or absf(delta.x)<18)
			d.jet_held=delta.y< -24 and d.jet_fuel>.08
		elif d.depth>110 and d.jet_fuel>.15:
			d.jet_held=true
			aim=Vector2(1,-1).normalized()
		if dir and not d.rope.fits(d.actor+Vector2(dir,0)) and d.find_tile(aim)==d.NONE:
			for edge in [-8,8]:
				var p:Vector2i=d.tile_at(d.actor+Vector2(dir*7,edge))
				if d.cave.solid(p.x,p.y):
					aim=d.actor.direction_to(d.center_of(p))
					break
		d.advance(DT,dir,down,false,aim if shot.is_zero_approx() else Vector2.ZERO,shot,true)
		d.jet_held=false
	return _check(false,"Could not finish the east traverse")
