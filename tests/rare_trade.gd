extends Node
## Integration checks for material sourcing. Uses an isolated test session.
const Camp=preload("res://game/screen/camp.gd")
const UI=preload("res://game/ui/ui.gd")
const Shop=preload("res://game/world/bazaar.gd")
const Outfit=preload("res://game/core/outfit.gd")
const Source=preload("res://game/screen/material_source.gd")
const Track=preload("res://game/replay/story_track.gd")
const Inlays=preload("res://game/core/inlays.gd")
var checks:=0
var errors:=0
var shots:=""


func check(ok:bool,reason:String)->bool:
	checks+=1
	if not ok:
		errors+=1
		push_error(reason)
	return ok


func _photo(label:String)->void:
	if not shots:return
	for i in 3:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(label+".png"))==OK,"Capture "+label)


func _sales(mode:String)->void:
	Game.new_game(mode,42)
	Game.go("base")
	Game.s.market=true
	Game.s.market_left=2
	Game.s.credits=900000
	var state:=Game.s.duplicate(true)
	for id in ["crystal","chip","relic"]:
		check(not Game.Catalog.can_buy(id) and Game.Catalog.ITEMS[id][4]>0,"Reference value is not an offer")
		for n in [1,3,999]:
			check(not Game.trade(id,true,n) and not Track.accepts("base",["trade",id,n]),"No warehouse or replay purchase")
		check(Shop.quote(null,{},id).is_empty() and not Shop.buy(null,{},id),"Black market never sells rare parts")
		for k in Shop.GOODS.size():
			check(Shop.quote(null,{"kind":k},id).is_empty(),"No subterranean listing")
	check(Game.s==state,"All failed trades are side-effect free")
	check(Game.trade("ore",true,4) and Game.trade("cap",true),"Staples still available")
	for id in ["crystal","chip","relic"]:
		Game.give(id,2)
		var n:=Game.count(id)
		check(Game.trade(id,false,2) and Game.count(id)==n-2,"Salvage may be sold")
		check(not Game.trade(id,true,2),"No buyback")


func _guide()->void:
	Game.new_game("story",42)
	Game.go("base")
	Game.s.credits=4000
	Game.s.discoveries={"event/tune":42,"harvest/pearls":42,"event/pollinate":42}
	Game.s.protection={"bit":1}
	var camp:=Camp.new()
	camp.theme=UI.make_theme()
	UI.place(self,camp,UI.RECT)
	var state:=Game.s.duplicate(true)
	camp.open_book(2,"relic")
	var shelf=camp.overlay.frame.get_node("Content")
	check(not shelf.has_node("TradeBuy") and shelf.has_node("SellOnly_relic"),"Sell only")
	await _photo("warehouse")
	shelf.get_node("SupplyReport_relic").pressed.emit()
	if not check(camp.modal_id=="journey" and camp.overlay.page==4,"Reach commissions"):
		camp.free()
		return
	check(camp.overlay.rows[camp.overlay.selected].key=="event/pollinate","Eligible report beats earlier, unrelated offers")
	check(state==Game.s,"Opening a report cannot spend, redeem or relocate")
	await _photo("commission")
	camp.open_device("protection")
	var bench=camp.overlay
	check(not bench.stock.has("chip") and not bench.stock.has("crystal"),"No cash restock links")
	check(not Outfit.restock("bit","chip") and not Outfit.restock("bit","crystal"),"No automatic restocking")
	await _photo("outfit")
	bench.frame.get_node("SupplyReport_chip").pressed.emit()
	var report=camp.overlay
	check(report.page==4 and report.rows[report.selected].key=="event/tune","Drill leads to a useful report")
	check(state==Game.s,"Previewing materials leaves the decision to the player")
	report._claim(false)
	check(Game.s.credits==state.credits and Game.count("chip")==1 and Game.count("crystal")==1,"Choose supplies instead of cash")
	check(Source.source("chip").key=="event/pollinate","Claimed offers do not reappear")
	check(not Game.Commissions.take(Game,"event/tune",false),"No repeated claims")
	check(Outfit.purchase("bit") and Game.count("chip")==0 and Game.count("crystal")==0,"Fit drill with actual report materials")
	Game.s.protection.bit=6
	Game.s.gear.rope=4
	camp.open_device("protection")
	check(camp.overlay.frame.has_node("Blueprint") and camp.overlay.lead.is_empty(),"Missing blueprint hides overlapping material hints")
	await _photo("blueprint")
	camp.free()


func _translations()->void:
	var original:=L10n.current
	var tables:={}
	for name in ["salvage","inlays"]:
		tables.merge(JSON.parse_string(FileAccess.get_file_as_string("res://game/i18n/"+name+".json")))
	var kit:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://game/i18n/dive.json"))
	for equipment in Inlays.TARGET.slice(1):
		if not tables.has(equipment):tables[equipment]=kit[equipment]
	for i in L10n.CODES.size():
		var code:String=L10n.CODES[i]
		L10n._activate(code)
		for phrase in tables:
			var expected:String=phrase if i==0 else tables[phrase][i-1]
			var actual:=L10n.t(phrase.replace("%d","3"))
			expected=expected.replace("%d","3").replace("’","'").replace("₂","2")
			check(actual==expected,"Locale "+code+" · "+phrase+" · "+actual)
		for line in [Inlays.NAMES,Inlays.BONUS,Inlays.TARGET,Inlays.TASK]:
			for text in line.slice(1):
				check(tables.has(text) and not L10n.t(text).is_empty(),"Inlay "+code+" · "+text)
	L10n._activate(original)


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=false
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	_sales("story")
	_sales("endless")
	await _guide()
	_translations()
	await Sound.shutdown()
	print("RARE TRADE · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors!=0))
