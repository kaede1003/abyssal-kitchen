extends Node
## --source=/absolute/morning-07.bin --out=/absolute/02.akrep
## Each segment starts at a real UI boundary. All actions run via the game's
## playback dispatcher before the tape is written. No synthetic inventory.
const Tape=preload("res://game/replay/tape.gd")
const Actions=preload("res://game/replay/actions.gd")
const Camp=preload("res://game/screen/camp.gd")
const Dinner=preload("res://game/food/dinner.gd")
const UI=preload("res://game/ui/ui.gd")
var main:={}
var pointer:=Vector2.INF
var buttons:=0
var view:SubViewport
var tape:=Tape.new()
var passage:Dictionary
var parts:Array=[]
var ticks:=0
var errors:=0
var checks:=0

func _ready()->void:
	_run.call_deferred()

func _check(value:bool,why:String)->bool:
	checks+=1
	if not value:
		errors+=1
		push_error(why)
	return value

func _load_morning(path:String)->bool:
	var snap:=FileAccess.open_compressed(path,FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	if not snap:return false
	var run:Dictionary=snap.get_var()
	snap.close()
	var file:=FileAccess.open(Game.storage._path(1),FileAccess.WRITE)
	if not file:return false
	file.store_buffer(run.save)
	file.close()
	if not Game.read_slot(1) or Game.storage.recovered:return false
	var data:=Game.s.duplicate()
	data.erase("saved_at")
	print("Morning ",Game.s.day," #",run.id,"  credits ",Game.s.credits,"  supplies ",Game.s.consumables,"  support ",Game.s.get("support",{}),"  field notes ",Game.s.book.seen.size(),"  badges ",Game.s.book.earned.size())
	return JSON.stringify(data,"",true,true).sha256_text()==run.id and Game.s.phase=="base" and not Game.s.evening

func _run()->void:
	var source:=""
	var out:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--source="):source=a.trim_prefix("--source=")
		if a.begins_with("--out="):out=a.trim_prefix("--out=")
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.previous=""
	Game.storage.folder="user://port-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	if not _check(_load_morning(source),"Expected an intact morning checkpoint"):
		get_tree().quit(1)
		return
	Game.replay_playing=true
	Game.settings.motion=true
	view=SubViewport.new()
	view.size=Vector2i(1440,810)
	view.handle_input_locally=true
	add_child(view)
	view.notify_mouse_entered()
	await _tour()
	if errors==0 and _check(tape.create(out,"舰内管理与收藏",Game.s.seed_id),tape.error):
		for part in parts:
			if not _check(tape.append(part),tape.error):break
		if errors==0 and _check(tape.finish(),tape.error) and _check(tape.open(out),tape.error):
			_check(tape.info.parts.size()==parts.size(),"Segment count changed")
			for i in parts.size():
				var part:=tape.get_part(i)
				if not _check(not part.is_empty(),tape.error):break
				_check(part.events==parts[i].events and part.state==parts[i].state,"Readback mismatch %s"%part.title)
			print("Tape: ",tape.info.total/60.," s  ",out)
	tape.close()
	view.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	Sound.shutdown()
	print("Port checks ",checks,", errors ",errors)
	get_tree().quit(0 if errors==0 else 1)

func _begin(title:String)->void:
	if main.has("screen"):
		view.remove_child(main.screen)
		main.screen.queue_free()
		await get_tree().process_frame
	passage={"extra":{"motion":true},"title":title,"phase":Game.s.phase,"state":Game.s.duplicate(true),"events":[]}
	ticks=80
	main={"screen":Camp.new() if Game.s.phase=="base" else Dinner.new(),"phase":Game.s.phase}
	main.screen.theme=UI.make_theme()
	main.screen.size=Vector2(1440,810)
	view.add_child(main.screen)
	if Game.s.phase=="dinner":main.screen.set_process(false)
	for i in 2:await get_tree().process_frame

func _end()->void:
	passage.ticks=ticks+15
	parts.append(passage)
	print(passage.title,"  ",passage.events.size()," actions  ",passage.ticks/60.," s")

func send_input(e:InputEvent)->void:
	view.push_input(e,true)

func _emit(op:String,a:Array,hold:int)->void:
	if not _check(Actions.valid(main.phase,op,a),"Unexpected action "+op):return
	passage.events.append([ticks,op,a])
	_check(Actions.apply(self,op,a),"Could not apply "+op)
	ticks+=hold
	if main.phase=="dinner":
		for i in hold:main.screen._process(1./60.)
	# Allow the opening tween to finish before sending coordinates.
	var frames:=17 if op=="key" and main.phase=="base" and hold>=60 else 1
	for i in frames:await get_tree().process_frame

func _key(code:Key,hold:=122)->void:
	await _emit("key",[int(code)],hold)

func _press(code:Key,hold:=122)->void:
	await _emit("press",[int(code),true,false,0],6)
	await _emit("press",[int(code),false,false,0],hold-6)

func _move(p:Vector2,hold:=90)->void:
	await _emit("move",[roundi(p.x),roundi(p.y)],hold)

func _click(x:int,y:int,hold:=119)->void:
	await _move(Vector2(x,y),18)
	await _emit("button",[x,y,1,true],6)
	await _emit("button",[x,y,1,false],hold)

func _back(hold:=35)->void:
	await _emit("back",[],hold)

func _close()->void:
	for i in 3:
		if not is_instance_valid(main.screen.overlay):return
		await _back()
	_check(not is_instance_valid(main.screen.overlay),"Panel did not close")

func _show(code:Key,id:String,hold:=138)->void:
	await _key(code,hold)
	_check(main.screen.modal_id==id,"Expected %s got %s"%[id,main.screen.modal_id])

func _tour()->void:
	await _begin("主厨装备与随身行囊")
	await _show(KEY_C,"chef",160)
	var weapon:String=Game.s.weapon
	await _press(KEY_Q)
	_check(Game.s.weapon!=weapon,"No weapon swap")
	await _press(KEY_X,180)
	_check(is_instance_valid(main.screen.overlay.panel.bench),"Armory failed")
	await _back(75)
	await _press(KEY_Q)
	_check(Game.s.weapon==weapon,"Weapon restore")
	await _close()
	await _show(KEY_B,"pack")
	var bag=main.screen.overlay.panel
	await _click(740,194)
	_check(bag.sorted,"Bag sort")
	var pt:Vector2=bag.center(2)
	await _click(roundi(pt.x),roundi(pt.y))
	await _close()
	_end()

	await _begin("星港手记与勋章")
	await _show(KEY_G,"book")
	var book=main.screen.overlay.panel
	await _click(561,139)
	_check(book.mode==1 and book.matches.size()>1,"Encounter filter")
	await _click(323,217)
	var entry:String=book.pick
	var was:bool=Game.s.book.stars.has(entry)
	await _click(1273,99)
	_check(was!=Game.s.book.stars.has(entry),"Bookmark star")
	await _click(656,139)
	_check(book.mode==2,"Favourite index")
	await _click(466,139,66)
	for i in range(1,6):
		await _click(82,181+76*i,125)
		_check(book.group==i,"Wrong book tab")
	await _close()
	await _show(KEY_H,"medals")
	var badges=main.screen.overlay.panel
	for i in [0,17,62]:
		await _move(badges.center(i),116)
		_check(badges.hovered==i,"Badge hover "+str(i))
	await _close()
	_end()

	await _begin("五舰机库与异星气候")
	await _show(KEY_V,"hangar",132)
	var bay=main.screen.overlay.panel
	var folded:bool=not bay.deployed
	await _click(890,142,90)
	_check(bay.deployed==folded,"Fold")
	for i in 5:
		await _click(124+189*i,707,116)
		_check(bay.selected==i,"Ship #"+str(i))
		if i==1:await _click(890,142,90)
	await _click(708,49,87)
	_check(bay.climate==4,"Climate")
	await _click(711,581,178)
	await _close()
	_end()

	await _begin("工坊、餐厅扩建与补给")
	await _show(KEY_1,"workshop")
	var shop=main.screen.overlay
	await _key(KEY_DOWN)
	_check(shop.pick[0]=="oxygen","Gear selection")
	await _key(KEY_2)
	await _key(KEY_DOWN)
	_check(shop.page==1 and shop.pick[1]=="stove","Stove")
	await _key(KEY_3)
	for food in ["cap","meat","spice","eel"]:
		if food!="cap":await _key(KEY_DOWN,60)
		_check(shop.pick[2]==food,"Selected ingredient "+food)
		var prior:=Game.count(food)
		for n in 2:await _click(1172,502,33 if n==0 else 56)
		_check(Game.count(food)==prior+2,"Buying ingredients "+food)
	await _click(222,660)
	_check(shop.pick[2]=="carapace","Rare goods")
	await _click(1207,729,138)
	if _check(is_instance_valid(shop.confirm),"Market"):
		var credit:int=Game.s.credits
		var med:int=Game.s.consumables.med
		await _click(1046,233)
		_check(Game.s.credits==credit-18 and Game.s.consumables.med==med+1,"Medical purchase")
		await _back(45)
	await _key(KEY_4,172)
	_check(shop.page==3,"Dry dock")
	await _key(KEY_5)
	await _key(KEY_DOWN)
	_check(shop.pick[4]=="log","Journal")
	await _close()
	_end()

	await _begin("井下防护与战备")
	await _show(KEY_U,"protection")
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _show(KEY_6,"life_support")
	await _key(KEY_ENTER,138)
	_check(Game.s.support.get("slot",-1)==0,"Turbine equipped")
	for i in 2:await _key(KEY_RIGHT,153)
	await _key(KEY_ENTER,138)
	_check(Game.s.support.get("slot",-1)==2,"Tide armor equipped")
	await _close()
	await _show(KEY_Z,"field_build")
	await _press(KEY_5)
	_check(main.screen.overlay.selected==4,"Rig selection")
	await _close()
	if Game.Research.available(Game.s):
		await _show(KEY_T,"research")
		await _press(KEY_3)
		_check(main.screen.overlay.selected==2,"Lab selection")
		await _close()
	_end()

	await _begin("深井航线与特别委托")
	await _show(KEY_M,"district")
	await _press(KEY_RIGHT)
	await _close()
	await _show(KEY_P,"journey")
	await _press(KEY_RIGHT)
	await _press(KEY_RIGHT)
	await _close()
	for route in [[KEY_F,"chapters",KEY_4,3],[KEY_8,"wilds",KEY_2,1],[KEY_7,"reef",KEY_3,2],[KEY_9,"convoy",KEY_2,1]]:
		await _show(route[0],route[1],144)
		await _press(route[2],166)
		_check(main.screen.overlay.selected==route[3],"Missing route "+route[1])
		await _close()
	_end()

	await _begin("慢慢的第一张船票")
	await _show(KEY_J,"guestbook")
	await _press(KEY_3,140)
	await _press(KEY_R,547)
	_check(is_instance_valid(main.screen.overlay.comic),"Unlocked guest story")
	_end()

	await _begin("常客与餐厅预订")
	await _show(KEY_J,"guestbook")
	await _press(KEY_2)
	await _press(KEY_ENTER)
	_check(Game.s.invited=="mole","Seat reserved")
	await _close()
	await _show(KEY_N,"skip")
	await _key(KEY_ENTER,1)
	_check(Game.s.phase=="dinner","Opening dinner")
	_end()

	await _begin("晚市备菜")
	await _key(KEY_2,140)
	await _key(KEY_RIGHT,140)
	await _key(KEY_J,172)
	_check(is_instance_valid(main.screen.guestbook),"Guestbook")
	await _back(80)
	if Dinner.Shift.Chef.available(Game.s):
		await _key(KEY_K,179)
		_check(is_instance_valid(main.screen.chef_menu),"Chef menu")
		await _back(80)
	await _key(KEY_5,133)
	_check(main.screen.shift.d.special=="feast","Core feast selected")
	await _key(KEY_R,98)
	await _key(KEY_R,98)
	_end()

	await _begin("接单、敬茶与星港夜航")
	await _key(KEY_ENTER,75)
	var shift=main.screen.shift
	if _check(shift.d.stage=="service","Start shift"):
		for i in range(5400):
			if shift.d.stage!="service":break
			if shift.urgent()>=0 and shift.d.ticket==-1:
				if shift.d.tea>0:await _key(KEY_T,17)
				if shift.urgent()>=0:await _key(KEY_SPACE,32)
			else:
				main.screen._process(1./60.)
				ticks+=1
			if i%60==0:await get_tree().process_frame
		print("Shift ",shift.d.report)
		_check(shift.d.stage=="report" and shift.d.report.served>0,"No supper report")
		_check(shift.d.report.aliens>0 and shift.d.report.dishes.get("feast",0)>0,"Visitors and special")
		ticks+=244
	_end()
