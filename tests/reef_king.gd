extends "res://tests/depth_events.gd"
const Driver=preload("res://tests/reef_king_inputs.gd")
var star:=42
var saved_frames:={}
var pair:=true
var pick:=0
var city:=0
var blade:=false
var compare:=false
var dock:=""
var standing:=false
var isolated:=false
var limit:=360000


func mount()->void:
	if not isolated:
		super.mount()
		return
	d=preload("res://tests/reef_range.gd").new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)


func _frame(label:String)->void:
	if shots.is_empty() or saved_frames.has(label):return
	saved_frames[label]=true
	for i in 3:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(label+".png"))==OK,"Capture "+label)


func _hunt(site:Dictionary,branch:int)->void:
	site.pick=branch
	var h=d.reef.parts[3]
	var start:float=d.elapsed
	var hp:float=d.hp
	var last:=""
	var phases:={}
	var resumed:=false
	var hits:=0
	var shots_count:=0
	if blade:key(KEY_Q)
	var defeats:={}
	var seen_band:=-1
	var entered_siege:=-1.
	var output_start:=0.
	var damage_taken:=0.
	for tick in limit:
		if d.hp<=0 or not h.active():break
		var m:Dictionary=h.task
		if m.phase!=last:
			last=m.phase
			phases[last]=true
			print("STAGE ",last," time ",snappedf(d.elapsed-start,.001)," xy ",d.actor-h.root_pos()," hp ",d.hp," enemy ",h.meter().get("hp",-1))
		if h.cinema():
			d.advance(DT)
			continue
		if m.phase=="siege":
			if entered_siege<0.:
				entered_siege=d.elapsed
				output_start=m.output
			if m.pattern.band!=seen_band:
				seen_band=m.pattern.band
				print("KING BAND ",seen_band," sim ",snappedf(d.elapsed-start,.01)," effective ",snappedf(m.output,.01)," HP ",d.hp," air ",d.oxygen)
			defeats[m.pattern.form]=true
		if trace and tick%30==0:print(tick," ",m.phase," ",m.get("pattern",{}).get("form","")," xy ",d.actor-h.root_pos()," aim ",h.weak()-h.root_pos()," lock ",h.target()-h.root_pos()," hp ",d.hp," claw ",m.claw," wall ",m.wall," t ",m.clock," vel ",d.vel)
		var label:=last
		if last=="siege" and h.exposed():label="open"
		if last=="bell" and m.bell==1:label="second"
		if not shots.is_empty() and not saved_frames.has(label):
			if (m.clock>.35 and last!="split") or (last=="split" and m.clock>.54) or last in ["orb","bell"]:await _frame(label)
		var health:int=m.claw+m.wall
		var prior:float=d.strike_cooldown
		var prior_hp:float=d.hp
		if standing and m.phase in ["pin","charge","ebb","siege","split"]:
			var shot:=Vector2.ZERO
			if m.phase!="split" or (m.clock>.57 and d.strike_cooldown<=0.):shot=d.actor.direction_to(h.weak())
			d.advance(DT,0,false,false,Vector2.ZERO,shot)
		else:Driver.step(d,site)
		if d.hp<prior_hp:
			damage_taken+=prior_hp-d.hp
			print("KING HURT ",tick," ",last," ",prior_hp-d.hp," now ",d.hp," at ",d.actor-h.root_pos()," pattern ",m.get("pattern",{}))
		if m.claw+m.wall<health:hits+=1
		if d.strike_cooldown>prior:shots_count+=1
		if branch==pick and not resumed and m.phase=="pin" and m.claw<h.CLAW:
			resumed=true
			check(d.hud._has_boss() and d.hud._opponent.get("hunt")=="reef_king","Single meter")
			var before:Dictionary=m.duplicate(true)
			d.reef.on_shot(d,-d.actor.direction_to(h.weak()),.01)
			check(m==before,"A short ray cannot strike")
			d.sync_save()
			if not check(Game.storage.write(2,Game.s,true) and Game.read_slot(2) and not Game.storage.recovered,"Save battle"):return
			d.free()
			mount()
			h=d.reef.parts[3]
			if not check(h.task.size()==before.size(),"Restore state fields"):return
			for field in before:
				var same:bool=is_equal_approx(h.task[field],before[field]) if before[field] is float else h.task[field]==before[field]
				if not check(same,"Restore "+field):return
	print("KING ",star," variant ",site.variant," city ",city," end ",branch," blade ",blade," battle ",snappedf(d.elapsed-start,.001)," dive ",snappedf(d.elapsed,.001)," lost ",hp-d.hp," shots ",shots_count," hits ",hits," task ",h.task)
	if entered_siege>=0.:
		var rate:float=(h.task.get("output",0.)-output_start)/maxf(.001,d.elapsed-entered_siege)
		print("KING STATS damage_taken ",damage_taken," siege_ratio ",snappedf(rate,.001)," forms ",defeats.keys()," isolated ",isolated)
	if standing:
		check(d.hp<=0 and not h.task.get("returning",false),"Standing still with aimed shots loses")
		return
	if not check(h.task.get("returning",false) and h.task.choice==branch and d.hp>0,"Win with intended choice"):return
	check(phases.has_all(["pin","charge","siege","split"]),"Real fight")
	check(h.task.output>=600. and seen_band==4 and defeats.size()==12,"Ten effective minutes, five stages and every threat")
	for frame in 420:
		if not h.cinema():break
		d.advance(DT)
	check(not h.cinema(),"Complete the chosen finale")
	if not shots.is_empty():
		for frame in 13:d.advance(DT)
		await _frame("after")
	check(phases.has("ebb")==bool(site.variant),"Actual second crest")
	check((phases.has("bell") if city else phases.has_all(["orb","escort"])),"City changes entry")
	d.reef.land(Game,true)
	check(not Game.s.world.atlas.reef.has("3"),"No salvage on death")
	key(KEY_R)
	key(KEY_ENTER)
	for i in 100:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	check(Game.s.phase=="base" and Game.s.world.atlas.reef.get("3",{}).get("choice")==branch,"Real return")
	check(Game.storage.write(2,Game.s,true) and Game.read_slot(2),"Saved outcome")


