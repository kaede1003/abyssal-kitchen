extends "res://tests/pad_test.gd"
## Combat preparation through live camp, controller, keyboard, and button routes.
## Optional --shots=/absolute/path. Never touch a campaign slot.
const Kit=preload("res://game/core/life_support.gd")
const Screen=preload("res://game/screen/life_support.gd")
const UI=preload("res://game/ui/ui.gd")
const PROOF:={"event/tune":1,"event/lens":1,"dish/shell":1,"dish/ember":1,"hunt/ram":1,"hunt/moth":1}


func _key(code:Key)->void:
	for pressed in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.pressed=pressed
		get_viewport().push_input(event,true)


func _fit(node:Node)->void:
	if node is Label and node.autowrap_mode!=TextServer.AUTOWRAP_OFF:
		check(node.get_line_count()<=2,"Two lines fit "+node.text)
		check(node.get_minimum_size().y<=node.size.y+1,"Height fits "+node.text)
	if node is Label and node.autowrap_mode==TextServer.AUTOWRAP_OFF:
		var width:=UI.FONT.get_string_size(node.text,0,-1,node.get_theme_font_size("font_size")).x
		check(width<=node.size.x+1,"Fits: "+node.text)
		check("Enter" not in node.text and "Esc" not in node.text,"No static input instructions")
	for child in node.get_children():_fit(child)


