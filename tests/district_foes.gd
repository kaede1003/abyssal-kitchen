extends Node
## Use a real mainland for recruitment and the normal combat range for
## reproducible dodges, environmental interruptions and mid-volley saves.
const Trial=preload("res://tests/combat_lab/trial.gd")
const Dive=preload("res://game/world/expedition.gd")
const Hunt=preload("res://game/world/district_hunters.gd")
const DT:=1.0/60.0
const THEMES:=[3,7,10]
var checks:=0
var failed:=0
var d
var folder:=""


func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(message)


func _shot(tag:String)->void:
	if folder.is_empty():return
	d.view.tick(0)
	d.view.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var pic:=get_viewport().get_texture().get_image()
	check(pic.save_png(folder.path_join(tag+".png"))==OK,"Capture "+tag)


func _start(target:String,theme:int,district:=3)->void:
	if is_instance_valid(d):d.free()
	d=Trial.new()
	d.configure({"pilot":"manual","target":target,"distance":2.0,"armor":2,"count":1})
	add_child(d)
	Game.s.world.district=district
	Game.s.world.theme=theme
	d.foe.cool=0


func _natural()->void:
	Game.new_game("story",42)
	Game.go("base")
	check(Game.start_dive(),"Morning deployment")
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	for mob in d.fauna.mobs:check(not mob.has("pack_id"),"No packs in the starting map")
	d.free()
	Game.new_game("story",42)
	Game.go("base")
	Game.s.repaired=1
	check(Game.move_district(3),"Real travel to crystal valley")
	check(Game.start_dive(),"Second field deployment")
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	check(Game.s.world.district==3 and Game.s.world.theme==10 and d.cave.seed_id==Game.cave_seed(),"Active chart drives cave and tactics")
	var n:int=d.fauna.mobs.size()
	var groups:={}
	for mob in d.fauna.mobs:
		if not mob.has("pack_id"):continue
		check(d.tile_at(mob.home).y>=21 and not mob.elite,"Starter band and den excluded")
		groups[mob.pack_id]=groups.get(mob.pack_id,0)+1
	d.sync_save()
	var snapshot:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	check(Game.storage._valid(snapshot),"District foes survive full save validation")
	d.fauna.mobs.clear()
	d.fauna.setup(d,snapshot.dive.foes,true)
	check(d.fauna.mobs.size()==n,"Reload does not increase density")
	check(not groups.is_empty(),"Mainland contains cooperating groups")
	for count in groups.values():check(count==2,"Each group has two members")
	print("District recruits ",groups.size()," groups from ",n," creatures")


func _restore()->void:
	var value:Variant=JSON.parse_string(JSON.stringify(d.fauna.packed(),"",false,true))
	var saved:Array=Game.storage._as_ints(value)
	d.fauna.mobs.clear()
	d.fauna.setup(d,saved,true)
	d.foe=d.fauna.mobs[0]


func _pair(theme:int)->Dictionary:
	_start("crab",theme)
	var wing:Dictionary=d.fauna.add("bat",d.room)
	wing.p=d.actor+Vector2(-42,-21)
	wing.home=wing.p
	# Recruit using the actual distance and obstruction rules, away from camp.
	Game.s.site_x=26
	Hunt.pair(d.fauna)
	check(wing.has("pack_id") and wing.get("pack_id")==d.foe.get("pack_id"),"Matched local companions")
	return wing


func _crew(theme:int)->void:
	var wing:=_pair(theme)
	d.fauna.tick(DT)
	check(wing.state=="charge" and d.foe.state=="charge" and wing.pattern==d.foe.pattern,"Both lock in on the same frame")
	check(wing.timer>d.foe.timer+.32 and d.foe.timer>.79,"Partner follows a readable beat later")
	if wing.state!="charge":return
	_restore()
	wing=d.fauna.mobs[1]
	check(wing.get("pack_id",-1)==d.foe.get("pack_id",-2) and d.foe.pattern in Hunt.SKILLS,"Pair identity survives reload")
	if theme==10:await _shot("pack")
	for i in 26:d.fauna.tick(DT)
	check(d.hp==d.hp_max and wing.state=="charge","Charge harmless")
	d.fauna._damage(d.foe,999,false)
	check(wing.state=="stun" and wing.exposed>1 and not wing.has("pack_id"),"Companion kill breaks follow-up")
	var before:int=wing.hp
	d.fauna._damage(wing,3,false)
	check(before-wing.hp==6,"Exposed survivor actually takes double damage")
	for i in 56:d.fauna.tick(DT)
	check(d.hp==d.hp_max,"No delayed strike after link is severed")
	wing=_pair(theme)
	d.fauna.tick(DT)
	d.foe.stun=.4
	d.foe.state="stun"
	d.fauna.tick(DT)
	check(wing.exposed>1 and wing.state=="stun","A timely parry interrupts both")
	wing=_pair(theme)
	d.cave._put(-2,d.room.y,"dense")
	d.fauna.tick(DT)
	check(wing.pattern not in Hunt.SKILLS and d.foe.pattern not in Hunt.SKILLS,"No joint attacks through a wall")


