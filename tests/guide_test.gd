extends SceneTree
## End-to-end checks for tabs, the page turn and the field guide's paths.
## godot --headless --script res://tests/guide_test.gd
var game
var camp
var guide
var out := ""
var checks := 0
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, subject: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		if errors<10:push_error(subject)


func _click(key: String) -> void:
	var button: Button = guide.find_child(key,true,false)
	if not button:
		_check(false,"Missing "+key)
		return
	var r := button.get_global_rect()
	_check(button.is_visible_in_tree() and not button.disabled and Rect2(0,0,1440,810).encloses(r),"Unreachable "+key)
	var position := r.get_center()
	var move:=InputEventMouseMotion.new()
	move.position=position
	move.global_position=position
	root.push_input(move,true)
	for pressed in [true,false]:
		var click:=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=pressed
		click.global_position=position
		click.position=position
		root.push_input(click,true)


func _key(code: Key) -> void:
	var key:=InputEventKey.new()
	key.keycode=code
	key.pressed=true
	root.push_input(key,true)


func _capture(name: String) -> void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(out.path_join("guide-"+name+".png"))==OK,"Save "+name)


func _all_paths() -> void:
	var db: Dictionary=game.Records.db()
	var count:=0
	var prior:Dictionary=game.s.book.duplicate(true)
	# Exercise all data links after collection as well as every locked record.
	game.s.book.seen.clear()
	for group in guide.GROUPS:
		for e in db[group]:
			var hidden:Dictionary=guide.Records.build(e)
			_check(guide._cell_tip(e)=="？？？" and guide._display(e)=="？？？","Concealed index "+e.id)
			for key in ["title","kind","site","location","note_title","note","foot"]:
				_check(hidden[key]=="？？？","No "+key+" in locked note "+e.id)
			_check(hidden.links.is_empty() and hidden.recipe.is_empty() and hidden.visit.is_empty(),"No locked links "+e.id)
	for group in guide.GROUPS:
		for e in db[group]:game.Records.award(game.s,e.id)
	for group in guide.GROUPS:
		for e in db[group]:
			var v: Dictionary=guide.Records.build(e)
			_check(not v.title.is_empty() and not v.site.is_empty() and not v.note.is_empty(),"Missing record "+e.id)
			for link in v.links:
				_check(not game.Records.row(link[0]).is_empty(),"Broken path from "+e.id)
			if e.zone==14 and not group in ["bosses","ruins","jobs"] and str(e.get("group",""))!="guard":
				_check(v.location.contains("55 m"),"Vault depth "+e.id)
			if group=="places":
				_check(v.note!=e.action and guide.Records.hint(e).contains("相邻"),"Seam rules "+e.id)
			if group=="jobs":
				_check(v.note!=e.clue and not guide.Records.hint(e).is_empty(),"No conceptual hint "+e.id)
			count+=1
	game.s.book=prior
	_check(count==824,"All six categories")
	var warden: Dictionary=game.Records.row(game.s.warden)
	var position: String=guide.Records.boss_position(warden)
	var column: int=guide.Records.Cave.vault_column(game.s.seed_id)
	_check(position.contains("44 m") and position.contains("%+d"%column),"Live guardian position")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):out=arg.trim_prefix("out=")
	if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
	game=root.get_node("Game")
	game.test_mode=true
	game.settings.autopause=false
	game.settings.motion=false
	game.settings.hints=false
	game.s=game._initial("story",42)
	game.s.phase="base"
	camp=load("res://game/screen/camp.gd").new()
	camp.size=Vector2(1440,810)
	camp.theme=load("res://game/ui/ui.gd").make_theme()
	root.add_child(camp)
	await process_frame
	_key(KEY_G)
	_check(camp.modal_id=="book","G opens book")
	guide=camp.overlay.panel
	_all_paths()
	game.settings.motion=true
	for i in [1,2,3,4,5,0]:
		_click("Group_%d"%i)
		_check(guide.group==i and guide.active_tab==i,"Physical bookmark %d"%i)
		_check(guide.fold.visible,"Fold begins")
		guide.fold._tween.custom_step(.12)
		guide._motion.custom_step(.12)
		_check(guide.fold.progress>0 and guide.fold.progress<1 and guide.bookmarks[i].position.x<20,"Paper and bookmark motion")
		if i==2:
			guide.fold._tween.pause()
			await _capture("turn")
		guide.fold._tween.custom_step(.9)
		guide._motion.custom_step(.9)
		_check(not guide.fold.visible,"Fold completes")
	_click("Next")
	_check(guide.page==1,"Next page")
	guide.fold._tween.custom_step(.5)
	game.settings.motion=false
	_click("Entry_C031")
	var masked:Button=guide.find_child("Entry_C031",true,false)
	_check(masked.get_meta("hover_text")=="？？？" and masked.accessibility_name=="？？？","Mask tooltip and accessibility name")
	_check(masked.has_node("Silhouette") and guide.paper.find_children("Silhouette","Control",true,false).size()==21,"Selection keeps all masks")
	_check(not guide.paper.find_child("Action",true,false) and not guide.paper.find_child("Link_D031",true,false),"No action or links in an unopened entry")
	_click("Star")
	_check(game.s.book.stars.has("C031") and not game.s.book.seen.has("C031"),"Favorite preview without unlocking")
	game.observe("C031")
	game.give("D031")
	guide._refresh()
	_click("Link_D031")
	var product:Button=guide.find_child("Link_P031",true,false)
	_check(product.has_node("Silhouette") and product.get_meta("hover_text")=="？？？","Concealed product link")
	var caption:String=guide.find_child("Action",true,false).get_meta("hover_text")
	_check(not caption.contains(game.Records.row("P031").name) and caption.contains("？？？"),"Ingredient action keeps product secret")
	_click("Link_P031")
	_check(not guide.paper.find_child("Action",true,false),"Uncrafted preview stays masked")
	_check(guide.pick=="P031" and guide.group==1,"Species to ingredient to product")
	_click("Return")
	_check(guide.pick=="D031","Return to ingredient")
	guide.handle_back()
	_check(guide.pick=="C031" and guide.page==1,"Restore index and selection")
	_click("Action")
	_check(game.count("P031")==1 and game.count("D031")==0,"Prepare amber pudding")
	_click("Filter_2")
	_check(guide.matches.size()==1,"Favorites")
	_click("Star")
	_check(guide.matches.is_empty(),"Favorite removal")
	_click("Reset")
	_click("NextZone")
	_check(guide.zone==1 and guide.matches.is_empty(),"Habitat filter does not identify unobserved species")
	for n in range(1,11):game.observe("C%03d"%n)
	guide._refresh()
	_check(guide.zone==1 and guide.matches.size()==10,"Habitat filter after observing all ten")
	_click("PrevZone")
	guide._open("Q003")
	_check(not guide.paper.find_child("Action",true,false),"No job details until the subject is found")
	game.give("O001",2)
	guide._refresh()
	_click("Action")
	_check(game.s.book.seen.has("Q003") and game.count("O001")==0,"Job payment")
	game.record_ruin("R009")
	guide._open("R009")
	_click("Link_A009")
	_click("Action")
	_check(game.s.exhibit=="A009","Display recovered relic")
	_click("Action")
	_check(game.s.exhibit.is_empty(),"Store displayed relic")
	_click("Group_4")
	_click("Entry_B014")
	await _capture("warden")
	_key(KEY_H)
	_check(camp.modal_id=="medals","Medal navigation")
	camp.close_modal()
	camp.open_device("book")
	_key(KEY_B)
	_check(camp.modal_id=="pack","Pack navigation")
	camp.close_modal()
	camp.open_device("book")
	_key(KEY_G)
	_check(not is_instance_valid(camp.overlay),"Close notebook")
	camp.free()
	await root.get_node("Sound").shutdown()
	print("GUIDE INTERACTION · %d checks | %d failed"%[checks,errors])
	quit(1 if errors else 0)