func _review()->void:
	var camp=app.screen
	_key(KEY_6)
	var sheet:=camp.overlay as Screen
	check(sheet!=null and not camp.hud.visible,"Direct access from surface")
	if not sheet:return
	check(Kit.slot(Game.s)==-1 and sheet.build_button.disabled,"No blueprint or gear on first arrival")
	await snap("01-locked")
	var before:int=Game.s.credits
	for i in 3:
		sheet.buttons[i].pressed.emit()
		check(sheet.selected==i and sheet.build_button.disabled,"Inspect locked path "+str(i))
		check(sheet.details.get_node("Lead").text==Kit.need(Game.s,i),"Depth hints for each path")
		check(sheet.details.get_node("Effect2").tooltip_text==Kit.tip(i,2),"Detailed level preview only on hover")
		_key(KEY_ENTER)
		_key(KEY_X)
		_fit(sheet)
	check(before==Game.s.credits and Kit.slot(Game.s)==-1,"No charge for failed build")
	_key(KEY_ESCAPE)
	check(not is_instance_valid(camp.overlay) and camp.hud.visible,"Back returns to camp")
	tap(JOY_BUTTON_LEFT_SHOULDER)
	check(camp.modal_id=="protection","Gamepad LB reaches workshop")
	tap(JOY_BUTTON_DPAD_DOWN)
	await snap("02-workshop")
	check(camp.overlay.frame.find_child("BattleKit",true,false)==null,"BattleKit removed from protection shop")
	_key(KEY_ESCAPE)
	_key(KEY_1)
	var tab_btn:Button=camp.overlay.frame.get_node_or_null("Tab_6")
	check(tab_btn!=null and not tab_btn.disabled,"Visible battle kit tab on workshop top bar")
	if tab_btn:tab_btn.pressed.emit()
	check(camp.modal_id=="life_support","Workshop top bar click opens life_support")
	_key(KEY_ESCAPE)
	check(camp.modal_id=="workshop","Back returns to workshop")
	_key(KEY_ESCAPE)
	_key(KEY_2)
	check(camp.modal_id=="protection" and camp.overlay.selected=="mask","Protection preserves previous kit")
	tap(JOY_BUTTON_Y)
	check(camp.modal_id=="life_support","Gamepad Y from workshop")
	sheet=camp.overlay as Screen
	if sheet==null:return
	Game.s.discoveries=PROOF.duplicate()
	tap(JOY_BUTTON_DPAD_RIGHT)
	check(sheet.selected==1 and sheet.build_button.disabled,"Recipe known, resources still required")
	tap(JOY_BUTTON_A)
	check(Game.s.credits==before and Kit.rank(Game.s,1)==0,"No partial payments for missing materials")
	Game.s.credits=8000
	for item in ["crystal","chip","yeast","meat","spice","ore","relic","stone","eel","cinder"]:
		Game.give(item,24)
	Game.s.discoveries={}
	tap(JOY_BUTTON_DPAD_LEFT)
	check(sheet.selected==0 and sheet.build_button.disabled,"Money cannot bypass exploration")
	tap(JOY_BUTTON_A)
	check(Game.s.credits==8000,"No charge when blocked")
	for i in 3:
		for lv in 2:
			Game.s.discoveries={}
			sheet.buttons[(i+1)%3].pressed.emit()
			tap(JOY_BUTTON_DPAD_LEFT)
			check(sheet.selected==i and sheet.build_button.disabled,"Unmet proof at each rank")
			_fit(sheet)
			Game.s.discoveries=PROOF.duplicate()
			tap(JOY_BUTTON_DPAD_RIGHT)
			tap(JOY_BUTTON_DPAD_LEFT)
			check(not sheet.build_button.disabled,"Valid route allows building")
			if i==0 and lv==0:
				tap(JOY_BUTTON_DPAD_RIGHT)
				await snap("03-feast")
				tap(JOY_BUTTON_DPAD_RIGHT)
				await snap("03-armor")
				tap(JOY_BUTTON_DPAD_RIGHT)
			if i==0 and lv==1:await snap("03-upgrade")
			if i==2 and lv==1:await snap("03-ready-2")
			var cost:=Kit.cost(Game.s,i)
			var held:={}
			for id in cost:held[id]=Game.count(id)
			if i==0:tap(JOY_BUTTON_A)
			elif i==1:sheet.build_button.pressed.emit()
			else:_key(KEY_ENTER)
			check(Kit.slot(Game.s)==i and Kit.rank(Game.s,i)==lv+1,"Only the newly built path becomes active")
			for id in held:check(Game.count(id)==held[id]-cost[id],"Exact payment "+id)
			_fit(sheet)
		check(sheet.build_button==null,"No further payments at cap")
	var final_cash:int=Game.s.credits
	_key(KEY_X)
	check(Kit.slot(Game.s)==-1,"Keyboard detach")
	tap(JOY_BUTTON_DPAD_LEFT)
	tap(JOY_BUTTON_X)
	check(Kit.slot(Game.s)==1,"Pad equip")
	sheet.buttons[0].pressed.emit()
	sheet.equip_button.pressed.emit()
	check(Kit.slot(Game.s)==0 and Game.s.credits==final_cash,"Switch for free")
	await snap("04-equipped")
	check(Game.storage.write(Game.slot,Game.s,true),"Write the isolated loadout")
	var saved:=Game.storage.load_slot(Game.slot)
	check(saved.get("support",{})==Game.s.support and Kit.valid(saved),"Restore both ranks and active module")
	tap(JOY_BUTTON_Y)
	check(camp.modal_id=="protection","Gamepad Y back to bench")
	tap(JOY_BUTTON_B)
	_key(KEY_6)
	check(camp.overlay.selected==Kit.slot(Game.s),"Reopens on equipped path")
	_key(KEY_6)
	check(camp.hud.visible and camp.modal_id.is_empty(),"Shortcut closes sheet")
	Game.s.world.journey=false
	_key(KEY_6)
	check(camp.modal_id.is_empty(),"Old maps cannot enter preparation")


func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	Game.test_mode=true
	Game.settings.motion=false
	Game.settings.hints=true
	Game.settings.autopause=false
	Game.storage.folder="user://kit-test-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	Game.new_game("story",42)
	Game.s.comics_seen=["ch1_call"]
	Game.s.tutorial_done=true
	Game.go("base")
	app=Main.new()
	add_child(app)
	app._mount("base")
	await get_tree().process_frame
	await _review()
	app.free()
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("PREPARATION · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
