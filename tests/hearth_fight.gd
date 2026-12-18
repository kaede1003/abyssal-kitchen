extends "res://tests/planet_sites_test.gd"
## One normal morning. No test winch, inventory injection during the fight,
## forced hits, skipped rounds or fabricated room state. The combat pilot
## only supplies movement, attack, jump and interaction inputs.
const Inputs=preload("res://tests/district_site_inputs.gd")
const Hearth=preload("res://game/world/hearth.gd")
const FOCUS:="R002"
var home_x:=0.0
var visit:=1
var film:=preload("res://tests/story_recorder.gd").new()


func _begin()->bool:
	Game.new_game("story",42)
	Game.s.repaired=3
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":1}
	for key in Game.s.gear:Game.s.gear[key]=4
	Dive.Arsenal.fit(Game.s,"pulse",["ward","overdrive"],4)
	Dive.Arsenal.Gems.fixture(Game.s,"pulse",["ember","echo"])
	Game.go("base")
	check(Game.move_district(visit),"Travel to district "+str(visit))
	Game.s.site_x=20
	check(Game.start_dive(),"Deploy east of the restaurant")
	_mount()
	hall=d.hearth.rooms[FOCUS]
	print("R002 at ",hall.chest," chest ",d.cave.tile(hall.chest.x,hall.chest.y))
	# The natural east shaft reaches the corridor one tile above its floor.
	for i in 360:
		if d.tile_at(d.actor).y>=hall.chest.y-3:break
		d.advance(STEP,0,true,false,Vector2.DOWN)
	for i in 45:d.advance(STEP)
	for i in 960:
		if Inputs.step(d,hall,i):break
		if trace and i%100==0:print("Door ",i," ",d.actor," ",hall.state)
	check(hall.state.open and hall.state.looted,"Solve the mechanism and collect its treasure")
	if not hall.state.looted:return false
	home_x=d.center_of(hall.chest).x-20*hall.dir
	check(d.hearth.tip(d,d.center_of(hall.chest)).contains("复燃"),"Hover available on opened chest")
	press(KEY_Y)
	check(d.hearth.task.get("id","")==FOCUS,"Y lights this chamber")
	print("Hearth ",d.hearth.chart," actor ",d.actor," drill ",d.drill_cell," hp ",d.hp," bag ",Game.s.bag)
	return not d.hearth.task.is_empty()


func _enemies()->Array:
	var result:=[]
	for m in d.fauna.mobs:
		if m.get("hearth","")==FOCUS:result.append([m.kind,m.p,m.hp])
	return result


func _reload()->void:
	d.sync_save()
	var before:Dictionary=d.hearth.task.duplicate(true)
	var actor:Vector2=d.actor
	var enemies:=_enemies()
	var bag:Dictionary=Game.s.bag.duplicate(true)
	var hp:float=d.hp
	var rank:=int(Game.s.world.get("hearths",{}).get(FOCUS,0))
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Storage accepts a real expedition")
	d.free()
	_mount()
	hall=d.hearth.rooms[FOCUS]
	check(d.actor.distance_to(actor)<.02 and is_equal_approx(d.hp,hp),"Rope and HP resume in the chamber")
	check(Game.s.bag==bag and hall.state.looted,"Loot persists through disk")
	check(rank==int(Game.s.world.get("hearths",{}).get(FOCUS,0)),"Finished rounds persist")
	check(enemies==_enemies(),"Same enemies survive reload")
	if before.is_empty():
		check(d.hearth.task.is_empty(),"Victory is permanent")
		return
	var task:Dictionary=d.hearth.task
	check(task.get("id")==FOCUS and task.get("armed")==before.armed,"Reload current warning")
	for key in ["hits","waves","charge","pulses","t","spawn","mark_x","mark_y","warn"]:
		check(is_equal_approx(task.get(key,-999.0),before[key]),key+" resumes")
	check(d.hearth.phase==rank,"Correct phase")
	press(KEY_Y)
	check(is_equal_approx(d.hearth.task.get("t",-1),before.t),"No duplicate restart")


