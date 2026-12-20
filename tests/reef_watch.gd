extends "res://tests/story_campaign.gd"
## --reef-slots=/run/reef --reef-start=2 --pick=0 --king-pick=1
## 0 kelp, 1 kiln, 2 city and guardian, 3 guardian only (still plays
## the city from the same save). --city-only recalls with just the seal.
## --overnight with --reef-start=2 returns to serve dinner, reloads the
## next morning and visits the guardian alone via the already dug shaft.
## --action-only omits the approach, --dive-only omits camp and dinner.
var dive_only:=false
var action_only:=false
var _focus:=-1
var _record:=false


func _campaign()->bool:
	var pick:=0
	var king_pick:=0
	var city_only:=false
	var overnight:=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--reef-start="):_focus=int(arg.trim_prefix("--reef-start="))
		if arg.begins_with("--pick="):pick=int(arg.trim_prefix("--pick="))
		if arg.begins_with("--king-pick="):king_pick=int(arg.trim_prefix("--king-pick="))
		if arg=="--action-only":action_only=true
		if arg=="--dive-only":dive_only=true
		if arg=="--city-only":city_only=true
		if arg=="--overnight":overnight=true
	dive_only=dive_only or action_only or _focus==3
	if not _check(_focus in range(4) and pick in [0,1] and king_pick in [0,1] and (not city_only or _focus==2),"Choose an area and its ending"):return false
	if overnight and not _check(_focus==2 and not city_only and not dive_only,"Two full days require the lower shaft and dinner"):return false
	var index:=mini(_focus,2)
	var slots=ReefInputs.snapshots(self)
	slots.first=index+1
	if not _check(slots.folder.is_absolute_path() and slots.resume(self),"Resume the pre-reef save"):return false
	var picks:=[-1,-1,pick,king_pick]
	for i in 2:picks[i]=Game.s.world.atlas.get("reef",{}).get(str(i),{}).get("choice",-1)
	picks[index]=pick
	sections.last=1
	_record=film.enabled
	var day:int=Game.s.day
	if not await ReefInputs.visit(self,index,picks,true,city_only or overnight):return false
	if not overnight:return true
	var book:Dictionary=Game.s.world.atlas.reef
	if not _check(Game.s.day==day+1 and book["2"].day==day and not book.has("3"),"Only the city was cleared yesterday"):return false
	if not await ReefInputs.visit(self,3,picks,true):return false
	book=Game.s.world.atlas.reef
	if not _check(Game.s.day==day+2 and book["2"].day==day and book["3"].day==day+1,"The second visit does not repay the city"):return false
	print("Reef overnight · city day ",day," · king day ",day+1," · city choice ",book["2"].choice," · king choice ",book["3"].choice," · paid once true")
	return true


func _enter(shaft:int)->bool:
	if dive_only:film.enabled=false
	var ok:=await super._enter(shaft)
	film.enabled=_record and _focus!=3
	return ok


func _reach(d,item:Dictionary,station:bool)->bool:
	if item.index==_focus:film.enabled=_record and not action_only
	var ok:=await super._reach(d,item,station)
	film.enabled=_record and item.index>=_focus
	return ok
