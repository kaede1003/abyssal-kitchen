extends "res://tests/hearth_access.gd"
## Isolate optional encounters from routine mining. A temporary winch,
## ordinary opened doors and high equipment are fixtures. All attacks, shots,
## movement, terrain collision and loot run through the actual expedition.
const Trials=preload("res://game/world/deep_hunt.gd")
var sweep:=false
var mode:=""
var focus:Dictionary={}
var origin:Vector2
var elapsed_frames:=0


func _init_trial(area:=0)->void:
	start_field(area)
	Game.Arsenal.fit(Game.s,"pulse",["overdrive","ward"],4)
	check(d.fauna.dens.dens.size()==3,"Three independent hunts")
	check(Trials.routes(Game.s)==d.fauna.dens.dens,"Persistent plan")
	for den in d.fauna.dens.dens:
		var chamber:Dictionary=d.hearth.rooms[den.room]
		check(chamber.origin.y>=80 and chamber.area.size.x>=14 and chamber.area.size.y>=8 and den.y==chamber.chest.y and den.y>=86,"Deep, full-size den")
		check(d.fauna.dens._glyph(d,chamber).y>=80*d.TILE,"Deep seal")


func _enter_trial(den:Dictionary,mouse:bool)->bool:
	focus=den
	hall=d.hearth.rooms[den.room]
	check(not d.fauna.call_hunt() and not hall.state.looted,"Closed den")
	_clear_path(hall,den.id)
	origin=d.actor
	var point:Vector2=d.fauna.dens._glyph(d,hall)
	check(d.fauna.dens.tip(d.fauna,point).contains(den.title),"Visible seal")
	check(not d.fauna.call_hunt(point+Vector2(100,0)),"Click must touch the seal")
	if mouse:click(point)
	else:press(KEY_N)
	check(d.fauna.hunting(),"Enter den "+den.room+" "+den.id)
	if not d.fauna.hunting():return false
	var m:Dictionary=d.fauna.dens.active
	check(m.p.y>=84*d.TILE and m.home.y>=84*d.TILE,"Perch below 80m with room for wings")
	check(m.hunt==den.id and not d.fauna.call_hunt(point) and not d.hearth.light(d),"Single encounter")
	d.advance(STEP)
	check(d.hud._has_boss() and is_same(d.hud._opponent,m),"Single health meter")
	return true


func _restore()->void:
	var m:Dictionary=d.fauna.dens.active
	var values:Dictionary=m.duplicate(true)
	var pos:Vector2=d.actor
	d.sync_save()
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Serialize live combat")
	d.free()
	_mount()
	hall=d.hearth.rooms[focus.room]
	# Temporary winches are not part of player saves.
	d.rope.setup(d.cave,origin,Game.attr("rope"),[[pos.x,pos.y]])
	d._update_position()
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()
	var restored:Dictionary=d.fauna.dens.active
	check(not restored.is_empty(),"Restored the encounter")
	if not restored.is_empty():
		check(restored.phase==values.phase and restored.hp==values.hp and restored.plates_den==values.plates_den,"No free retry")
		check(absf(restored.timer-values.timer)<.0001 and restored.p.distance_to(values.p)<.01,"Restore attack tick")


func _attack(m:Dictionary,idle:bool)->void:
	var turn:=0
	var aim:Vector2=d.actor.direction_to(m.p)
	var dist:float=m.p.distance_to(d.actor)
	if idle:aim=d.fauna.assist(-Vector2.RIGHT*hall.dir)
	else:
		match m.hunt:
			"ram":
				if m.phase in ["dazed","wind"]:
					var to:float=m.den_x+hall.dir*56
					if m.round==1 and m.phase=="wind":to=origin.x
					turn=signi(roundi(to-d.actor.x)) if absf(to-d.actor.x)>5 else 0
				if m.phase=="wind" and m.timer<.13 and d.grounded:press(KEY_SPACE)
				if m.phase=="recoil" and m.timer<.24 and d.grounded:press(KEY_SPACE)
			"bell":
				var to:float=m.p.x+hall.dir*(14 if m.phase=="flow" and m.weak else 75)
				turn=signi(roundi(to-d.actor.x)) if absf(to-d.actor.x)>6 else 0
			"moth":
				if not m.weak:
					var high:bool=m.plates_den[0]<=0
					if high and d.grounded:press(KEY_SPACE)
					var wing:=Trials.Fight.crystal(m,int(high))
					aim=d.actor.direction_to(wing)
					if high and d.actor.y>m.floor_y-19:aim=Vector2.ZERO
				if m.phase=="cast" and m.timer<.35 and d.grounded:press(KEY_SPACE)
	if trace and elapsed_frames%20==0:
		print("   ",elapsed_frames," ",m.hunt," ",m.phase," ",m.p,"  hero ",d.actor," range ",dist," hp ",m.hp,"/",d.hp," ",m.plates_den)
	d.advance(STEP,turn,false,false,Vector2.ZERO,aim,idle)
	elapsed_frames+=1


