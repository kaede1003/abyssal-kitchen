extends Control
## Chamber, reserve and timing shared by live combat, store, loot and lab.
const Dive=preload("res://game/world/expedition.gd")
const A=preload("res://game/world/arsenal.gd")
const M=A.Magazines
const UI=preload("res://game/ui/ui.gd")
const Camp=preload("res://game/screen/camp.gd")
const Lab=preload("res://tests/combat_lab/batch.gd")
const Config=preload("res://tests/combat_lab/config.gd")
var errors:=0
var checks:=0
var folder:=""
var d
const DT:=1.0/60

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		errors+=1

func capture(label:String)->void:
	if folder.is_empty() or DisplayServer.get_name()=="headless":return
	for i in 3:await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	check(image.save_png(folder.path_join(label+".png"))==OK,"Shot "+label)

func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=false
	Game.settings.autopause=false
	Sound.set_levels(0,0,0)
	theme=UI.make_theme()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):folder=arg.trim_prefix("out=")
	if not folder.is_empty():DirAccess.make_dir_recursive_absolute(folder)
	var save_folder:="user://ammo-%s-%s"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(save_folder)
	Game.storage.folder=save_folder
	_rules()
	await _store()
	await _mission()
	_lab()
	for file in DirAccess.get_files_at(save_folder):DirAccess.remove_absolute(save_folder.path_join(file))
	DirAccess.remove_absolute(save_folder)
	await Sound.shutdown()
	print("AMMO · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))

func _rules()->void:
	Game.new_game("story")
	Game.go("base")
	var s:=Game.s
	var old:=s.duplicate(true)
	old.erase("magazines")
	check(Game.storage.write(1,old,true),"Legacy save")
	check(Game.storage.load_slot(1).magazines==M.fresh(),"Old save receives one initial allowance")
	for update in [{"loaded":7},{"reserve":-1},{"reserve":49},{"wait":-1},{"wait":2},{"reserve":2.5}]:
		var bad:=s.duplicate(true)
		bad.magazines.scatter.merge(update,true)
		check(not Game.storage.write(1,bad,true),"Invalid inventory "+str(update))
	for id in M.ORDERS:
		var spec:Dictionary=M.FEEDS[id]
		var start:int=spec.size+spec.crate
		var slot:Dictionary=s.magazines[id]
		for i in start:
			check(M.discharge(s,id),"Discharge "+id)
			if slot.wait>0:
				check(not M.discharge(s,id),"No bypass")
				M.tick(s,spec.delay)
		check(slot.loaded==0 and slot.reserve==0 and not M.discharge(s,id),"Dry chamber "+id)
		check(M.grant(s,id,1)==1 and slot.wait>0,"Empty pack receives a round")
		M.tick(s,2)
		check(slot.loaded==1 and slot.reserve==0,"Last partial refill")
	for i in 24:check(M.discharge(s,"pulse"),"Pulse consumes no shells")
	for i in 4:check(M.discharge(s,"arc"),"Arc discharge")
	check(not M.discharge(s,"arc"),"Overheat")
	M.tick(s,1.55)
	check(not M.discharge(s,"arc"),"Heat persists")
	M.tick(s,.06)
	check(s.magazines.arc.loaded==4 and s.magazines.arc.reserve==0,"Capacitor recovers")

func _store()->void:
	Game.new_game("story")
	Game.go("base")
	var camp:=Camp.new()
	UI.place(self,camp,UI.RECT)
	camp.open_book(2,"market")
	var shop=camp.overlay
	var btn=shop.confirm.find_child("Ammo_scatter",true,false)
	await capture("supply")
	check(is_instance_valid(btn) and not btn.disabled,"Shop offers shells")
	btn.pressed.emit()
	check(Game.s.credits==17 and Game.s.magazines.scatter.reserve==24,"Supply purchase")
	check(not Game.buy_ammo("lance") and Game.s.credits==17,"Insufficient credit")
	check(not Game.buy_ammo("arc"),"No sold arc charges")
	Game.give("credits",100)
	Game.s.magazines.lance.reserve=23
	var gold:int=Game.s.credits
	check(Game.buy_ammo("lance") and Game.s.credits==gold-4,"One round at proportional price")
	check(not Game.buy_ammo("lance") and Game.s.credits==gold-4,"Do not charge a full pack")
	camp.free()

func _mount()->void:
	d=Dive.new()
	d.size=UI.RECT.size
	add_child(d)
	d.set_physics_process(false)

func _mission()->void:
	Game.new_game("story")
	Game.go("base")
	check(Game.upgrade("scatter") and A.equip(Game.s,"scatter"),"First day scattergun")
	check(Game.start_dive() and not Game.buy_ammo("scatter"),"No underground purchase")
	_mount()
	d.advance(DT,0,false,false,Vector2.ZERO,Vector2.LEFT)
	var slot:Dictionary=Game.s.magazines.scatter
	check(slot.loaded==5 and slot.reserve==12,"All pellets use one shell on a miss")
	await capture("shot")
	d.reload_weapon()
	check(slot.wait>0 and slot.reserve==12,"Reload does not double spend")
	d.swap_weapon()
	for i in 42:d.advance(DT)
	d.swap_weapon()
	var remaining:float=slot.wait
	check(remaining>0 and remaining<1 and d.strike_cooldown==0,"Weapon switch preserves timer")
	d.advance(DT,0,false,false,Vector2.ZERO,Vector2.RIGHT)
	check(d.firing<=0 and slot.loaded==5,"Cannot fire during tactical reload")
	await capture("reload")
	d.sync_save()
	check(Game.storage.write(1,Game.s,true),"Mid-reload save")
	var expected:Dictionary=Game.s.magazines.duplicate(true)
	d.free()
	check(Game.read_slot(1) and Game.s.magazines==expected,"Magazines survive load")
	_mount()
	slot=Game.s.magazines.scatter
	for i in 60:d.advance(DT)
	check(slot.wait==0 and slot.loaded==6 and slot.reserve==11,"Reload settles once")
	var room:Dictionary=d.cave.sites.rooms[0]
	d.cave.sites._loot(d,room)
	check(slot.reserve==17 and Game.s.magazines.lance.reserve==9,"Chest awards both types")
	d.cave.sites._loot(d,room)
	check(slot.reserve==17,"Chest latch")
	var foe:Dictionary=d.fauna.add("crab",Vector2i(0,5))
	Game.s.stats.kills=2
	d.fauna._defeat(foe)
	check(slot.reserve==20,"Kill supplies active gun")
	d.fauna._defeat(foe)
	check(slot.reserve==20,"Enemy only pays once")
	for i in 3:
		A.fit(Game.s,"arc",[])
		d.advance(DT,0,false,false,Vector2.ZERO,Vector2.RIGHT)
		for k in 30:d.advance(DT)
	await capture("charge")
	d.free()

func _lab()->void:
	for id in M.ORDERS:
		for n in [0,2,9]:
			var c:=Config.resolve({"weapon":id,"pilot":"away","still":true,"seconds":15,"rounds":n})
			var r:=Lab.operate(self,c,true)
			check(r.shots==n and r.feed.used==n and r.feed.reserve==0 and r.feed.loaded==0,"Lab fixed ammunition "+id+" "+str(n))
			check(r.feed.cycles==maxi(0,(n-1)/int(M.FEEDS[id].size)),"Lab magazine cycles")
	check(not Config.validate({"rounds":55}).is_empty(),"Invalid inventory rejected")
	check(not Config.validate({"weapon":"lance","rounds":28}).is_empty(),"Invalid pin reserve rejected")
