extends Node
## Test stationary surfaces and export eight complete local rotations.
const Weather=preload("res://game/core/planet_sky.gd")
const Tape=preload("res://game/replay/tape.gd")
var tape:=Tape.new()
var checks:=0
var failed:=0


func check(ok:bool,note:String)->void:
	checks+=1
	if ok:return
	failed+=1
	push_error(note)


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	Game.storage.folder="user://sky-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	var file:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):file=arg.trim_prefix("--output=")
	if not file.is_empty():check(tape.create(file,"八颗行星 · 守候日出",42),"Create sky reel")
	for i in 8:
		if i==0:
			Game.new_game("story",42)
			Game.go("base")
		else:
			for seed_id in range(10,100):
				if Game.Records.travel_climate(seed_id,seed_id%3)!=i:continue
				Game.new_game("endless",seed_id)
				break
		var s:=Game.s
		var start:=s.duplicate(true)
		var period:=Weather.period(s)
		var first:=Weather.sample(s)
		var names:={}
		var dark:=false
		var sun:=false
		check(s.climate==i and s.phase=="base","Local climate")
		var previous:float=first.force
		for j in period:
			Weather.advance(s)
			if j%6!=0:continue
			var now:=Weather.sample(s)
			names[now.weather]=true
			check(absf(previous-now.force)<.01 and absf(now.wind)<=1.,"Continuous front")
			previous=now.force
			if now.night==1.:dark=true
			if now.night==0.:sun=true
		check(dark and sun and names.size()==3,"Day, night and all fronts")
		check(is_equal_approx(first.phase,Weather.sample(s).phase) and s.day==1 and s.site_x==0,"Stationary, no unpaid shifts")
		check(s.credits==start.credits and s.fuel==start.fuel and s.stock==start.stock,"No idle income")
		if not file.is_empty():
			var title:String=Game.Records.db().skies[i].planet+" · "+Weather.WEATHER[i][2]
			check(tape.append({"title":title,"phase":"base","state":start,"ticks":period,"events":[],
				"extra":{"motion":true,"hints":false}}),"Append rotation")
		Weather.advance(s,417)
		var checkpoint:=Weather.sample(s)
		check(Game.storage.write(1,s,true) and Game.read_slot(1),"Persist time")
		check(Weather.sample(Game.s)==checkpoint,"Same instant after loading")
		Game.s.repaired=1
		check(Game.move_district(1) and checkpoint==Weather.sample(Game.s),"District shares the clock")
		check(Game.move_district(0) and checkpoint==Weather.sample(Game.s),"Return to same sky")
		check(Game.start_dive(),"Descend")
		Weather.advance(Game.s,1000)
		Game.finish_dive(false,10)
		check(Game.start_dinner() and Weather.sample(Game.s).night>.25,"Reopen at dusk")
		Weather.advance(Game.s,period)
		check(Game.s.day==1 and Game.s.phase=="dinner","Restaurant continues with no auto-close")
		var t:=Weather.ticks(Game.s)
		Weather.settle(Game.s,true)
		check(Weather.ticks(Game.s)>=t and absf(Weather.sample(Game.s).phase-.275)<.001,"Rest until morning")
		print("SKY ",i," seed ",start.seed_id," rotation ",period/60," s · ",names.keys())
	check(not Weather.valid({"sky_ticks":-2}) and not Weather.valid({"atlas":{"sky_ticks":"abc"}}),"Reject invalid solar time")
	if not file.is_empty():
		check(tape.finish() and tape.open(file) and tape.info.parts.size()==8,"Read all eight rotations")
		tape.close()
	await Sound.shutdown()
	print("PLANET SKY · %d checks | %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))