func _elite(theme:int)->void:
	_start("E026",theme,0)
	d.foe.hp=roundi(d.foe.total*.44)
	d.fauna._prepare(d.foe)
	check(d.foe.pattern=="breaker","Starter district retains familiar pattern")
	_start("E026",theme)
	d.fauna._prepare(d.foe)
	check(d.foe.pattern=="breaker","Original first phase")
	d.foe.hp=roundi(d.foe.total*.53)
	d.fauna._prepare(d.foe)
	check(d.foe.pattern==Hunt.SKILLS[Hunt.theme()] and d.foe.timer>=1,"Regional second phase")
	if d.foe.pattern not in Hunt.SKILLS:return
	var marked:=Hunt.lanes(d.fauna,d.foe)
	check(marked.size()>=2,"At least two distinct timed waves")
	for i in 32:d.fauna.tick(DT)
	check(Hunt.lanes(d.fauna,d.foe)==marked and d.hp==d.hp_max,"No live retargeting")
	await _shot("elite%d"%theme)
	_restore()
	check(Hunt.lanes(d.fauna,d.foe)==marked,"All telegraphs survive JSON")
	for i in 36:d.fauna.tick(DT)
	check(d.foe.state=="strike" and d.foe.released==1 and d.hp<d.hp_max,"First pulse lands exactly on schedule")
	var remaining:float=d.hp
	_restore()
	d.invincible=0
	for i in 70:d.fauna.tick(DT)
	check(d.foe.released==(1<<marked.size())-1 and d.hp==remaining,"No repeated damage even after recovery and reload")
	_start("E026",theme,21)
	d.foe.hp=roundi(d.foe.total*.53)
	d.fauna._prepare(d.foe)
	check(d.foe.duration>=.94 and d.foe.duration<1.1,"Deep district has shorter fair tell")
	for i in 31:d._step_body(DT,0,false,true)
	check(d.actor.distance_to(d.foe.target)>28,"Winch escapes the locked point")
	if theme==10:
		# Leave the second vertical ray as well.
		d.rope.center.x-=42
		d._update_position()
	for i in 120:
		d.fauna.tick(DT)
		if d.foe.stun>0:break
	check(d.hp==d.hp_max and d.foe.exposed>.8,"Clean evasion earns a counter window")
	_start("E026",theme)
	d.foe.hp=roundi(d.foe.total*.53)
	d.fauna._prepare(d.foe)
	d.cave._put(0,d.room.y,"dense")
	for i in 129:d.fauna.tick(DT)
	check(d.hp==d.hp_max,"Cover stops all impact")
	_start("E026",theme)
	d.foe.hp=roundi(d.foe.total*.53)
	d.fauna._prepare(d.foe)
	d.cave._put(1,d.room.y+1,"air")
	d.fauna.tick(DT)
	check(d.foe.state=="stun" and d.foe.exposed>0,"Removing footing breaks charge")


func _guard_test()->void:
	_start("E026",3,0)
	var f=d.fauna
	var foe:Dictionary=d.foe
	f._damage(foe,10,true)
	check(foe.total-foe.hp==10,"Starter field is unchanged")
	Game.s.world.district=18
	for event in [[Vector2.LEFT,true,3],[Vector2.UP,true,10],[Vector2.RIGHT,true,10],[Vector2.LEFT,false,10]]:
		var before:int=foe.hp
		var at:Vector2=foe.p+Vector2.UP*4
		f._damage(foe,10,event[1],false,not event[1],at,at+event[0]*30)
		check(before-foe.hp==event[2],"Side, high and close blade strikes bypass the frontal arc")
	foe.ground=false
	var prior:int=foe.hp
	f._damage(foe,10,true)
	check(prior-foe.hp==10,"A falling shield cannot brace")


func _guardian(theme:int)->void:
	_start("B010",theme,18)
	var f=d.fauna
	var m:Dictionary=d.foe
	f._prepare(m)
	check(not m.has("fury"),"Native first guardian volley")
	m.hp=roundi(m.total*.46)
	m.ward=2
	f._prepare(m)
	check(m.get("fury",-1)==Hunt.theme() and m.duration>=1,"Only after resonance armour breaks")
	var marked:Array=m.lanes.duplicate(true)
	check(marked.size()>=3,"Late guardian adds an extra threat")
	var first:Vector2=m.p
	for i in 41:f.tick(DT)
	check(d.hp==d.hp_max and marked==m.lanes,"Unknown motion cannot move resolved targets")
	if theme==10:await _shot("mirror")
	_restore()
	m=d.foe
	# The loader intentionally restores whole-valued doubles as integers.
	check(m.lanes.size()==marked.size(),"Guardian lane count survives reload")
	for j in marked.size():
		check(m.lanes[j].shape==marked[j].shape,"Same local attack after reload")
		for key in ["x","y","u","v","r","delay"]:
			check(is_equal_approx(float(m.lanes[j][key]),float(marked[j][key])),"Guardian lane "+key+" survives reload")
	f._strike(m)
	for i in 12:f.tick(DT)
	check(m.p.distance_to(first)>1.0,"Guardian moves along the active hit rig")
	for i in 95:f.tick(DT)
	check(d.hp<d.hp_max,"Stationary pilot hit")
	f._prepare(m)
	check(not m.has("fury") and m.pattern==f.wyrm.PATTERNS[10],"Alternates with native stage two")
	f._prepare(m)
	m.brace=true
	f._strike(m)
	var original:float=d.hp
	d.invincible=0
	for i in 92:f.tick(DT)
	check(d.hp==original and m.counter>0,"Timed guard nullifies the entire volley and exposes the boss")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for option in OS.get_cmdline_user_args():
		if option.begins_with("out=") and DisplayServer.get_name()!="headless":
			folder=option.trim_prefix("out=")
			DirAccess.make_dir_recursive_absolute(folder)
	_natural()
	_guard_test()
	for kind in THEMES:
		await _crew(kind)
		await _elite(kind)
		await _guardian(kind)
	if is_instance_valid(d):d.free()
	await Sound.shutdown()
	print("DISTRICT FOES · %d checks | %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))
