extends Node
## Controlled comparisons use the combat lab. Entry, loot and reload run
## against rooms from an unmodified planet with their original puzzle state.
const Dive=preload("res://game/world/expedition.gd")
const Trial=preload("res://tests/combat_lab/trial.gd")
const Keep=preload("res://game/world/ruin_keepers.gd")
const DT:=1./60.
var checks:=0
var failures:=0
var output:=""


func check(ok:bool,why:String)->void:
	checks+=1
	if ok:return
	failures+=1
	push_error(why)


func _capture(id:String)->void:
	if output.is_empty():return
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(output.path_join(id+".png"))==OK,"capture "+id)


func _arena()->void:
	var d:=Trial.new()
	d.configure({"target":"crab","count":1,"distance":3.5,"pilot":"manual","armor":4,"weapon":"pulse","level":4})
	add_child(d)
	for z in range(1,17):
		var id:="R%03d"%(z*2)
		var code:String=Keep.IDS[z]
		check(Game.Records.row(code).zone==z and Game.Records.row(code).name==Keep.name_for(z),"Native "+code)
		for dodge in [false,true]:
			d.rope.setup(d.cave,Vector2(d.start_at.x,d.center_of(d.room).y-140.),Game.attr("rope"),[[d.start_at.x,d.start_at.y]])
			d.vel=Vector2.ZERO
			d.outcome=""
			d.frame=0
			d.invincible=0
			d.impact_lock=0
			d.fauna.mobs.clear()
			d.hp=d.hp_max
			var m:=Keep.summon(d.fauna,id,d.tile_at(d.target_at))
			var locked:=false
			var weak:=false
			var attack:=false
			var recast:=false
			var shown:=false
			for frame in 175:
				d.step({"steer":-1 if dodge and locked else 0})
				locked=locked or m.state=="omen"
				if m.state=="omen" and not recast and m.timer<=.44:
					var saved:Array=Game.storage._as_ints(JSON.parse_string(JSON.stringify(d.fauna.packed(),"",false,true)))
					var t:float=m.timer
					var pos:Vector2=m.target
					d.fauna.mobs.clear()
					d.fauna.setup(d,saved,true)
					m=d.fauna.mobs.front()
					check(m.keeper==id and m.target.is_equal_approx(pos) and is_equal_approx(m.timer,t),"Committed target survives reload "+code)
					recast=true
					if not dodge and not output.is_empty():
						d.view.queue_redraw()
						await _capture(code+"-cue")
				if not dodge and not output.is_empty() and not shown and m.state=="lunge" and m.timer<=m.duration*.54:
					shown=true
					d.view.queue_redraw()
					await _capture(code+"-hit")
				if m.state=="lunge":attack=true
				if m.exposed>0:
					weak=true
					break
				if attack and m.state=="idle":break
			check(recast and attack,"Telegraph, resume and strike "+code)
			check(weak==dodge,"Only misses expose "+code)
			check((d.hp==d.hp_max)==dodge,"Actual hazard contact "+code)
			print("GUARD ",code," ",Keep.name_for(z)," damage ",d.hp_max-d.hp," weak ",weak," dodge ",dodge)
			if weak:
				var hp:int=m.hp
				d.fauna._damage(m,5,false,false,true,m.p)
				check(hp-m.hp==10,"Double damage counter "+code)
	d.free()


func _rooms()->void:
	Game.new_game("story",42)
	Game.go("base")
	check(Game.start_dive(),"Enter planet")
	var d:=Dive.new()
	add_child(d)
	d.set_physics_process(false)
	var count:=0
	var crowd:=d.fauna.mobs.size()
	var roster:={}
	for r in d.cave.sites.rooms:
		if r.micro or r.mode=="district":continue
		var z:=Keep.zone_of(r.id)
		roster[z]=true
		var center:Vector2=d.center_of(r.origin+Vector2i(5*r.dir,6))
		var start:Vector2=d.center_of(r.origin+Vector2i(r.dir,6))
		for q:Vector2 in [start,center]:
			d.rope.center=q
			Game.s.site_x=d.tile_at(center).x
			d.fauna.keepers.check_entry(d.fauna,DT)
			check(d.fauna.mobs.size()==crowd,"No ambush on a direct bore "+r.id)
		Game.s.site_x=0
		d.rope.center=start
		d.fauna.keepers.check_entry(d.fauna,DT)
		check(d.fauna.mobs.size()==crowd,"No trigger at door "+r.id)
		d.rope.center=center
		d.fauna.keepers.check_entry(d.fauna,DT)
		if d.fauna.mobs.size()!=crowd+1:
			check(false,"Side entrance spawns keeper "+r.id)
			continue
		var m:Dictionary=d.fauna.mobs.back()
		check(m.keeper==r.id and d.fauna._free(m.p),"Spawned in chamber air")
		if count==0:
			d.sync_save()
			var saved:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
			check(Keep.valid_save(saved) and Game.storage._valid(saved),"Actual run serializes")
			saved.dive.foes.append(saved.dive.foes.back().duplicate(true))
			check(not Keep.valid_save(saved),"No duplicate body")
		if r.id=="R022":
			# The two fox echoes cross the stationary player at half time.
			# Test the actual impact in the generated hall, including px → m.
			# A crate can separate the gatekeeper and the entry. Stand on
			# the next unoccupied tile in direct sight of the second echo.
			d.rope.center=m.p+Vector2.UP*20.
			check(d.fauna._free(d.actor) and d.fauna._visible(m.p,d.actor),"Unobstructed echo")
			d.hp=109.
			d.invincible=0.
			Keep._begin(d.fauna,m)
			Keep._advance(d.fauna,m,z,.5)
			var damage:=109.-d.hp
			check(damage>=49 and damage<=55,"Deep hit stays threatening without one-shotting "+r.id)
			print("GUARD deep ",r.id," height ",m.home.y/d.TILE," damage ",damage," hp ",d.hp)
		d.fauna._damage(m,m.total,false,true)
		check(r.state.open and Keep.cleared(Game.s.world,r),"Defeat persisted")
		check(Keep.valid(Game.s.world),"Valid receipt")
		check(Game.s.book.seen.has(Keep.IDS[z]),"Creature observed "+r.id)
		d.rope.center=start
		d.fauna.keepers.check_entry(d.fauna,DT)
		d.rope.center=center
		d.fauna.keepers.check_entry(d.fauna,DT)
		check(d.fauna.mobs.size()==crowd,"Loot cannot be farmed "+r.id)
		count+=1
	print("GUARD rooms ",count," habitats ",roster.size())
	check(roster.size()==16,"All habitats participate")
	d.sync_save()
	check(Game.storage._valid(Game.s),"Save after ambushes")
	Game.s.world.continent.erase("relief")
	d.fauna.keepers.setup(d)
	check(d.fauna.keepers.rooms.is_empty(),"No retrofits into old saves")
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	check(roundi(Keep.strike_at(16))==22 and roundi(Keep.strike_at(24))==29,"Shallow pressure")
	check(roundi(Keep.strike_at(116))==52 and roundi(Keep.strike_at(160))==63,"Deep pressure")
	check(not Keep.valid({"keepers":{"R001":true}}),"Tutorial cannot be guarded")
	check(not Keep.valid({"keepers":{"R002":false}}),"No incomplete receipts")
	check(not Keep.valid({"keepers":{"R033":true}}),"Unknown hall")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			output=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(output)
	await _arena()
	_rooms()
	await Sound.shutdown()
	print("RUIN KEEPERS · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures!=0))
