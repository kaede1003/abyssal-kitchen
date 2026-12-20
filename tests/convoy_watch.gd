extends "res://tests/story_campaign.gd"
## Start at a real pre-convoy morning for the review movie. The separate
## --planet=N probes use an explicit late equipment fixture, never a story clock.
const Letter=preload("res://game/food/convoy_letter.gd")


func _ticket(camp)->bool:
	_press(camp,KEY_F)
	if not _check(camp.modal_id=="chapters","Open journal"):return false
	film.mark("journal")
	await film.hold(2.)
	_press(camp.overlay,KEY_9)
	if not _check(camp.modal_id=="convoy","Open ticket"):return false
	if crossroads and not Game.Convoy.logbook(Game.s).get("paid",false):
		_press(camp.overlay,KEY_X)
	film.mark("night train")
	if film.enabled:
		for frame in film.total(4.):
			camp.overlay._process(DT)
			await film.sample()
	return true


func _campaign()->bool:
	var star:=0
	var whale:=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--planet="):star=arg.trim_prefix("--planet=").to_int()
		if arg=="--whale":whale=true
	if sections.first:
		if not _check(sections.first==7 and sections.resume(self),"Resume pre-convoy morning"):return false
	else:
		Game.new_game("endless",star if star else 51)
		Game.go("base")
		Game.s.protection={"bit":7,"mask":3,"rod":3,"lamp":3,"shell":3,"jet":3}
		for k in Game.s.gear:Game.s.gear[k]=4
		Game.Arsenal.fit(Game.s,"pulse",[],3)
	var trip:Dictionary=Game.Convoy.manifest(Game.s)[0]
	trip.picks=[1,0,1] if relic_route else ([1,1,1] if whale else [0,0,0])
	if crossroads:trip.picks[2]=2
	print("TRAIN ",Game.s.seed_id," leg depths ",Game.Convoy.manifest(Game.s).map(func(row):return row.y)," picks ",trip.picks)
	var camp=film.mount(Camp)
	if not await _ticket(camp):
		camp.free()
		return false
	_press(camp.overlay,KEY_ENTER)
	camp.free()
	if not _check(Game.s.world.district==trip.port and Game.s.site_x==trip.x and Game.s.phase=="base","Journal brings ship to winch"):return false
	if not await _sortie(209,trip):return false
	if not _check(Game.Convoy.logbook(Game.s).get("paid",false),"Convoy reached the surface"):return false
	if not sections.first:return true
	if not await _dinner():return false
	var note:=Letter.text(Game.Convoy.logbook(Game.s))
	if not _check(not note.is_empty(),"Actual dinner result in letter"):return false
	print("LETTER ",note)
	if not _save():return false
	var review=film.mount(Camp)
	var ok:=await _ticket(review)
	if ok:
		_press(review.overlay,KEY_ENTER)
		ok=_check(review.modal_id=="chapters","Ticket returns to journal")
	review.free()
	return ok
