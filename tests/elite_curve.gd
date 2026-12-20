extends Node
## Controlled comparison, not a campaign pilot. Isolate each landing-slope
## elite on its actual ledge with a local winch. No potions or gem effects.
## Both strategies acquire the same target each frame. Only movement differs.
const Dive=preload("res://game/world/expedition.gd")
const Elites=preload("res://game/world/dive_elites.gd")
const DT:=1./60.
const LEVELS:={26:[1,2,1],58:[2,3,3],92:[3,3,5]}
var checks:=0
var failures:=0
var verbose:=false
var d
var folder:=""
var captured:={}
var restored:={}
var measure:=false


func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var options:=OS.get_cmdline_user_args()
	verbose="--trace" in options
	measure="--measure" in options
	for arg in options:
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			folder=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(folder)
	for depth:int in LEVELS:
		var last:=INF
		for loadout in ["entry","standard","max"]:
			var idle:=await _fight(depth,loadout,false)
			var active:=await _fight(depth,loadout,true)
			if measure:continue
			check(active.win,"Mobile strategy wins at %d"%depth)
			check(idle.lost>active.lost or not idle.win,"Moving avoids injury at %d"%depth)
			check(idle.casts>0,"Stationary shots cannot skip every attack at %d"%depth)
			check(not idle.win or active.seconds<idle.seconds,"Dodge and exploit the opening at %d"%depth)
			check(active.seconds<=last,"Equipment is useful at %d"%depth)
			last=active.seconds
			if loadout=="entry" and depth>26:
				check(not idle.win,"Basic armour cannot ignore every warning at %d"%depth)
		if not measure:
			check(restored.has(str(depth)+"-windup"),"Saw a new attack at %d"%depth)
			check(restored.has(str(depth)+"-opening"),"Gained a counter window at %d"%depth)
	await Sound.shutdown()
	print("ELITE CURVE · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))


func _rise()->void:
	var jump:=InputEventKey.new()
	jump.keycode=KEY_SPACE
	jump.pressed=true
	d._unhandled_input(jump)


func _movement(m:Dictionary,origin:float)->int:
	# Crab sweeps the ground. Cross a foot-length into the mole's safe
	# gap. The golem locks on to the original angle, so step inside its fan.
	if m.state=="charge":
		if m.pattern in ["pincer","press"]:
			var gap:float=m.target.x+34*signf(m.p.x-m.target.x)-d.actor.x
			return signi(roundi(gap)) if absf(gap)>6 else 0
		if m.pattern=="spurs":
			var dx:float=m.target.x+19.5*signf(m.p.x-m.target.x)-d.actor.x
			return signi(roundi(dx)) if absf(dx)>6 else 0
		if m.timer<=.38 and d.grounded:_rise()
		if m.pattern=="kiln" and m.timer<.43:return signi(roundi(m.p.x-d.actor.x))
		return 0
	return signi(roundi(origin-d.actor.x)) if absf(origin-d.actor.x)>7 else 0


func _round_trip(m:Dictionary)->void:
	var tell:bool=m.state=="charge" and m.get("form_lines",[]).size()>0 and m.pattern in ["pincer","fault","press"]
	if not tell and m.exposed<=0.:return
	var key:=str(m.elite)+("-windup" if tell else "-opening")
	if restored.has(key):return
	var plain:Array=Game.storage._as_ints(JSON.parse_string(JSON.stringify(d.fauna.packed(),"",false,true)))
	var other:=Dive.Fauna.new()
	other.setup(d,plain,true)
	var q:Dictionary=other.mobs.front()
	check(m.pattern==q.pattern and m.state==q.state and m.hp==q.hp,"Reload the same encounter")
	check(is_equal_approx(m.timer,q.timer) and is_equal_approx(m.exposed,q.exposed),"Restore warning and opening durations")
	if tell:
		var before:Array=Elites.lanes(d.fauna,m)
		var after:Array=Elites.lanes(other,q)
		check(not before.is_empty() and before==after,"Reload preserves actual collision lanes %s → %s"%[before,after])
	restored[key]=true


func _capture(m:Dictionary)->void:
	var tag:="%s-%s-%s"%[m.elite,m.pattern,m.state]
	if m.get("exposed",0)>0:tag=str(m.elite)+"-exposed"
	elif m.state!="charge" or m.timer>.35:return
	if captured.has(tag):return
	captured[tag]=true
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()
	d.sight.project(d.view.cam)
	d.view.queue_redraw()
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(folder.path_join(tag+".png"))==OK,"Capture "+tag)


func _fight(depth:int,loadout:String,mobile:bool)->Dictionary:
	var high:=loadout=="max"
	Game.new_game("story",42)
	var gear:Array=LEVELS[depth]
	Game.s.protection={"bit":8 if high else gear[2],"lamp":3,"mask":3,"shell":3,"rod":3}
	Game.s.gear.armor=1 if loadout=="entry" else (4 if high else gear[1])
	Game.s.gear.pulse=1 if loadout=="entry" else (4 if high else gear[0])
	Game.s.gear.rope=4 if high else gear[1]
	Game.s.weapon="pulse"
	Game.go("base")
	check(Game.start_dive(),"Launch")
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	var m:Dictionary={}
	for foe in d.fauna.mobs:
		if foe.elite==depth:m=foe
	check(not m.is_empty(),"Find elite")
	d.fauna.mobs=[m]
	var p:Vector2=d.center_of(Elites.HOMES[depth][0]+Vector2i(-4,0))
	d.rope.setup(d.cave,p,Game.attr("rope"),[])
	d._update_position()
	d._reveal(d.tile_at(d.actor))
	var frames:=0
	var casts:=0
	var hp:float=d.hp
	var patterns:=[]
	var hits:=0
	while frames<60*24 and d.hp>0 and m.hp>0:
		var aim:Vector2=d.actor.direction_to(m.p-Vector2(0,4))
		var move:int=_movement(m,p.x) if mobile else 0
		var previous:String=m.state
		var life:int=m.hp
		d.advance(DT,move,false,false,Vector2.ZERO,aim)
		if m.hp<life:hits+=1
		if m.state=="strike" and previous!="strike":
			casts+=1
			patterns.append(m.pattern)
		if verbose and (previous!=m.state or frames%40==0):print(frames," ",m.state," ",m.pattern," ",d.actor-p," ",m.p-p,"  ",m.hp," ",d.hp)
		if not measure and m.hp>0:_round_trip(m)
		if not folder.is_empty():await _capture(m)
		frames+=1
	var row:={"set":loadout,"depth":depth,"gun":Game.s.gear.pulse,"armor":Game.s.gear.armor,"move":mobile,
		"seconds":snappedf(frames*DT,.01),"lost":snappedf(hp-d.hp,.01),"casts":casts,
		"patterns":patterns,"win":m.hp<=0,"target":m.hp,"hits":hits}
	print("DUEL ",JSON.stringify(row))
	d.free()
	return row