func _play()->void:
	var h=d.hearth
	var task:Dictionary=h.task
	var x:=home_x
	if task.armed:
		match h.rule:
			0,1,5:
				# Cross between two clear floor positions. Switch back after the mark.
				x=home_x-48*hall.dir if (home_x-task.mark_x)*hall.dir<22 else home_x
			2:
				x=task.mark_x
				if task.warn<.39 and d.grounded and task.mark_y<d.actor.y-24:press(KEY_SPACE)
			7:x=task.mark_x
		if h.rule in [1,4] and task.warn<.42 and d.grounded:press(KEY_SPACE)
	var gap:float=x-d.actor.x
	var steer:=signf(gap) if absf(gap)>4.5 else 0.0
	var attack:Vector2=Vector2.ZERO
	# The ordinary assisted shot checks sight, surveyed tiles and obstacles.
	if not _enemies().is_empty() or (h.rule==6 and task.armed and task.warn<.28):
		attack=d.fauna.assist(Vector2(-hall.dir,0))
	if d.hp<80:press(KEY_1)
	if d.oxygen<30:press(KEY_2)
	d.advance(STEP,int(steer),false,false,Vector2.ZERO,attack,true)


func _picture(tag:String)->void:
	if shots.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var pic:=get_viewport().get_texture().get_image()
	check(pic.save_png(shots.path_join(tag+".png"))==OK,"Capture "+tag)


