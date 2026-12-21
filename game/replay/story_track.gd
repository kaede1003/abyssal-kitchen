extends RefCounted
## Campaign controls. A replay may request only actions already available
## at the bench, on the surface and during a dinner. Its arguments are data,
## never script names, method names or patches to the player's inventory.
const Kit=preload("res://game/core/outfit.gd")
const Catalog=preload("res://game/core/catalog.gd")
const Dinner=preload("res://game/food/dinner.gd")
const Camp=preload("res://game/screen/camp.gd")
const BOOKS:=["buy","upgrade","repair","fuel","launch"]


static func _gear(id:Variant)->bool:
	return id is String and (id in Kit.IDS or id in Catalog.GEAR or id in Catalog.SHOP)


static func accepts(phase:String,data:Array)->bool:
	if data.is_empty() or not data[0] is String:return false
	if phase=="dinner":return data==["serve"]
	if phase!="base":return false
	match data[0]:
		"book":
			if data.size()!=3 or data[1] not in BOOKS:return false
			if data[1]=="buy":return data[2] is String and data[2] in Catalog.ITEMS
			if data[1]=="upgrade":return _gear(data[2])
			return data[2]==""
		"report","redeem":
			return data.size()==2 and data[1] is String and preload("res://game/core/commissions.gd").REPORTS.any(func(r):return r[0]==data[1])
		"pattern","tune":return data.size()==2 and data[1] is int and data[1] in range(1,17)
		"trade":
			return data.size()==3 and data[1] is String and Catalog.can_buy(data[1]) and data[2] is int and data[2] in range(1,1000)
		"gear":return data.size()==2 and _gear(data[1])
		"well":return data.size()==2 and data[1] is int and absi(data[1])<=1000
		"repair","fuel","leave","launch","dismiss","shift":return data.size()==1
	return false


static func _book(camp,action:String,id:String)->bool:
	if is_instance_valid(camp.overlay):camp.close_modal()
	match action:
		"buy":camp.open_book(2,id)
		"upgrade":
			if id in Kit.IDS:
				camp.open_device("protection")
				if camp.modal_id!="protection":return false
				camp.overlay._select(id)
			else:camp.open_book(1 if id in Catalog.SHOP else 0,id)
		"repair","fuel","launch":camp.open_book(3)
	return is_instance_valid(camp.overlay)


static func _bench(camp,page:int,id:="")->bool:
	if camp.modal_id!="workshop" or not is_instance_valid(camp.overlay):return false
	return camp.overlay.page==page and (id.is_empty() or camp.overlay.pick[page]==id)


static func _base(camp,data:Array)->bool:
	match data[0]:
		"book":return _book(camp,data[1],data[2])
		"dismiss":
			if is_instance_valid(camp.overlay):camp.close_modal()
			return true
		"well":
			if Game.s.evening or not camp.stops().has(data[1]):return false
			camp.view.move_to(data[1])
			camp.rebuild()
			return Game.s.site_x==data[1]
		"report":
			camp._supply_report(data[1])
			if camp.modal_id!="journey" or camp.overlay.page!=4 or camp.overlay.rows.is_empty():return false
			var offer:Dictionary=camp.overlay.rows[camp.overlay.selected]
			return offer.key==data[1] and offer.ready
		"redeem":
			if camp.modal_id!="journey" or camp.overlay.page!=4 or camp.overlay.rows.is_empty():return false
			var offer:Dictionary=camp.overlay.rows[camp.overlay.selected]
			if offer.key!=data[1] or not offer.ready:return false
			camp.overlay._claim(false)
			return Game.s.get("commissions",{}).get(data[1])=="gear"
		"tune":
			if camp.modal_id!="chapters" or not is_instance_valid(camp.overlay) or not is_instance_valid(camp.overlay.inlays):return false
			var page=camp.overlay.inlays
			if page.bands.is_empty() or page.bands[page.selected].zone!=data[1]:return false
			var focus=preload("res://game/core/inlays.gd")
			if not focus.ready(Game.s,data[1]):return false
			var old:bool=focus.tuned(Game.s,data[1])
			page.key_pressed(KEY_X)
			return focus.tuned(Game.s,data[1])!=old
		"pattern":
			if not preload("res://game/core/inlays.gd").enabled(Game.s):return false
			camp.open_device("chapters")
			if camp.modal_id!="chapters":return false
			camp.overlay._inlays()
			var book=camp.overlay.inlays
			if not is_instance_valid(book):return false
			for i in book.bands.size():
				if book.bands[i].zone==data[1]:
					book._choose(i)
					return true
			return false
		"trade":
			if not _bench(camp,2,data[1]) or not Game.trade(data[1],true,data[2]):return false
		"gear":
			if data[1] in Kit.IDS:
				if camp.modal_id!="protection" or not is_instance_valid(camp.overlay):return false
				if camp.overlay.selected!=data[1] or not Kit.purchase(data[1]):return false
			elif not _bench(camp,1 if data[1] in Catalog.SHOP else 0,data[1]) or not Game.upgrade(data[1]):
				return false
		"repair":
			if not _bench(camp,3) or not Game.repair():return false
		"fuel":
			if not _bench(camp,3) or not Game.make_fuel("yeast"):return false
		"leave":
			if not _bench(camp,3) or not Game.can_leave():return false
			camp.overlay._leave()
			return is_instance_valid(camp.overlay.confirm)
		"launch":return _bench(camp,3) and is_instance_valid(camp.overlay.confirm) and Game.launch()
		"shift":return Game.s.evening and Game.start_dinner()
		_:return false
	camp.overlay._refresh()
	return true


# Scale the room's animation at the display clock while the expedition pilot
# retains its original 200 ms decision interval. Waiting in prep lets the
# shuttle dock before the queue starts, as in a normal night.
static func tick(screen)->void:
	if not screen is Dinner or screen.closing:return
	if screen.stage!="service":
		screen._process(1./60.)
		return
	screen.stage_time+=1./60.
	screen.room.animate(1./60.)
	screen.speech_left-=1./60.
	if is_instance_valid(screen.speech):
		if screen.speech_left<=0.:
			screen.speech.queue_free()
			screen.speech=null
		elif Game.settings.motion:screen.speech.modulate.a=minf(1.,screen.speech_left*5.)


static func command(screen,phase:String,data:Array)->bool:
	if phase!=Game.s.phase or not accepts(phase,data):return false
	if phase=="base":return screen is Camp and _base(screen,data)
	if not screen is Dinner or screen.stage!="service":return false
	screen._choose()
	screen.room.advance_story(.2)
	if screen.shift.d.stage!=screen.stage:screen._build()
	else:screen._refresh()
	return true
