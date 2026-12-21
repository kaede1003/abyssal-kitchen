extends RefCounted
## Campaign controls. A replay may request only actions already available
## at the bench, on the surface and during a dinner. Its arguments are data,
## never script names, method names or patches to the player's inventory.
const Kit=preload("res://game/core/outfit.gd")
const Catalog=preload("res://game/core/catalog.gd")
const Dinner=preload("res://game/food/dinner.gd")
const Camp=preload("res://game/screen/camp.gd")
const RigBench=preload("res://game/screen/rig_bench.gd")
const Sales=preload("res://game/world/bazaar.gd")
const SurfaceWorld=preload("res://game/world/surface_world.gd")
const BOOKS:=["buy","upgrade","repair","fuel","launch"]


static func _gear(id:Variant)->bool:
	return id is String and (id in Kit.IDS or id in Catalog.GEAR or id in Catalog.SHOP)


static func accepts(phase:String,data:Array)->bool:
	if data.is_empty() or not data[0] is String:return false
	if phase=="dinner":
		return data==["serve"] or (data.size()==2 and data[0]=="dinner_speed" and data[1] is int and data[1] in [1,2,4,8])
	if phase!="base":return false
	match data[0]:
		"book":
			if data.size()!=3 or data[1] not in BOOKS:return false
			if data[1]=="buy":return data[2] is String and data[2] in Catalog.ITEMS
			if data[1]=="upgrade":return _gear(data[2])
			return data[2]==""
		"merchant_open":
			return data.size()==2 and data[1] is int and data[1] in [0,1]
		"merchant_buy":
			return data.size()==4 and data[1] is int and data[1] in [0,1] and data[2] is String and data[3] is int and data[3] in range(1,20)
		"rover_craft","rover_mount","chop","talk","surface_hunt":
			return data.size()==1
		"report","redeem":
			return data.size()==2 and data[1] is String and preload("res://game/core/commissions.gd").REPORTS.any(func(r):return r[0]==data[1])
		"rig_open":return data.size()==2 and data[1] is int and data[1] in range(3)
		"rig_fit":return data.size()==3 and data[1] is int and data[1] in range(3) and data[2] is bool
		"pattern","tune":return data.size()==2 and data[1] is int and data[1] in range(1,17)
		"trade":
			return data.size()==3 and data[1] is String and Catalog.can_buy(data[1]) and data[2] is int and data[2] in range(1,1000)
		"gear":return data.size()==2 and _gear(data[1])
		"well":return data.size()==2 and data[1] is int and absi(data[1])<=1000
		"repair","fuel","leave","launch","dismiss","shift":return data.size()==1
	return false


