extends Node
## Test the regular simulation's contact decisions, then optionally record
## native frames with -- --shots=/path from the balance room.
const Trial=preload("res://tests/combat_lab/trial.gd")
const Art=preload("res://game/art/impact_art.gd")
const Tricks=preload("res://game/world/beast_tricks.gd")
const DT:=1.0/60
var d
var folder:=""
var checks:=0
var failures:=0

func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		push_error(note)
		failures+=1

func _room(foe:String,weapon:="pulse",distance:=2.0)->void:
	if is_instance_valid(d):d.free()
	d=Trial.new()
	d.configure({"weapon":weapon,"target":foe,"count":1,"level":3,"distance":distance,"armor":4,"health":450})
	add_child(d)

func _capture(tag:String)->void:
	if folder.is_empty():return
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(folder.path_join(tag+".png"))==OK,"Screenshot "+tag)

func _count(style:String)->int:
	var amount:=0
	for e in d.view._effects:
		if e.kind=="impact" and e.style==style:amount+=1
	return amount

func _weapons()->void:
	for id in Art.FORCE:
		_room("golem",id,1.2 if id=="blade" else 3.25 if id=="scatter" else 5.6)
		var layer:int=d.view._weapons.get_index()
		check(d.view._hostiles.get_index()<layer and layer<d.view._pilot.get_index(),id+" hit behind pilot, over targets")
		var hp:int=d.foe.hp
		d.fauna.attack(Vector2.LEFT,id!="blade",false)
		check(_count(id)==0 and d.foe.hp==hp,id+" miss remains silent")
		d.view._effects.clear()
		d.step({"shot":d.actor.direction_to(d.foe.p)})
		check(_count(id)==1 and d.foe.hp<hp,id+" real contact produces one impulse")
		check(d.view._impulse.x>0,id+" transfer direction")
		var hits:Array=d.view._effects.filter(func(e):return e.kind=="impact")
		check(hits.size()==1 and not hits[0].critical,id+" ordinary contact")
		d.view.tick(DT)
		d.view.tick(DT)
		await _capture("hit-"+id)
		for i in 50:d.view.tick(DT)
		check(d.view._effects.is_empty() and d.view._kick.length()<.08,id+" settles")
		d.foe.exposed=.4
		d.fauna.attack(d.actor.direction_to(d.foe.p),id!="blade",false)
		hits=d.view._effects.filter(func(e):return e.kind=="impact")
		check(hits.size()==1 and hits[0].critical,id+" actual vulnerability amplifies the hit mark")
	Game.settings.motion=false
	d.fauna.attack(Vector2.RIGHT,true,false)
	d.view.tick(DT)
	check(d.view._kick.is_zero_approx() and d.view._impulse.is_zero_approx(),"Reduce motion")
	Game.settings.motion=true

func _creatures()->void:
	var names:={"crab":"pinch","mole":"heave","bat":"echo","slime":"resin","golem":"slag"}
	for id in names:
		_room(id)
		var m:Dictionary=d.foe
		m.cadence=0 if id=="golem" else 1
		d.fauna._prepare(m)
		check(m.pattern==names[id] and m.state=="charge",id+" telegraph")
		var target:Vector2=m.target
		for i in 9:d.advance(DT)
		check(m.target.is_equal_approx(target),id+" locked path")
		await _capture("warning-"+id)
		d.fauna._strike(m)
		var hp:float=d.hp
		for i in 95:
			d.advance(DT)
			if i==7:await _capture("attack-"+id)
			if m.state!="strike":break
		check(d.hp<hp,id+" connects")
		check(d.taken<=roundf(d.fauna.STATS[id][2]*d.fauna._difficulty*m.damage_scale),id+" single damage")
		check(m.state!="strike" and m.cool>0,id+" recovery")
		_room(id)
		m=d.foe
		m.cadence=0 if id=="golem" else 1
		d.fauna._prepare(m)
		d.fauna._strike(m)
		var column:Vector2i=d.tile_at(d.actor.lerp(m.p,.5))
		for y in range(column.y-2,column.y+1):d.cave._put(column.x,y,"bedrock")
		for i in 80:
			d.advance(DT)
			if m.state!="strike":break
		check(d.taken==0,id+" new cover breaks the attack")
	_room("mole")
	d.foe.cadence=1
	d.fauna._prepare(d.foe)
	var foot:Vector2i=d.tile_at(d.foe.p)
	d.cave._put(foot.x,foot.y+1,"air")
	d.advance(DT)
	check(d.foe.state=="stun","Mole loses footing")
	_room("golem")
	d.fauna._prepare(d.foe)
	d.fauna._strike(d.foe)
	var mid:Vector2i=d.tile_at(d.actor.lerp(d.foe.p,.5))
	d.cave._put(mid.x,mid.y,"water")
	d.cave.physics.liquid[mid.y*d.cave.width+d.cave.half_width+mid.x]=240
	for j in 60:
		Tricks.step(d.fauna,d.foe,DT)
		if d.foe.state!="strike":break
	check(d.taken==0 and d.foe.state!="strike","Molten projectile quenches in water")

func _guardians()->void:
	for number in range(1,17):
		if number==14:continue
		_room("B%03d"%number)
		var m:Dictionary=d.foe
		var g=d.fauna.wyrm
		g.prepare(d.fauna,m)
		var segments:int=m.lanes.size()
		g.strike(d.fauna,m)
		var style:String=Art.ELEMENT[number]
		# A shell pass and a falling ice round have physical travel time.
		# Neither may leave a stationary impact at its destination on release.
		var rolling:=m.has("carapace")
		var flying:bool=segments>0 and m.lanes[0].has("airborne")
		var splashed:=false
		if rolling:
			check(m.fired==1 and m.carapace.fold==1. and d.view._shake>0. and _count(style)==0,"Shell launch")
		elif flying:
			check(m.lanes[0].step==0. and _count(style)==0 and not d.view._effects.any(func(e):return e.kind=="ordnance"),"No early blast "+style)
		else:
			check(_count(style)>0,"Initial "+style)
		for j in ceili(m.window/DT)+2:
			m.timer=maxf(0,m.timer-DT)
			g.resolve(d.fauna,m)
			d.view.tick(DT)
			if flying and not splashed:
				splashed=d.view._effects.any(func(e):return e.kind=="ordnance")
			if j==8 and number in [2,4,5,8,10,13,15,16]:await _capture("guardian-"+style)
			if m.timer==0:break
		if rolling:
			check(m.carapace.distance>0. and m.carapace.fold==0.,"Roll followed by recovery")
			segments=1+m.carapace.pass_no
		if flying:
			check(splashed and not m.lanes.any(func(l):return l.has("airborne")),"Blast on contact "+style)
		var effects:int=d.view._effects.size()
		var taken:float=d.taken
		var position_before:Vector2=m.p
		for j in 3:g.resolve(d.fauna,m)
		check(m.fired==(1<<segments)-1 and effects==d.view._effects.size() and d.taken==taken and position_before==m.p,"No duplicate "+style)
		for i in 90:d.view.tick(DT)
		check(d.view._effects.is_empty(),style+" fades")
		# Whole guardians have their own timed finale. Only broken shell
		# plates still use a generic impact on death.
		d.fauna._defeat(m)
		var events:Array=d.fauna.aftermath.events
		check(events.size()==1 and events[0].kind=="boss" and events[0].code==number and not events[0].shell,
			style+" unique guardian finale")
		check(_count(style)==0,style+" no duplicate impact under the finale")

func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			folder=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(folder)
	await _weapons()
	await _creatures()
	await _guardians()
	d.free()
	await Sound.shutdown()
	print("IMPACT · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
