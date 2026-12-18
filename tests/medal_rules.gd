extends Node
## Use the planet's original deposits and position the winch on an adjoining
## air tile. No survey, medal, stock, or vein is injected during drilling.
const Dive = preload("res://game/world/expedition.gd")
const Records = preload("res://game/field/records.gd")
const Notes = preload("res://game/field/note_records.gd")
const DIRECTIONS := [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]
var checks:=0
var errors:=0

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		errors+=1
		if errors<=8:push_error(why)

func restart()->void:
	Game.new_game("story")
	Game.go("base")

func reload_disk()->void:
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Recover ledger from disk")

func survey()->void:
	restart()
	for c in Records.db().monsters:Game.observe(c.id)
	check(Records.profiles(Game.s).M095==0 and not Game.s.book.earned.has("M095"),"Species alone never award surveys")
	check(not Notes.encountered("T001"),"Hidden node remains masked")
	Game.s.protection.bit=8
	Game.s.gear.rope=4
	check(Game.start_dive(),"Launch a real expedition")
	var d:=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	var c=d.cave
	var blast:=false
	var tries:=0
	for y in c.depth:
		for x in range(-c.half_width+1,c.half_width):
			if x==Game.s.site_x:continue
			var kind:String=c.tile(x,y)
			if kind not in ["ore","stone","crystal","chip","relic"]:continue
			var cell:=Vector2i(x,y)
			var air:=Vector2i.ZERO
			var adjacent:=false
			for delta:Vector2i in DIRECTIONS:
				var tile:String=c.tile(x+delta.x,y+delta.y)
				if tile=="air":air=delta
				if tile==kind:adjacent=true
			if not adjacent or air==Vector2i.ZERO:continue
			if not blast:
				d._excavate(cell,true)
				check(Records.profiles(Game.s).M095==0,"Blast earns no geological sample")
				blast=true
				continue
			# Do not deplete a neighbour needed by another sample.
			var zone:int=Dive.Habitats.zone_at(x,y,c.seed_id,Game.s.climate)
			var variant:=absi(hash(Vector3i(x,y,c.seed_id)))%3
			if zone==14 and y==c.ceiling+11:
				var offset:=(x-int(c.gate.x))*signi(c.gate.x)
				variant=0 if offset<=-5 else 2 if offset>=6 else 1
			var site:Dictionary=Records.db().places[(zone-1)*3+variant]
			if Game.s.book.seen.has(site.id):continue
			d.rope.setup(c,d.center_of(cell+air),220,[])
			d.aim=-Vector2(air)
			check(d.find_tile(d.aim)==cell,"Reach the intact seam")
			d._drill(2.0)
			tries+=1
			check(Game.s.world.get("samples",{}).has(site.id),"Drill earns actual sample "+site.id)
			check(Records.profiles(Game.s).M095==tries,"One survey per geological specimen")
			check(Game.s.book.earned.has("M095")==bool(tries>=48),"Medal boundary")
	print("Natural drill contacts ",tries," / 48")
	check(tries==48 and Game.s.book.earned.has("M095"),"All 48 reachable in story terrain")
	d.sync_save()
	d.free()
	reload_disk()
	check(Records.profiles(Game.s).M095==48 and Game.s.book.earned.has("M095"),"Survey persists")
	# Legacy saves with full evidence keep their original award date.
	Game.s.book.erase("verified_medals")
	Game.s.book.earned.M095=1
	reload_disk()
	check(Game.s.book.earned.get("M095")==1,"Completed surveys survive migration")

func settle()->void:
	Game.give(Game.s.quest.item,Game.s.quest.qty)
	check(Game.deliver() and not Game.deliver(),"One paid delivery per contract")

func contracts()->void:
	restart()
	Game.record_ruin("R001")
	check(Records.profiles(Game.s).M096==0,"Automatic antiquities bounty is not a customer delivery")
	for i in 8:
		Game.s.quest={"client":"订餐员","item":"ore","qty":2,"reward":30+i}
		settle()
	check(Records.profiles(Game.s).M096==1 and Game.s.stats.quests==8,"Different price, same request")
	Game.give("O001",2)
	check(Game.claim_job("Q003") and not Game.claim_job("Q003"),"Unique journal delivery")
	check(Records.profiles(Game.s).M096==2,"Journal and regular jobs share the medal")
	restart()
	var initial:=Game.dlc.contracts.duplicate()
	Game.dlc.contracts.clear()
	for i in 8:
		check(Game.offer_quest() and not Game.offer_quest(),"Offer one at a time")
		settle()
		check(Records.profiles(Game.s).M096==i+1,"Distinct base-game request")
		check(Game.s.book.earned.has("M096")==(i==7),"Eighth distinct delivery awards immediately")
		if i==3:reload_disk()
		Game.s.day+=1
	Game.dlc.contracts.assign(initial)
	reload_disk()
	check(Game.s.book.earned.has("M096"),"Eight distinct orders persist")

func migrate()->void:
	restart()
	Game.s.book.erase("verified_medals")
	Game.s.book.erase("deliveries")
	for label in ["M095","M096"]:Game.s.book.earned[label]=1
	for place in Records.db().places:Records.award(Game.s,place.id)
	Game.s.stats.quests=17
	Game.s.log=[]
	for i in 2:Game.log_line("完成矿工露露的委托，收到 38 星币。")
	Game.s.world.samples={"T001":1}
	Game.give("O002")
	Game.s.solar={"archive":{"3":{"world":{"samples":{"T003":1}}}}}
	reload_disk()
	check(Records.profiles(Game.s).M095==3,"Only proven current, archived or mineral-backed nodes migrate")
	check(Records.profiles(Game.s).M096==1,"One unique receipt, not the old aggregate")
	check(Game.s.book.get("legacy_medals",{}).size()==2 and not Game.s.book.earned.has("M095") and not Game.s.book.earned.has("M096"),"Prior dates preserved outside active progress")
	check(Notes.encountered("T004") and not Game.s.book.seen.has("T004"),"Old field notes remain readable")
	var old:int=Game.s.log.size()
	reload_disk()
	check(Game.s.log.size()==old,"No repeated retirement")

func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://medal-rules-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	survey()
	contracts()
	migrate()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("MEDAL RULES · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
