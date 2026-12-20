extends "res://tests/local_meals_test.gd"
## Test station achievements with one real closing receipt. The survey and
## prior recipe records are fixtures, independent from the live service.
const D=preload("res://game/core/districts.gd")
const Dinner=preload("res://game/food/dinner.gd")
const UI=preload("res://game/ui/ui.gd")


func seed_survey(previous:int,wells:int,dishes:int)->void:
	begin()
	var w:Dictionary=Game.s.world
	if previous:
		w.atlas.stars["0"]=previous
		w.atlas.done["0"]=1
	w.sites={"progress":{}}
	for i in 12:w.sites.progress["R%03d"%(i+1)]={"looted":true,"open":true}
	w.soundings={}
	for i in wells:w.soundings[str(10*i)]=40
	w.elites={"26":1,"58":1,"92":1}
	w.salvage={"pearls":1,"antitoxin":1,"cinder":1}
	Game.s.boss_dead=true
	if dishes:
		w.tavern={}
		for i in dishes:w.tavern[["grill","feast","rice"][i]]=1
	Game.s.day=2


func close_case(old:int,wells:int,dishes:int,tier:int,chip:int,carapace:int,fresh:=false)->void:
	seed_survey(old,wells,dishes)
	if fresh:land({"cap":2})
	check(Game.start_dinner(),"Open for a new night")
	var room:=Dinner.new()
	room.theme=UI.make_theme()
	add_child(room)
	room.set_process(false)
	var shift:Shift=room.shift
	check(shift.select("soup" if fresh else "bread") and shift.begin(),"Select the actual course")
	for i in 1100:
		shift.choose()
		shift.advance(.1)
		if shift.d.stage=="report":break
	var r:Dictionary=shift.d.report
	check((r.get("local_meals",0)>0)==fresh,"Today's catch matches receipt")
	var before:=Game.s.duplicate(true)
	var shown:=room._m5_receipt(r)
	room._build()
	var banner=room.layer.find_child("ShoreReceipt",true,false)
	var text:String=shown.get("tip","")
	check((banner!=null)==(tier>old),"Banner follows the actual promotion")
	if banner!=null:check(banner.tooltip_text==text,"Rendered tooltip has every reward")
	check(text.contains("模组 ×2")==bool(chip),"Announce chip payment once")
	check(text.contains("甲核 ×1")==bool(carapace),"Announce carapace once")
	check(not shown.is_empty()==(tier>old),"Correct preview visibility")
	check(room._m5_receipt(r)==shown and Game.s==before,"Repeated forecasting has no side effects")
	room.free()
	var chips:=Game.count("chip")
	var cores:=Game.count("carapace")
	Game.finish_dinner(r)
	var w:Dictionary=Game.s.world
	check(w.atlas.stars.get("0",0)==tier,"Receipt tier equals final state")
	check(w.atlas.pages["0"].food==dishes+int(fresh),"Snapshots count prior and current recipes")
	check(Game.count("chip")==chips+chip and Game.count("carapace")==cores+carapace,"Actual grants reconcile")
	D.supper(Game,r)
	check(Game.count("chip")==chips+chip and Game.count("carapace")==cores+carapace,"Back-to-back settlement cannot duplicate")


func concurrent_letter()->void:
	const Letters=preload("res://game/core/shore_suppers.gd")
	seed_survey(1,9,2)
	var w:Dictionary=Game.s.world
	var dish:=Letters.course(Game.s,0)
	w.tavern={"feast":1,"rice":1}
	w.atlas.kitchen={"stamps":{"0":1},"layers":{"0":1},"count":1,"pages":0}
	w.sites.layout=[]
	for i in 32:w.sites.layout.append([i+1,5,4*i,1,0])
	land({"cap":2,"meat":2})
	check(Game.start_dinner(),"Family order and a district upgrade on the same night")
	var room:=Dinner.new()
	room.theme=UI.make_theme()
	add_child(room)
	room.set_process(false)
	var shift:Shift=room.shift
	check(shift.select(dish) and shift.begin(),"Select the family's requested food")
	for i in 1100:
		shift.choose()
		shift.advance(.1)
		if shift.d.stage=="report":break
	var r:Dictionary=shift.d.report
	var shown:=room._m5_receipt(r)
	var text:String=shown.get("tip","")
	check(text.contains("来信") and text.contains("模组 ×2") and text.contains("甲核 ×1"),"Beacon upgrade and the family letter share a single receipt")
	check(Letters.chapter(w)==0,"Preview does not deliver the family's letter")
	room.free()
	var yeast:=Game.count("yeast")
	var chip:=Game.count("chip")
	var core:=Game.count("carapace")
	Game.finish_dinner(r)
	check(Letters.chapter(w)==1 and Game.count("yeast")==yeast+1,"Letter and gift settled")
	check(Game.count("chip")==chip+2 and Game.count("carapace")==core+1,"Both beacon rewards paid as well")


func _ready()->void:
	Game.test_mode=true
	Game.settings.hints=true
	Sound.set_levels(0,0,0)
	close_case(0,4,1,1,0,0)
	close_case(1,5,2,2,2,0)
	close_case(1,9,3,3,2,1)
	close_case(0,9,3,3,2,1)
	close_case(2,9,3,3,0,1)
	close_case(3,9,3,3,0,0)
	close_case(0,9,0,0,0,0)
	close_case(1,9,2,3,2,1,true)
	concurrent_letter()
	seed_survey(0,9,0)
	var forged:={"local_meals":1,"local_dishes":{"soup":1}}
	check(not D.supper_preview(Game.s,forged,false).upgraded,"Reported fresh servings require a real landing")
	await Sound.shutdown()
	print("SHORE RECEIPTS · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