func _fight()->void:
	var kills:=int(Game.s.stats.get("kills",0))
	var before:=int(Game.s.stats.get("hearths",0))
	var cap:=Game.count("cap",true)
	var chips:=Game.count("chip",true)
	var shells:int=Game.s.magazines.scatter.reserve
	var pins:int=Game.s.magazines.lance.reserve
	var saved:=false
	var armed:=false
	var contacts:=0
	var correct:=0
	var clock:float=d.elapsed
	for i in 5400:
		var h=d.hearth
		if h.task.is_empty() or d.hp<=0:break
		var rank:int=h.phase
		var task:Dictionary=h.task
		if not saved and rank==0 and not _enemies().is_empty():
			saved=true
			await _picture("hearth-attack")
			_reload()
			continue
		if not armed and rank==1 and task.armed and task.warn<1.5:
			armed=true
			await _picture("hearth-seed")
			_reload()
			continue
		if trace and i%130==0:print(i," ",d.actor," ",Hearth.NAMES[h.rule]," enemy ",_enemies()," task ",task)
		var fired:float=d.strike_cooldown
		var warn:bool=task.armed
		_play()
		if i==0:
			var floor_cell:Vector2i=hall.chest+Vector2i.DOWN
			check(d.cave.tile(floor_cell.x,floor_cell.y)=="site_wall" and d.cave.hardness(floor_cell.x,floor_cell.y)>0.0,"Opening the chest does not drop the drillable plinth")
		if film.enabled:
			if not warn and task.armed:film.mark("warning")
			if fired<d.strike_cooldown:film.mark("volley")
			if h.phase!=rank:film.mark("ember "+str(h.phase))
			if i%5==0:await film.sample(2,true)
		if h.phase!=rank:
			contacts+=task.hits
			correct+=int(task.charge)
			check(task.hits==2 and task.waves==2 and task.charge>=2 and task.t>=Hearth.CYCLE,"Both waves and real objectives")
			check(Game.s.world.hearths[FOCUS]==rank+1,"Completed round recorded")
			if h.phase<Hearth.ROUNDS:check(Hearth.score(Game.s.world)==0,"Partial runs do not count as complete")
			print("Phase ",h.phase," time ",snappedf(d.elapsed-clock,.01)," kills ",task.hits," marks ",task.charge," hp ",d.hp)
	check(saved and armed,"Reloaded a live enemy and a later warning")
	check(d.hp>0 and d.hearth.task.is_empty() and Hearth.score(Game.s.world)==1,"All four rounds cleared")
	if Hearth.score(Game.s.world)!=1:
		print("Interrupted at ",d.actor," ",d.hearth.task," enemies ",_enemies()," card ",d.card)
		return
	check(contacts==8 and correct>=8 and int(Game.s.stats.get("kills",0))>=kills+8,"Eight confirmed defeats")
	check(Game.s.stats.hearths==before+1,"One completion")
	check(Game.count("cap",true)==cap+2 and Game.count("chip",true)==chips+1,"Exact fresh reward")
	check(Game.s.magazines.scatter.reserve==shells+6 and Game.s.magazines.lance.reserve==pins+3,"Ammunition reward")
	for j in 70:
		var dx:float=home_x-d.actor.x
		if absf(dx)<6:break
		d.advance(STEP,int(signf(dx)))
	check(d.actor.distance_to(d.center_of(hall.chest))<46,"At the beacon for replay test")
	await _picture("hearth-complete")
	d.show_card("map")
	var chart=d.hud.find_child("Chart",true,false)
	var found_lit:=false
	var found_stele:=false
	for pin in chart.pins:
		if pin.kind=="lit" and pin.p==hall.chest:found_lit=true
		if pin.kind=="stele_lit":found_stele=true
	check(found_lit,"Relit hearth shows lit beacon pin on cave map")
	check(found_stele or not hall.has("station"),"Echo stele shows resonated stele pin on cave map")
	await _picture("hearth-map")
	d.show_card("")
	_reload()
	var bag:Dictionary=Game.s.bag.duplicate(true)
	press(KEY_Y)
	d.advance(STEP)
	check(d.hearth.task.is_empty() and Game.s.bag==bag and Game.s.stats.hearths==before+1,"No payment on relight")
	check(d.hearth.tip(d,d.center_of(hall.chest)).contains("重燃"),"Permanent lit beacon")
	print("Hearth clear ",Game.s.bag," kills ",contacts," marks ",correct," hp ",d.hp," O2 ",d.oxygen)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://hearth-combat-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg.begins_with("--district="):visit=int(arg.trim_prefix("--district="))
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	if _begin():
		await _fight()
		if visit==1 and Game.s.stats.get("hearths",0)==1:await _cook()
	d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("HEARTH FIGHT · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))


func _cook()->void:
	const Meals=preload("res://game/core/shore_suppers.gd")
	const DinnerUI=preload("res://game/food/dinner.gd")
	const CampUI=preload("res://game/screen/camp.gd")
	d.sync_save()
	Game.finish_dive(false,abs(d.tile_at(d.actor).y))
	var letter:=Meals.request(Game.s)
	check(letter.left==0 and letter.dish=="soup" and Meals.fresh_for("soup"),"First eastern stove unlocks its letter with fresh haul")
	var arrive:=CampUI.new()
	arrive.size=preload("res://game/ui/ui.gd").RECT.size
	arrive.theme=preload("res://game/ui/ui.gd").make_theme()
	add_child(arrive)
	arrive.view._process(3.1)
	var found_debrief_note:=false
	if is_instance_valid(arrive.overlay):
		for node in arrive.overlay.find_children("*","Label",true,false):
			if node.text.contains("深井饭盒就绪") and node.text.contains("灯菇汤"):
				found_debrief_note=true
				break
	check(found_debrief_note,"Return debrief highlights ready Shore Suppers dish")
	await _picture("debrief-supper")
	arrive.free()
	check(Game.start_dinner(),"First stove to tonight's supper")
	Game.settings.hints=true
	var ui:=DinnerUI.new()
	ui.theme=preload("res://game/ui/ui.gd").make_theme()
	add_child(ui)
	ui.set_process(false)
	var soup_card=ui.menu[0]
	check(soup_card.id=="soup" and soup_card.supper and soup_card.supper_fresh,"Prep menu badges tonight's ready Shore Suppers dish")
	check(soup_card.button.tooltip_text.contains("深井饭盒") and soup_card.button.tooltip_text.contains("弥罗"),"Prep dish hover explains family letter reward")
	await _picture("dinner-supper")
	var shift=ui.shift
	check(shift.select("soup"),"Use the mushrooms just collected")
	shift.begin()
	var yeast:=Game.count("yeast")
	for i in 1000:
		shift.choose()
		shift.advance(.1)
		if shift.d.stage=="report":break
	check(shift.d.stage=="report" and shift.d.report.get("local_dishes",{}).get("soup",0)>0,"Pay for today's soup")
	ui._build()
	var receipt_banner=ui.layer.find_child("ShoreReceipt",true,false)
	check(receipt_banner!=null and receipt_banner.tooltip_text.contains("弥罗"),"Evening receipt previews Shore Suppers letter delivery")
	await _picture("receipt-supper")
	ui.free()
	Game.finish_dinner(shift.d.report)
	check(Meals.chapter(Game.s.world)==1 and Game.count("yeast")==yeast+shift.d.report.yeast+1,"First letter and separate gift")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and Meals.chapter(Game.s.world)==1,"Letter persists")
	print("Shore supper · ",Meals.TALES.LETTERS[visit][3])