func _photo(name:String)->void:
	if shots.is_empty():return
	await RenderingServer.frame_post_draw
	var ok:=get_viewport().get_texture().get_image().save_png(shots.path_join(name+".png"))
	check(ok==OK,"Capture "+name)


func _fight(k:int,idle:bool)->void:
	planet_id=0
	_init_trial()
	Game.s.repaired=k
	if idle:Game.Arsenal.fit(Game.s,"pulse",[],1)
	var den:Dictionary=d.fauna.dens.dens[k]
	print("DEN ",den)
	if not _enter_trial(den,k!=0):
		d.free()
		return
	var m:Dictionary=d.fauna.dens.active
	var hp:float=d.hp
	var stock:int=Game.count(Trials.PRIZES[k],true)
	var reloaded:=false
	var weaker:=false
	var countered:=false
	elapsed_frames=0
	for i in (1500 if idle else 3600):
		if not d.fauna.hunting() or d.hp<=0:break
		m=d.fauna.dens.active
		var was_sealed:bool=m.hunt=="moth" and m.weak and m.phase=="cast" and m.timer>STEP
		var prior:int=m.hp
		_attack(m,idle)
		if was_sealed:check(m.hp==prior,"Shield survives fire until a dodge")
		if m.hunt=="moth" and m.phase=="exposed":countered=true
		if i==52 and not idle:
			await _photo(den.id+"-mark")
			_restore()
			reloaded=true
		if not idle and not weaker and m.weak:
			weaker=true
			await _photo(den.id+"-weak")
	print("RESULT ",den.id," idle ",idle," t ",elapsed_frames/60.0," lost ",hp-d.hp," target ",m.hp,"  ",m.plates_den)
	if idle:
		check(m.hp>0 and not Game.s.world.has("hunt_marks"),"Holding fire cannot skip "+den.id)
		check(d.hp<=0,"Stationary starter pulse loses despite maximum armour")
	else:
		check(reloaded and weaker and m.hp==0 and d.hp>0,"Defeat by real hits "+den.id)
		if den.id=="moth":check(countered,"Counter after a real dodge")
		if m.hp==0:
			check(Game.s.world.hunt_marks.get(den.id,0)==Game.s.day,"Discovery awarded")
			check(Game.count(Trials.PRIZES[k],true)==stock+1,"First trophy")
			check(not d.fauna.call_hunt(),"No repeat loot")
			for j in 9:d.advance(STEP)
			await _photo(den.id+"-won")
			d.sync_save()
			Game.finish_dive(false,den.y)
			var key:String="hunt/"+den.id
			var part:String=Game.Commissions.SALVAGE[k]
			check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Save salvage rights")
			check(Game.count(part)==0 and Game.Commissions.take(Game,key,false),"Accept debris for "+part)
			check(not Game.Commissions.take(Game,key,true),"No cash on top of the repair")
			check(Game.count(part)==1 and Game.count("carapace")==1,"One repair, one core")
			for item in Game.Catalog.REPAIRS[k][2]:Game.give(item,Game.Catalog.REPAIRS[k][2][item])
			check(Game.repair() and Game.count(part)==0 and Game.count("carapace")==0,"Repair without elite loot")
			check(Game.Commissions.wreck_part(Game.s,den.id)=="","No more wreckage after fitting")
	d.free()


func _map(area:int)->void:
	_init_trial(area)
	for den in d.fauna.dens.dens:
		if _enter_trial(den,area%2==0):
			d.fauna.dens.leave(d.fauna)
			winch(Vector2i(0,-1))
			check(not d.fauna.hunting() and not Game.s.world.has("hunt_marks"),"No award on retreat")
			total+=1
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://deep-hunt-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--sweep":sweep=true
		if arg=="--trace":trace=true
		if arg.begins_with("--only="):mode=arg.trim_prefix("--only=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	for k in 3:
		if not mode.is_empty() and mode!=Trials.IDS[k]:continue
		await _fight(k,true)
		await _fight(k,false)
	if mode.is_empty():
		for seed_id in [0,51,46,56]:
			planet_id=seed_id
			for area in (24 if sweep else 1):_map(area)
		check(total==(288 if sweep else 12),"All dens accessible")
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("DEEP HUNTS · ",checks," checks | ",errors," failed, opened ",total)
	get_tree().quit(int(errors>0))
