extends Node
## Combat and loot persistence. With --fixture use a sealed practice room
## for fast iteration. The default run additionally checks the real map,
## day rollover, landing archives and every spawned guardian coordinate.
const Dive=preload("res://game/world/expedition.gd")
const Elites=preload("res://game/world/dive_elites.gd")
const DT:=1.0/60
var d
var fails:=0
var checks:=0
var fixture:=false


func check(value:bool,note:String) -> void:
	checks+=1
	if not value:
		fails+=1
		push_error(note)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	fixture="--fixture" in OS.get_cmdline_user_args()
	if fixture:
		Game.new_scenario("story",43)
	else:
		Game.new_game("story",43)
	Game.s.gear.rope=4
	Game.s.weapon="pulse"
	Game.s.gear.pulse=2
	Game.go("base")
	check(Game.start_dive(),"Enter the new story")
	_mount()
	if fixture:
		d.fauna.mobs.clear()
		for x in range(-7,9):
			for y in range(2,8):
				d.cave._put(x,y,"bedrock" if y==7 else "air")
		Game.s.world.continent={"story":true,"version":1}
	else:
		check(d.cave.depth==400 and d.cave.width==353,"Continuous story map")
		check(d.cave.gate.y==d.cave.depth-24,"Gate belongs to the deep map")
	Game.carry("cap",999)
	var attempts:=0
	for depth in Elites.HOMES:
		if _duel(depth,false):attempts+=1
	check(attempts==3,"Three distinct first victories")
	if not fixture and attempts==3:_next_day()
	if fixture:
		Game.s.day+=1
		for depth in Elites.HOMES:_duel(depth,true)
	if is_instance_valid(d): d.free()
	await Sound.shutdown()
	print("ELITE ", "fixture" if fixture else "continent", " · ",checks," checks | ",fails," failed")
	get_tree().quit(1 if fails else 0)


func _mount()->void:
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)


func _reload()->void:
	d.rope.center=d.rope.anchor
	d.sync_save()
	var snapshot:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	check(Game.storage._valid(snapshot),"Storage accepts active elite state")
	d.free()
	Game.s=snapshot
	_mount()


func _find(depth:int)->Dictionary:
	var result:Dictionary={}
	for m in d.fauna.mobs:
		if m.get("elite",0)==depth:
			check(result.is_empty(),"No duplicate elite in a den")
			result=m
	return result


func _aim(cell: Vector2i)->void:
	d.rope.center=Dive.center_of(cell)
	d._update_position()
	d._reveal(cell)
	d.view.cam=(d.actor-Vector2(240,133)).round()


func _duel(depth:int,rematch:bool)->bool:
	var home:Vector2i=Vector2i(0,6) if fixture else Elites.HOMES[depth][0]
	var m:Dictionary=Elites.spawn(d.fauna,depth,home) if fixture else _find(depth)
	check(not m.is_empty(),"Guardian present at depth %d"%depth)
	if m.is_empty():return false
	check(Dive.tile_at(m.p)==home and d.cave.solid(home.x,home.y+1),"Guardian starts on its marked ledge")
	for x in range(home.x-4,home.x+5):
		check(not d.cave.solid(x,home.y) and not d.cave.solid(x,home.y-1),"Approach remains open")
	check(m.rematch==rematch,"Only later encounters have a passive opening")
	var inventory:=int(Game.count("carapace"))
	var part:String=Game.PARTS[depth]
	var prior:=Game.count(part)
	var expected:=prior if rematch else prior+1
	var bag:Dictionary=Game.s.bag.duplicate()
	_aim(home+Vector2i(-4,0))
	for i in 38:d.fauna.tick(DT)
	if rematch:
		check(not m.wake and m.state=="idle","A previously defeated guardian lets the player pass")
	else:
		check(m.wake and m.state=="charge" and m.pattern in Elites.SKILLS,"Distinct opening warning")
	# Shoot via actual terrain and weapon intersections. Aim directly at
	# the visible chest so this does not depend on the targeting assistant.
	var hit:Vector2=(m.p-Vector2(0,4)-d.actor).normalized()
	d.fauna.attack(hit,true,false)
	check(0<m.hp and m.hp<m.total,"Ordinary shot wounds an elite")
	var wounded:=int(m.hp)
	if not fixture and not rematch:
		_reload()
		m=_find(depth)
		check(not m.is_empty() and m.hp==wounded,"Wounds survive a real JSON round trip")
		if m.is_empty():return false
		_aim(home+Vector2i(-4,0))
	if not fixture:
		# Keep the test on its ledge. A surface winch here would cross closed rock.
		d.rope.setup(d.cave,d.actor,Game.attr("rope"),[])
		check(m.has("snare"),"The opening mark survives the reload")
		# Step along the actual landing ledge before emptying the weapon.
		for i in 20:
			if not m.has("snare"):break
			d.fauna.gate_drive=true
			d.rope.move_axis(0,1.)
			d.fauna.tick(DT)
		d.fauna.gate_drive=false
		d._update_position()
		d._reveal(d.tile_at(d.actor))
		d.view.cam=(d.actor-Vector2(240,133)).round()
		check(m.get("released",false),"Leaving the marked point breaks the shield")
	for i in 48:
		if m.hp<=0:break
		var ray:Vector2=(m.p-Vector2(0,4)-d.actor).normalized()
		d.fauna.attack(ray,true,false)
	check(m.hp==0 and _find(depth).is_empty(),"Real weapon damage defeats the elite")
	if m.hp>0:return false
	check(Game.s.world.elites.get(str(depth),-1)==Game.s.day,"Victory records today's date")
	check(Game.count("carapace")==inventory+1,"Full pack still awards the unique carapace to storage")
	check(Game.count(part)==expected,"Repair part is delivered once, only the carapace repeats")
	check(Game.s.bag.keys()==bag.keys(),"Elite material never replaces expedition cargo")
	d.fauna._defeat(m)
	Elites.reward(m)
	check(Game.count("carapace")==inventory+1 and Game.count(part)==expected,"Second callback gives no duplicates")
	if not fixture:
		_reload()
		check(_find(depth).is_empty() and Game.count("carapace")==inventory+1,"Same-day reload preserves victory and item")
	print("ELITE ",depth," ",Elites.HOMES[depth][2]," day=",Game.s.day," stock=",Game.count("carapace"))
	return true


func _next_day()->void:
	d._finish(false)
	d.free()
	check(Game.start_dinner(),"Return to the restaurant")
	Game.finish_dinner({"served":1})
	check(Game.s.day==2 and Game.s.phase=="base","A new day at the surface")
	var snapshot:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	check(Game.storage._valid(snapshot),"Surface slot validates after day transition")
	Game.s=snapshot
	check(Game.start_dive(),"Start rematches after restoring the morning")
	_mount()
	Game.carry("cap",999)
	for depth in Elites.HOMES:_duel(depth,true)
