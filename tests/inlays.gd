extends Node
## Check rewards across clone loss, repeated visits, save, district swaps
## and planet changes. Acquiring a task clue must work in either order.
const Inlays=preload("res://game/core/inlays.gd")
const Kit=preload("res://game/core/outfit.gd")
const Track=preload("res://game/replay/story_track.gd")
var failures:=0
var checks:=0


func check(ok:bool,note:String)->void:
	checks+=1
	if ok:return
	failures+=1
	push_error(note)


func _pattern(z:int,depth:int)->void:
	var row={"day":Game.s.day,"room":"R%03d"%(2*z),"via":"hunt","depth":depth,"district":0}
	Game.s.world[Inlays.CARRY]={str(z):row}


func _evidence(z:int)->void:
	var id:String=Inlays.EVIDENCE[z]
	if id.begins_with("chapter/"):
		Game.s.world.atlas.get_or_add("chapters",{})[id.get_slice("/",1)]={"day":Game.s.day,"choice":0}
	else:Game.s.world.atlas.get_or_add("traces",{})[id]=Game.s.day


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://inlays-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.new_game("story",42)
	Game.go("base")
	var initial:Dictionary=Game.s.stock.duplicate()
	_pattern(1,7)
	Inlays.bank(Game,true)
	check(not Inlays.pending(Game.s,1) and not Inlays.has(Game.s,1) and initial==Game.s.stock,"Clone loses unbanked sample")
	var volume:=Game.attr("volume")
	Game.start_dive()
	_pattern(1,7)
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and Inlays.pending(Game.s,1),"Pending in dive save")
	check(not Inlays.tune(Game,1),"Never install during combat")
	Game.finish_dive(false,7)
	check(Inlays.has(Game.s,1) and Game.attr("volume")==volume+2,"Base pack bonus")
	check(not Inlays.tune(Game,1),"Task still missing")
	_evidence(1)
	var funds:int=Game.s.credits
	check(Inlays.tune(Game,1) and Game.attr("volume")==volume+5,"Tuned pack bonus")
	check(Game.storage.write(1,Game.s) and Game.read_slot(1) and Inlays.tuned(Game.s,1),"Tuning survives reload")
	Game.s.evening=false
	Game.s.repaired=1
	check(Game.move_district(1) and Inlays.tuned(Game.s,1),"Retain component across districts")
	check(Game.move_district(0) and Inlays.has(Game.s,1),"Return to landing ground")
	var items:Dictionary=Game.s.stock.duplicate()
	_pattern(1,7)
	Inlays.bank(Game,false)
	check(Game.s.stock==items,"No second copy or materials")
	var unique:={}
	for z in range(2,17):
		if z%2==0:_evidence(z)
		_pattern(z,10*z-4)
		Inlays.bank(Game,false)
		check(Inlays.has(Game.s,z) and Inlays.ready(Game.s,z)==(z%2==0),"Either order "+str(z))
		if z%2:_evidence(z)
		check(Inlays.tune(Game,z) and not Inlays.tuned(Game.s,z-1) and Inlays.tuned(Game.s,z),"One slot "+str(z))
		check(Inlays.valid(Game.s.world),"Valid after change")
		check(Inlays.enhanced(z)!=Inlays.BONUS[z] and not unique.has(Inlays.EVIDENCE[z]),"Independent quest")
		unique[Inlays.EVIDENCE[z]]=true
	check(Game.s.credits==funds and Inlays.tune(Game,16) and not Inlays.tuned(Game.s,16),"Free and reversible")
	check(Inlays.deep_count(Game.s)==6,"Depth is measured at the chest")
	for invalid in [-1,17,"2",1.3]:
		Game.s.world.atlas.tuned_inlay=invalid
		check(not Inlays.valid(Game.s.world),"Reject forged tuning")
	Game.new_game("endless",15)
	check(not Inlays.has(Game.s,1) and Inlays.deep_count(Game.s)==0 and Inlays.bit_hint(Game.s,7)=="","New planet")
	Game.new_game("story",42)
	Game.go("base")
	Game.s.protection={"bit":6}
	Game.s.world.atlas.cores={"1":26,"2":58,"4":92,"5":107}
	_pattern(10,100)
	Inlays.bank(Game,false)
	check(not Kit.requirement(Game.s,"bit").is_empty(),"100m boundary")
	_pattern(13,126)
	Inlays.bank(Game,false)
	check(Kit.requirement(Game.s,"bit").is_empty(),"One deep pattern unlocks seven")
	Game.s.protection.bit=7
	check(not Kit.requirement(Game.s,"bit").is_empty(),"Eight needs another decision")
	_pattern(15,148)
	Inlays.bank(Game,false)
	check(Kit.requirement(Game.s,"bit").is_empty(),"Two different deep patterns unlock eight")
	Game.s.world.atlas.erase(Inlays.LEDGER)
	Game.s.discoveries={"event/lens":1}
	check(Inlays.bit_hint(Game.s,7)=="","Mirror alternative")
	_evidence(14)
	check(Inlays.bit_hint(Game.s,8)=="","Rail alternative")
	Game.s.world.atlas.erase("inlay_plan")
	Game.s.world.atlas.erase("chapters")
	check(Inlays.bit_hint(Game.s,8)=="","Inherited save without restrictions")
	for id in ["crystal","chip","relic"]:
		check(not Track.accepts("base",["trade",id,1]),"No replay purchase bypass")
		check(not Game.trade(id,true),"Shop refusal")
	check(not Track.accepts("base",["tune",17]) and Track.accepts("base",["tune",5]),"Replay range")
	await Sound.shutdown()
	print("INLAYS · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
