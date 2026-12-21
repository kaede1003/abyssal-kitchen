extends Node
## Synthetic rock coupons exercise the real excavation, debit, storage and
## district code paths. They are isolated fixtures, not campaign bot inputs.
const Core=preload("res://game/core/crosscut.gd")
const Kit=preload("res://game/core/outfit.gd")
const Dive=preload("res://game/world/expedition.gd")
var checks:=0
var failed:=0
var d


func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(note)


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=false
	Game.storage.folder="user://rock-core-test-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	_field()
	_proof()
	_validity()
	_languages()
	await Sound.shutdown()
	print("ROCK CORES · %d checks · %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))


func _attach()->void:
	Game.s.evening=false
	check(Game.start_dive(),"Dive starts")
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)


func _finish(dead:bool,metres:int)->void:
	d.free()
	Game.finish_dive(dead,metres)
	check(not Game.s.world.has("core_bag"),"Carried samples cleared")
	Game.s.evening=false


func _disk()->void:
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Slot round-trip")


func _coupon(x:int,y:int,axis:Vector2i,kind:="rock")->Vector2i:
	var p:=Vector2i(Game.s.site_x+x,y)
	var q:=p+axis
	d.cave._put(p.x,p.y,"air")
	d.cave._put(q.x,q.y,kind)
	d.rope.setup(d.cave,Dive.center_of(p),Game.attr("rope"),[])
	d.drill_part=0.
	d.aim=Vector2(axis)
	return q


func _cut(x:int,y:int,axis:=Vector2i.RIGHT,kind:="rock")->void:
	var to:=_coupon(x,y,axis,kind)
	d._drill(1.)
	check(d.cave.tile(to.x,to.y)=="air","Break "+kind+" at "+str(to))


func _field()->void:
	# The story landing shaft ends at 160 m. A maximum-sized test
	# planet is required to exercise rows 8 and 9 with the real drill.
	Game.new_game("endless",26383)
	Game.go("base")
	Game.s.protection.bit=8
	Game.s.repaired=2
	Game.s.gear.rope=4
	Game.s.site_x=18
	_attach()
	var w:Dictionary=Game.s.world
	check(Core.enabled(Game.s),"New map supports drill cores")
	_cut(0,14)
	_cut(6,4)
	_cut(5,5)
	_cut(-6,6,Vector2i.DOWN)
	_cut(-6,6,Vector2i.UP)
	_cut(6,6,Vector2i.RIGHT,"sand")
	var edge:=_coupon(6,6,Vector2i.RIGHT)
	d._excavate(edge,false,Vector2(1,1).normalized())
	var below:=_coupon(6,6,Vector2i.DOWN)
	d._excavate(below,false,Vector2(.8,.6))
	check(not w.has("core_bag"),"No diagonal tie or same-column core")
	var blast:=_coupon(6,6,Vector2i.RIGHT)
	d._excavate(blast,true,Vector2.RIGHT)
	check(d.cave.tile(blast.x,blast.y)=="air","Blast really penetrated rock")
	check(not w.has("core_bag"),"No vertical, explosive, loose sand, early or near-shaft cores")
	w.atlas.erase("gulf")
	w.atlas.erase("crosscut")
	_cut(6,5)
	check(not w.has("core_bag") and Core.missing(Game.s,8)==-1,"Legacy field remains unchanged")
	w.atlas.crosscut=true
	_cut(-6,5,Vector2i.LEFT)
	_cut(7,19)
	check(w.get("core_bag",{})=={"0":5},"First sample within the stratum wins")
	check(Core.missing(Game.s,3)==0 and Game.s.bag.is_empty(),"Pending samples are not permanent blueprints or cargo")
	_finish(true,19)
	check(w.atlas.get("cores",{}).is_empty() and Game.count("crystal")==0,"Clone chamber does not refine samples")
	_attach()
	for band in 10:
		var y:=maxi(5,20*band)
		var span:int=[6,6,9,9,9,12,12,12,15,15][band]
		var side:=1 if band%2 else -1
		var axis:=Vector2i(side,0)
		_cut(side*(span-1),y,axis)
		check(not w.get("core_bag",{}).has(str(band)),"Span just short at %d"%y)
		_cut(side*span,y,axis,"dense" if band%2 else "rock")
		check(w.get("core_bag",{}).get(str(band))==y,"First eligible metre of band %d"%band)
		_cut(side*span,mini(191,y+13),axis)
		check(w.get("core_bag",{}).get(str(band))==y,"No same-depth farming")
	check(Game.count("crystal")==0 and Game.count("chip")==0 and Game.s.bag.is_empty(),"No payment before live return")
	d.free()
	_disk()
	check(Game.s.world.get("core_bag",{}).size()==10,"Pending ledger survives recovery")
	Game.finish_dive(false,191)
	check(Game.count("crystal")==27 and Game.count("chip")==9,"Expected one-time payout across all ten strata")
	Core.bank(Game,false)
	check(Game.count("crystal")==27 and Game.count("chip")==9,"Settlement idempotence")
	_disk()
	Game.s.evening=false
	for district in [1,0]:
		check(Game.move_district(district) and Game.s.world.atlas.cores.size()==10,"Shared atlas in district "+str(district))
		_attach()
		_cut(6,5)
		_cut(-15,124,Vector2i.LEFT)
		check(not Game.s.world.has("core_bag"),"A second shaft cannot mint another core")
		_finish(false,124)
		check(Game.count("crystal")==27 and Game.count("chip")==9,"No repeated payout")
		_disk()


