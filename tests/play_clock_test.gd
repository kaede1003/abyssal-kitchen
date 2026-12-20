extends Node
## Isolate the time ledger even when running against a real user profile.
const Clock=preload("res://game/core/play_clock.gd")
const Log=preload("res://game/screen/relay_log.gd")
var checks:=0
var failed:=0


func check(ok:bool,title:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(title)


func _ready()->void:
	Game.test_mode=true
	Game.new_game("story")
	Game.go("base")
	var old:=JSON.stringify(Game.s,"",false,true).sha256_text()
	check(not Clock.eligible(self) and not Game.play_clock,"Automated scenes never start recording")
	var clock:=Clock.new()
	clock.folder="user://time-fixture-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(clock.folder)
	clock.begin(1,true)
	var event:=InputEventKey.new()
	event.keycode=KEY_K
	event.pressed=true
	var drift:=InputEventJoypadMotion.new()
	drift.axis_value=.1
	clock.listen(drift)
	clock.tick(Game.s,.5,"base")
	check(clock.visit(Game.s).is_empty(),"Do not count controller drift")
	clock.listen(event)
	for i in 100:clock.tick(Game.s,.5,"base")
	check(clock.visit(Game.s)=={"base":Clock.GRACE},"Idle time ends after twenty seconds")
	clock.listen(event)
	clock.suspend()
	clock.tick(Game.s,1,"explore")
	check(not clock.visit(Game.s).has("explore"),"Pause and focus loss cancel the active interval")
	clock.listen(event)
	clock.tick(Game.s,1,"space")
	clock.tick(Game.s,1,"dinner")
	check(not clock.visit(Game.s).has("dinner"),"No spill from orbit")
	clock.listen(event)
	clock.tick(Game.s,.5,"explore")
	for i in 40:clock.tick(Game.s,1,"combat",true)
	clock.tick(Game.s,.25,"dinner")
	clock.flush()
	check(not clock.problem and clock.total(clock.visit(Game.s))==60.75,"Holding an attack can span the idle timer")
	check(Clock.duration(3665)=="1 时 01 分" and Clock.duration(30)=="0 分 30 秒","Readable time, never rounding up")
	check(JSON.stringify(Game.s,"",false,true).sha256_text()==old,"Zero changes to save body and digest")
	Game.play_clock=clock
	var page:=Log.new()
	Game.settings.hints=true
	var tip:=page._get_tooltip(Vector2(1043,183))
	check(tip.contains("战斗    0 分 40 秒") and tip.contains("1 分 00 秒"),"Breakdown at the existing clock")
	page.chapter=1
	check(page._get_tooltip(Vector2(1043,183)).is_empty(),"No overlap with the second page")
	page.free()
	Game.play_clock=null
	var second:={"mode":"endless","visited":2,"seed_id":42}
	var third:={"mode":"endless","visited":3,"seed_id":42}
	var remote:={"mode":"endless","visited":4,"seed_id":420}
	clock.tick(second,1,"dinner",true)
	clock.tick(third,1,"explore",true)
	clock.tick(remote,1,"explore",true)
	clock.flush()
	clock.begin(1,true,false)
	clock.tick(Game.s,1,"dinner",true)
	clock.flush()
	check(clock.problem and clock.visit(Game.s).is_empty(),"A failed new save cannot erase the old slot timer")
	clock.begin(2,false)
	check(clock.visit(Game.s).is_empty(),"Different slot is independent")
	clock.begin(1,false)
	check(clock.visit(Game.s).combat==40 and clock.visit(Game.s).dinner==.25,"Round-trip restores exact seconds")
	check(clock.visit(second)=={"dinner":1.0} and clock.visit(third)=={"explore":1.0},"Return visit has its own ledger")
	check(clock.details(third).contains("本星历次    0 分 02 秒") and clock.details(third).contains("故事航程    1 分 00 秒"),"Planet totals exclude other seeds and modes")
	var fake:={"convoy":{"stage":2,"detour":true,"part":{"task":{"step":1}}}}
	check(Clock.operation(fake)=="echo","Record bypass time outside of boss combat")
	fake.convoy.detour=false
	check(Clock.operation(fake)=="intercept","Direct encounter time")
	fake.convoy.part=null
	fake.saga={"parts":{}}
	fake.wilds={"parts":{3:{"task":{"returning":false}}}}
	check(Clock.operation(fake)=="crown","Active hunting recorded once")
	fake.wilds.parts[3].task.returning=true
	check(Clock.operation(fake)=="","Returning to port is not field work")
	fake.reef={"parts":{2:{"task":{"returning":true}},3:{"task":{"phase":"siege"}},4:{"task":{}}}}
	check(Clock.operation(fake)=="king","A delivered city stays quiet during the following siege")
	fake.reef.parts[3].task.returning=true
	check(Clock.operation(fake)=="","Passing an unopened nest is transit")
	fake.reef.parts[4].task={"live":7}
	check(Clock.operation(fake)=="nest","Engaged brood gets its own counter")
	var total_before:=clock.total(clock.visit(Game.s))
	clock.tick(Game.s,.25,"explore",true,109,"reentry")
	clock.tick(Game.s,.5,"explore",true,110,"beacon")
	clock.tick(Game.s,.25,"explore",true,125,"tow")
	clock.tick(Game.s,.25,"combat",true,130,"intercept")
	clock.tick(Game.s,.5,"combat",true,160,"")
	clock.tick(Game.s,.75,"base",true,160,"intercept")
	clock.suspend()
	clock.tick(Game.s,.25,"combat",false,142,"intercept")
	clock.flush()
	clock.begin(1,false)
	check(clock.diagnostics(Game.s)=={"reentry":.25,"beacon":.5,"tow":.25,"intercept":.25,"b4":.25,"b5":.75,"b6":.25,"b7":.5},"Boundary sampling, no idling or menus in field")
	check(clock.total(clock.visit(Game.s))==total_before+2.50,"Activity overlap never inflates duration")
	check(clock.diagnostics(second).is_empty(),"No cross-planet playback")
	check(clock.details(Game.s).contains("专列现场"),"Local inspection")
	clock.tick(Game.s,.5,"explore",true,139,"city")
	clock.tick(Game.s,.5,"combat",true,153,"king")
	clock.tick(Game.s,1.,"combat",true,96,"nest")
	clock.flush()
	clock.begin(1,false)
	check(clock.details(Game.s).contains("沉城现场    0 分 02 秒"),"One reef subtotal across exploration and combat")
	check(clock.total(clock.visit(Game.s))==total_before+4.5,"Reef actions are subsets of time, never added twice")
	clock.begin(1,true)
	clock.begin(1,false)
	check(clock.diagnostics(Game.s).is_empty(),"New flight resets field counters")
	check(clock.visit(Game.s).is_empty() and clock.visit(second).is_empty(),"Replacing a campaign retires its own ledger")
	var file:=FileAccess.open(clock.folder.path_join("active-1.json"),FileAccess.WRITE)
	file.store_string("incomplete")
	file.close()
	clock.begin(1,false)
	check(clock.problem and clock.visit(Game.s).is_empty(),"Invalid ledger leaves the campaign usable")
	for name in DirAccess.get_files_at(clock.folder):DirAccess.remove_absolute(clock.folder.path_join(name))
	DirAccess.remove_absolute(clock.folder)
	print("LOCAL PLAY CLOCK · %d checks | %d failed"%[checks,failed])
	get_tree().quit(1 if failed else 0)