func _launch()->void:
	if not dock.is_empty() and FileAccess.file_exists(dock):
		var saved:=FileAccess.open(dock,FileAccess.READ)
		var state:Dictionary=saved.get_var()
		saved.close()
		if not check(Game.storage.write(1,state,true) and Game.read_slot(1) and not Game.storage.recovered,"Actual dock save"):return
		mount()
		var row:Dictionary=Game.Reef.manifest(Game.s)[3]
		city=row.city
		star=Game.s.seed_id
		await _branches(row)
		return
	if star==42:Game.new_game("story")
	else:Game.new_game("endless",star)
	Game.go("base")
	Game.s.repaired=2
	Game.s.protection={"bit":7,"mask":3,"lamp":3,"rod":3,"shell":3,"jet":3}
	for k in Game.s.gear:Game.s.gear[k]=4
	Game.s.gear.blade=1
	Game.Arsenal.fit(Game.s,"pulse",[],3)
	var site:Dictionary=Game.Reef.manifest(Game.s)[3]
	if not check(Game.move_district(site.port),"Visit port"):return
	Game.s.world.atlas.reef={"0":{"day":1,"choice":0},"2":{"day":1,"choice":city}}
	site=Game.Reef.manifest(Game.s)[3]
	Game.s.site_x=site.x
	if not check(Game.start_dive(),"Winch departs"):return
	mount()
	var h=d.reef.parts[3]
	if not check(not h.active(),"No remote encounter"):return
	for i in 4800:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		if h.active():break
		var aim:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if foe.kind!="boss" and foe.wake and foe.p.distance_to(d.actor)<40 and d.fauna._target_visible(foe,foe.p):
					aim=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if aim.is_zero_approx() else Vector2.ZERO,aim)
	print("SHAFT ",star," ",d.actor," marker ",h.anchor," hp ",d.hp," approach ",d.elapsed," task ",h.task)
	if not check(h.active() and d.hp>0 and d.actor.distance_to(h.anchor)<=30.,"Automatic dock"):return
	d.sync_save()
	if not check(Game.storage.write(1,Game.s,true),"Real fork checkpoint"):return
	if not dock.is_empty():
		var output:=FileAccess.open(dock,FileAccess.WRITE)
		output.store_var(Game.s)
		output.close()
	await _branches(site)


func _branches(site:Dictionary)->void:
	await _hunt(site,pick)
	if pair:
		d.free()
		if not check(Game.read_slot(1) and not Game.storage.recovered,"Reload choice"):return
		mount()
		if compare:blade=not blade
		await _hunt(site,1-pick)


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://reef-king-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):star=arg.trim_prefix("--seed=").to_int()
		if arg=="--trace":trace=true
		if arg.begins_with("--dock="):dock=arg.trim_prefix("--dock=")
		if arg=="--isolated":isolated=true
		if arg=="--single":pair=false
		if arg=="--city":city=1
		if arg=="--blade":blade=true
		if arg=="--compare":compare=true
		if arg=="--stand":
			standing=true
			pair=false
			pick=1
		if arg=="--fresh":pick=1
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	await _launch()
	if is_instance_valid(d):d.free()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("REEF KING · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