func _proof()->void:
	Game.new_game("story",24890)
	Game.go("base")
	var s:=Game.s
	s.credits=20000
	for part in ["relic","ore","stone","antitoxin","crystal","carapace","chip"]:Game.give(part,80)
	var atlas:Dictionary=s.world.atlas
	var plan:=[{}, {}, {"0":5}, {"0":5}, {"0":5,"2":42}, {"0":5,"2":42}, {"0":5,"2":42,"4":86}, {"0":5,"2":42,"4":86,"5":106}]
	for level in range(1,9):
		var rows:Dictionary=plan[level-1]
		if level>=3:
			atlas.cores=rows.duplicate()
			atlas.cores.erase(rows.keys()[0])
			var previous:int=s.credits
			check(Core.missing(s,level)>=0 and not Kit.requirement(s,"bit").is_empty(),"At least one further core required at tier "+str(level))
			check(not Kit.purchase("bit",true) and s.credits==previous and Kit.level(s,"bit")==level-1,"Money and armor cannot bypass cores")
			if level>=5:
				atlas.cores={"0":6,"1":21,"2":42,"3":63}
				if level<=6:
					atlas.cores={"0":6,"1":21}
				check(Core.missing(s,level)==[2,2,4,5][level-5],"Need a recent proof, not extra shallow cores")
		atlas.cores=rows.duplicate()
		check(Core.missing(s,level)==-1,"Sufficient cores for tier "+str(level))
		if level==7:
			check(not Kit.purchase("bit",true),"Keep lens, cargo or deep inlay requirement")
			s.get_or_add("discoveries",{})["event/lens"]=1
		if level==8:
			check(not Kit.purchase("bit",true),"Keep train or second deep inlay requirement")
			atlas.get_or_add("chapters",{})["6"]=1
		check(Kit.purchase("bit",true) and Kit.level(s,"bit")==level,"Upgrade tier "+str(level))
		check(atlas.cores==rows,"Fabrication retains geological proof")
	check(not Kit.purchase("bit",true) and Core.missing(s,9)==-1,"Tier cap")


func _validity()->void:
	Game.new_game("endless",2718)
	var w:Dictionary=Game.s.world
	check(Core.enabled(Game.s) and Core.valid(w),"Fresh endless planet")
	for malformed:Variant in [1,[6],{"1":6},{"0":4},{"9":193},{"-1":-10},{"01":25},{"10":201},{"7":143.5},{"0":"5"}]:
		w.core_bag=malformed
		check(not Core.valid(w) and not Game.storage._valid(Game.s),"Reject invalid carried proof "+str(malformed))
		w.erase("core_bag")
		w.atlas.cores=malformed
		check(not Core.valid(w) and not Game.storage._valid(Game.s),"Reject invalid banked proof "+str(malformed))
		w.atlas.erase("cores")
	w.core_bag={"3":62}
	w.atlas.cores={"3":65}
	check(not Game.storage._valid(Game.s),"Refuse duplicate banked and pending proof")
	w.atlas.erase("gulf")
	w.atlas.crosscut=false
	w.erase("core_bag")
	check(not Game.storage._valid(Game.s),"No proofs on an older planet")
	w.atlas.erase("cores")
	check(Game.storage._valid(Game.s),"Clean ledger is valid")


func _languages()->void:
	Game.s.world.atlas.crosscut=true
	var translations:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://game/i18n/rock_cores.json"))
	for code in L10n.CODES:
		L10n._activate(code)
		var note:=Core.hint(Game.s,8)
		check(note.contains("100") and note.contains("12") and not note.contains("%d"),"Fit both measurements in "+code)
		for source:String in translations:
			var expected:String=source if code=="zh_CN" else translations[source][L10n.CODES.find(code)-1]
			check(L10n.t(source)==expected,"Localised geological term in "+code)
	L10n._activate("zh_CN")
