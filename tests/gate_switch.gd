extends Node
## Isolated trigger fixtures. Position, clue and final-hit setups are never
## campaign inputs. The seal, chase, retirement and save paths are real.
const Dive=preload("res://game/world/expedition.gd")
const Lab=preload("res://tests/combat_lab/trial.gd")
const DT:=1./60.
var checks:=0
var failed:=0


func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(note)


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=false
	Game.storage.folder="user://gate-switch-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	_story()
	_endless()
	_lab()
	await Sound.shutdown()
	print("GATE SWITCH · %d checks · %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))


func _attach()->Dive:
	if Game.s.phase=="base":
		Game.s.evening=false
		check(Game.start_dive(),"Launch")
	var d:=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	return d


func _place(d:Dive,p:Vector2i)->void:
	d.rope.setup(d.cave,Dive.center_of(p),Game.attr("rope"),[])
	d._update_position()


func _open(mode:String)->Dive:
	Game.new_game(mode,82345)
	Game.go("base")
	if mode=="endless":Game.s.warden="B001"
	Game.s.gear.rope=4
	Game.s.protection.bit=8
	var d:=_attach()
	var gate:=d.cave.gate
	check(gate.y==376 if mode=="story" else gate.y in range(296,417),"Expected gate depth")
	Game.s.clues=2
	_place(d,gate+Vector2i.UP)
	d.aim=Vector2.DOWN
	d._drill(2.)
	check(d.cave.tile(gate.x,gate.y)=="gate" and not d.cave.physics.released,"Locked without three clues")
	Game.s.clues=3
	_place(d,gate+Vector2i(0,5))
	d.fauna.tick(DT)
	check(not d.fauna._inside() and not d.fauna.boss_active,"Access by displacement cannot wake a sealed vault")
	_place(d,gate+Vector2i.UP)
	d._drill(2.)
	check(d.cave.physics.released and d.cave.tile(gate.x,gate.y)!="gate","Actual drill releases switch")
	for p:Vector2i in [gate,gate+Vector2i(10,5),gate+Vector2i.DOWN]:
		_place(d,p)
		d.fauna.tick(DT)
		check(not d.fauna.boss_active,"Passing the lip or outside wall "+str(p))
	_place(d,gate+Vector2i(0,5))
	check(d.fauna._inside(),"Entry after opening")
	d.cave.physics.released=false
	check(not d.fauna._inside(),"A missing tile alone is not an activation")
	d.cave.sluice.old_room=true
	check(d.fauna._inside(),"Old open vault can predate the latch")
	d.cave.sluice.old_room=false
	d.cave.physics.released=true
	d.fauna.tick(DT)
	check(d.fauna.boss_active and d.fauna.guardian.wake,"Entering the open chamber awakens the guardian")
	return d


func _story()->void:
	var d:=_open("story")
	var m:=d.fauna.guardian
	check(m.get("roving",false),"Story wyrm chases outside the vault")
	_place(d,d.cave.gate+Vector2i(13,5))
	check(d.fauna._engaged(),"Broken side doors do not end a live chase")
	_place(d,Vector2i(0,79))
	# Even on a custom shallow pursuit curve the deep gate guard holds.
	var level:=d.cave.ceiling
	d.cave.ceiling=90
	check(not d.fauna._inside(),"No chase above 80 m")
	d.cave.ceiling=level
	d.fauna.tick(DT)
	check(not d.fauna.boss_active and not m.wake and not m.roving,"Deep retreat puts the wyrm to sleep")
	_place(d,Vector2i.ZERO)
	d.fauna.tick(DT)
	check(not d.fauna.boss_active,"No surface activation")
	d.free()


func _endless()->void:
	var d:=_open("endless")
	var f:=d.fauna
	f._damage(f.guardian,31,false,true)
	var hp:int=f.guardian.hp
	check(hp<f.guardian.total,"Injury applied before retreat")
	d.sync_save()
	d.free()
	Game.finish_dive(false,Game.gate_depth()+5)
	d=_attach()
	f=d.fauna
	check(not f.boss_active and f.guardian.hp==hp,"Retreat preserves damage without a surface fight")
	_place(d,d.cave.gate+Vector2i(0,5))
	f.tick(DT)
	check(f.boss_active and f.guardian.hp==hp,"Return through the same seal, no extra keys")
	var stale:=f.packed()
	f.guardian.hp=1
	f.guardian.ward=2
	f._damage(f.guardian,31,false,true)
	check(Game.s.boss_dead and f.guardian.is_empty() and Game.count("core",true)==1,"Defeat grants one core")
	d.sync_save()
	d.free()
	Game.s.dive.foes=stale
	d=_attach()
	check(d.fauna.guardian.is_empty() and not d.fauna.boss_active,"Stale snapshot cannot revive a defeated guardian")
	d.free()
	Game.finish_dive(false,Game.gate_depth()+5)
	d=_attach()
	check(d.fauna.guardian.is_empty() and Game.count("core")==1,"No respawn or second core on a new trip")
	d.free()


func _lab()->void:
	for target in ["B001","B014"]:
		var d:=Lab.new()
		d.configure({"target":target,"count":1})
		add_child(d)
		d.fauna.tick(DT)
		check(d.cave.gate.y<80 and d.fauna.boss_active,"Laboratory fixture "+target)
		d.free()
