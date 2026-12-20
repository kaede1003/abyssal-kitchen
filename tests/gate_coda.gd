extends "res://tests/wyrm_test.gd"
## Exercise the live gate and field defeat dispatchers at the lethal frame.
## --film with --fixed-fps 60 --write-movie yields six close-ups without HUD.
## No inherited simulation ticks or rewards are added during a close-up.
const Finale=preload("res://game/world/gate_remains.gd")
const SEQUENCE:=[9,8,14,11,15,16]
var frames:=0
var recording:=false
var lens:=Vector2.ZERO


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	recording="--film" in OS.get_cmdline_user_args()
	Sound.set_levels(0.,0.,0.)
	_deploy(true)
	if not recording:
		for n in range(1,17):
			await _shot(n,true)
			Game.settings.motion=false
			await _shot(n,true)
			Game.settings.motion=true
	else:
		await _shot(8,true)
	d.free()
	_deploy(false)
	for n in SEQUENCE:
		if n==8 and recording:continue
		await _shot(n,false)
	d.free()
	await Sound.shutdown()
	print("CODA · ",checks," checks · ",failures," failed · ",frames," frames")
	get_tree().quit(int(failures>0))


func _deploy(field:bool)->void:
	if field:
		Game.new_game("endless",43)
		Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":3}
		for id in Game.s.gear:Game.s.gear[id]=4
	else:
		Game.new_scenario("endless",43)
		Game.s.gear.rope=3
		Game.s.clues=3
		Game.s.warden="B009"
	Game.s.site_x=-10
	Game.go("base")
	check(Game.start_dive(),"Enter world")
	_mount()
	d.hud.hide()
	if field:
		for i in 1300:
			if d.depth>=16:break
			d.advance(DT,0,true,false,Vector2.DOWN)
		for i in 50:d.advance(DT)
	else:
		d.rope.center=Dive.center_of(d.cave.vault+Vector2i(1,0))
		d._update_position()


func _prepare(n:int,field:bool)->Dictionary:
	var f=d.fauna
	f.clear_aftermath()
	f.mobs.clear()
	Game.s.bag.clear()
	Game.s.boss_dead=false
	d.caches.clear()
	d.view._effects.clear()
	d.view._pieces.clear()
	var m:Dictionary
	if field:
		Game.s.tide_shell=1
		Game.s.tide_target=n
		check(d.summon_guard(),"Invoke B%03d"%n)
		if f.free_guard.active.is_empty():return {}
		m=f.free_guard.active
		for i in 74:f.free_guard.tick(f,DT,false)
	else:
		Game.s.warden="B%03d"%n
		f.wyrm=f.Wyrm.new() if n==14 else f.Wardens.new(Game.s.warden)
		m=f.add("boss",d.cave.vault)
		f.guardian=m
	f.tick(DT)
	d._update_position()
	f.aftermath.gates.cues.clear()
	d.view._effects.clear()
	d.view._pieces.clear()
	d.view._shake=0.
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()
	lens=m.p-Vector2(240,138)
	if not field:lens.y=d.view.cam.y
	if n==14:
		m.plates.fill(0)
		m.skull_hp=1
		m.ward=2
	m.hp=1
	return m


func _step()->void:
	d.elapsed+=DT
	d.fauna.tick(DT)
	d._update_position()
	d.view.tick(DT)
	if recording:
		# Follow the subject for the reel only. Preserve the live shake
		# impulse and the actual production camera for all gameplay tests.
		var focus:Vector2=lens
		if not d.fauna.aftermath.events.is_empty():
			var e:Dictionary=d.fauna.aftermath.events.back()
			focus.x=e.p.x-240.
			if e.field:focus.y=e.p.y-106.
		lens=lens.lerp(focus,.10)
		d.view.cam=(d.view.cam-d.view._focus+lens).round()
		frames+=1
		await get_tree().process_frame


func _shot(n:int,field:bool)->void:
	var f=d.fauna
	var m:=_prepare(n,field)
	if m.is_empty():return
	var death=f.aftermath
	for i in (30 if recording else 8):await _step()
	var alive:float=d.hp
	var kills:int=Game.s.stats.get("kills",0)
	Sound.set_levels(.89 if recording else 0.,0.,.85)
	m.hp=0
	f._defeat(m)
	check(not death.events.is_empty(),"Finale created")
	if death.events.is_empty():return
	var e:Dictionary=death.events.back()
	var reward:Dictionary=Game.s.bag.duplicate(true)
	f._defeat(m)
	check(e.field==field and e.code==n,"Correct pose and rig")
	check(Game.s.stats.kills==kills+1 and death.events.size()==1,"Exactly one terminal frame")
	check(Game.s.boss_dead!=field and Game.count("core",true)==int(not field),"Correct ledger")
	if field:
		check(f.free_guard.active.is_empty() and death.focus==0.,"Never lock field movement")
		check(d.view._target().distance_to(d.actor-Vector2(240,132))<178.,"Field camera stays near pilot")
		check(not f.packed().any(func(x):return x.has("field_boss")),"No dead guardian in save")
	var animated:bool=Game.settings.motion and n in Finale.Coda.BEATS
	check(e.has("echo")==animated,"Motion preference")
	if animated:
		check(Finale.Coda.BEATS[n][1] in Sound.EFFECTS and e.rock.size()==25,"Audio and terrain valid")
	var label:="FIELD" if field else "GATE"
	print(label," B%03d"%n," frame ",frames," at ",e.p-d.view.cam," floor ",e.floor-d.view.cam.y)
	for i in ceili((e.life+.18)/DT):
		await _step()
		if animated and e.age<e.life:
			check(e.echo==(e.age/e.life>=Finale.Coda.BEATS[n][0]),"Extra impact in sync")
	check(death.events.is_empty() and death.focus==0.,"No lingering effects")
	check(d.hp==alive and reward==Game.s.bag and Game.s.stats.kills==kills+1,"No damage or repeated payout")