static func _book(camp,action:String,id:String)->bool:
	if is_instance_valid(camp.overlay):camp.close_modal(false)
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
			if is_instance_valid(camp.overlay):camp.close_modal(false)
			return true
		"merchant_open":
			if is_instance_valid(camp.overlay):camp.close_modal(false)
			var surf:=SurfaceWorld.ensure(Game.s,Game.cave_seed())
			var idx:int=data[1]
			if idx<0 or idx>=surf.shops.size():return false
			var st:Dictionary=surf.shops[idx]
			camp.view.move_to(roundi(float(st.x)))
			camp._open_surface_shop(st)
			return camp.modal_id=="market" and is_instance_valid(camp.overlay)
		"merchant_buy":
			if camp.modal_id!="market" or not is_instance_valid(camp.overlay):return false
			var surf:=SurfaceWorld.ensure(Game.s,Game.cave_seed())
			var idx:int=data[1]
			if idx<0 or idx>=surf.shops.size():return false
			var st:Dictionary=surf.shops[idx]
			for _i in int(data[3]):
				if not Sales.buy(null,st,str(data[2])):return false
			if camp.overlay.has_method("_refresh"):camp.overlay._refresh()
			return true
		"rover_craft":
			if not _bench(camp,3) or not Game.craft_rover():return false
		"rover_mount":
			if is_instance_valid(camp.overlay):camp.close_modal(false)
			var rover:=SurfaceWorld.ensure_rover(Game.s)
			if not rover.owned or rover.broken:return false
			if not rover.mounted:camp.view.move_to(roundi(float(rover.x)))
			return camp.toggle_rover()
		"talk":
			if is_instance_valid(camp.overlay):camp.close_modal(false)
			var layout:=SurfaceWorld.build_layout(Game.cave_seed(),SurfaceWorld.limit(Game.s))
			if layout.residents.is_empty():return false
			camp.view.move_to(roundi(float(layout.residents[0].x)))
			return camp.interact_surface()
		"chop":
			if is_instance_valid(camp.overlay):camp.close_modal(false)
			var surf:=SurfaceWorld.ensure(Game.s,Game.cave_seed())
			var layout:=SurfaceWorld.build_layout(Game.cave_seed(),SurfaceWorld.limit(Game.s))
			var prop:Dictionary={}
			for fp in layout.flora:
				if str(fp.kind) in ["tree","giant_shroom"] and not SurfaceWorld.is_flora_broken(Game.s,str(fp.id)):
					prop=fp
					break
			if prop.is_empty():return false
			camp.view.move_to(roundi(float(prop.x))-1)
			var r1:bool=camp.chop_nearest_tree()
			var r2:bool=camp.chop_nearest_tree()
			return r1 and r2
		"surface_hunt":
			if is_instance_valid(camp.overlay):camp.close_modal(false)
			camp.combat.ensure_foes(Game.cave_seed(),SurfaceWorld.limit(Game.s))
			var foe:Dictionary={}
			var best_d:=9999.0
			for f in camp.combat.foes:
				if bool(f.alive) and absf(float(f.wx))<best_d:
					best_d=absf(float(f.wx))
					foe=f
			if foe.is_empty():return false
			var stand_x:int=roundi(float(foe.wx)-(2.2 if float(foe.wx)>0.0 else -2.2))
			camp.view.move_to(stand_x)
			camp.rebuild()
			for _i in 24:
				if not bool(foe.alive):break
				var cur_px:float=float(SurfaceWorld.ensure(Game.s,Game.cave_seed()).player_x)
				if absf(float(foe.wx)-cur_px)>2.4:
					camp.view.move_to(roundi(float(foe.wx)-(1.8 if float(foe.wx)>0.0 else -1.8)))
				camp.combat.attack_cd=0.0
				camp.combat.attack(camp,float(foe.wx))
				camp.combat.tick(camp,0.12)
			camp.rebuild()
			return not bool(foe.alive)
		"well":
			if Game.s.evening:return false
			var x:int=clampi(int(data[1]),-int(SurfaceWorld.limit(Game.s)),int(SurfaceWorld.limit(Game.s)))
			var rover:=SurfaceWorld.ensure_rover(Game.s)
			camp.view.move_to(x)
			if rover.owned and rover.mounted and not rover.broken:
				rover.x=float(x)
			camp.rebuild()
			return Game.s.site_x==x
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
		"rig_open":
			if not Game.Rig.enabled(Game.s):return false
			if is_instance_valid(camp.overlay):camp.close_modal(false)
			camp.open_book(0)
			if not _bench(camp,0):return false
			camp.overlay.key_pressed(KEY_G)
			if not camp.overlay.confirm is RigBench:return false
			camp.overlay.key_pressed(KEY_1+data[1])
			return camp.overlay.confirm.selected==data[1]
		"rig_fit":
			if not _bench(camp,0) or not camp.overlay.confirm is RigBench:return false
			if camp.overlay.confirm.selected!=data[1]:return false
			var prior:=Game.Rig.rank(Game.s,data[1])
			if data[2] and Game.Rig.power(Game.s)!=-1:return false
			camp.overlay.key_pressed(KEY_X if data[2] else KEY_ENTER)
			return Game.Rig.power(Game.s)==data[1] if data[2] else Game.Rig.rank(Game.s,data[1])==prior+1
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
		"shift":
			var surf:=SurfaceWorld.ensure(Game.s,Game.cave_seed())
			surf.player_x=0.0
			return Game.s.evening and Game.start_dinner()
		_:return false
	if is_instance_valid(camp.overlay) and camp.overlay.has_method("_refresh"):
		camp.overlay._refresh()
	return true


# Scale the room's animation at the display clock while the expedition pilot
# retains its original 200 ms decision interval.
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
	if data[0]=="dinner_speed":
		screen._set_speed(int(data[1]))
		return true
	screen.shift.choose()
	screen.room.advance_story(.2)
	if screen.shift.d.stage!=screen.stage:screen._build()
	else:screen._refresh()
	return true
