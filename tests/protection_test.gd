extends Node
## godot --headless --audio-driver Dummy res://tests/protection_test.tscn
## Use -- --shots=/absolute/path on a display for UI captures.
## Add --amber for the full east-winch supply run using normal input.
const Outfit = preload("res://game/core/outfit.gd")
const Shop = preload("res://game/screen/outfit_shop.gd")
const Camp = preload("res://game/screen/camp.gd")
const Cave = preload("res://game/world/caverns.gd")
const Dive = preload("res://game/world/expedition.gd")
const Sight = preload("res://game/world/undersky_sight.gd")
const UI = preload("res://game/ui/ui.gd")
const DT := 1.0/60.0
var checks := 0
var errors := 0
var shots := ""


func check(ok: bool, label: String) -> bool:
	checks+=1
	if not ok:
		errors+=1
		push_error("Equipment / " + label)
	return ok


func _new() -> void:
	Game.new_game("story",42)
	Game.go("base")
	Game.settings.motion=false
	Game.settings.hints=true


func _photo(label: String) -> void:
	if shots.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check(img.save_png(shots.path_join(label+".png")) == OK,"Capture "+label)


func _fits(node: Node) -> bool:
	if node is Control and not node.visible:
		return true
	if node is Label and not node.text.is_empty():
		if node.autowrap_mode==TextServer.AUTOWRAP_OFF:
			var w:=UI.FONT.get_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,node.get_theme_font_size("font_size")).x
			if w>node.size.x+1:
				push_error("Truncated label "+node.text)
				return false
		for term in ["Enter","Esc","按下","点击","鼠标","快捷键"]:
			if term in node.text:return false
	for child in node.get_children():
		if not _fits(child):return false
	return true


func _key(code:Key) -> void:
	for pressed in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=pressed
		get_viewport().push_input(e,true)


func _camp() -> void:
	_new()
	var camp:=Camp.new()
	camp.theme=UI.make_theme()
	UI.place(self,camp,UI.RECT)
	var button:Button=camp.hud.get_node_or_null("Protection")
	if not check(is_instance_valid(button),"Protection entry in a new game"):
		camp.free()
		return
	check("U" in button.tooltip_text,"Entry key on hover")
	await _photo("01-surface")
	_key(KEY_U)
	if not check(camp.overlay is Shop and not camp.hud.visible,"Keyboard entry hides camp"):
		camp.free()
		return
	var shop:=camp.overlay as Shop
	check(shop.entries.size()==6 and shop.purchase_button.disabled,"Six modules and correct affordability")
	check(shop.entries.jet.get_global_rect().end.y<=697,"All six rows clear the depth bar")
	await _photo("02-start")
	var cash:int=Game.s.credits
	check(not Outfit.purchase("bit") and Game.s.credits==cash,"Insufficient stock costs nothing")
	Game.s.credits=150
	shop._refresh()
	check(not shop.stock.has("ore") and not Outfit.restock("bit","ore"),"No direct warehouse restock button; materials come from exploration or finite shops")
	Game.give("ore",1)
	shop._refresh()
	_key(KEY_ENTER)
	check(Outfit.level(Game.s,"bit")==1 and Game.s.credits==105,"Buy and equip the next grade")
	check(Outfit.depth_limit(Game.s)==84 and Game.count("ore")==0,"Correct depth and stock")
	check(_fits(shop),"Rare item location and source fit")
	check(not shop.stock.has("carapace"),"Elite loot has no restock action")
	check(not shop.stock.has("crystal") and shop.frame.has_node("SupplyReport_crystal"),"Field supplies link to reports, not purchases")
	await _photo("03-carapace")
	_key(KEY_DOWN)
	check(shop.selected=="mask","Keyboard selection")
	for id in Outfit.IDS:
		shop.entries[id].pressed.emit()
		check(shop.selected==id and _fits(shop),"Readable row "+id)
		if id!="bit":await _photo("04-"+id)
	shop.entries.bit.pressed.emit()
	Game.s.protection.bit=4
	shop._refresh()
	check(_fits(shop) and not shop.stock.has("antitoxin"),"No shop route for amber")
	await _photo("05-amber")
	Game.s.protection.bit=8
	Game.s.gear.rope=4
	shop._refresh()
	check(_fits(shop) and shop.purchase_button.disabled,"Completed drill")
	await _photo("06-full")
	await _research(shop)
	_key(KEY_U)
	check(not is_instance_valid(camp.overlay) and camp.hud.visible,"Close normally")
	camp.free()
	Game.new_scenario("story",42)
	Game.go("base")
	var legacy:=Camp.new()
	UI.place(self,legacy,UI.RECT)
	_key(KEY_U)
	check(not legacy.hud.has_node("Protection") and not is_instance_valid(legacy.overlay),"Legacy map remains unchanged")
	check(not Outfit.purchase("bit"),"Legacy purchases disabled")
	legacy.free()


func _research(shop:Shop)->void:
	Game.s.credits=5000
	for part in ["stone","crystal","ore","chip","relic"]:Game.give(part,20)
	for id in ["mask","jet"]:
		shop.entries[id].pressed.emit()
		for rank in 3:
			Game.s.discoveries={}
			shop._refresh()
			var target:=Outfit.requirement(Game.s,id)
			var source:Label=shop.frame.get_node_or_null("Blueprint")
			check(not target.is_empty() and is_instance_valid(source) and source.text==target,"Visible blueprint source "+id+str(rank))
			check(_fits(shop) and Game.has(Outfit.cost(Game.s,id)) and shop.purchase_button.disabled,"Money alone cannot unlock "+id+str(rank))
			var cash:int=Game.s.credits
			var stock:Dictionary=Game.s.stock.duplicate()
			_key(KEY_ENTER)
			check(not Outfit.purchase(id) and cash==Game.s.credits and stock==Game.s.stock,"Blocked without charge")
			if id=="jet":
				check(shop.frame.get_node("Current0").text=="%.2f 秒"%Outfit.JET[rank] and shop.frame.get_node("Next0").text=="%.2f 秒"%Outfit.JET[rank+1],"Jet burst")
				check(shop.frame.get_node("Next1").text=="%.2f 秒"%Outfit.SETTLE[rank+1] and shop.frame.get_node("Next2").text=="%.2f 秒"%Outfit.CHARGE[rank+1],"Ground recharge")
			else:
				check(shop.frame.get_node("Next1").text==str(Outfit.POISON[rank+1]) and shop.frame.get_node("Next2").text==str(Outfit.FUME[rank+1]),"Distinct water and reaction damage")
			if rank==1:await _photo("09-"+id+"-source")
			var clue:String=["event/rescue" if id=="jet" else "elite/26","harvest/pearls","elite/92" if id=="jet" else "harvest/antitoxin"][rank]
			Game.s.discoveries[clue]=42
			shop._refresh()
			check(not shop.frame.has_node("Blueprint") and not shop.purchase_button.disabled,"Proof makes purchase available")
			if rank==2:await _photo("10-"+id+"-ready")
			_key(KEY_ENTER)
			check(Outfit.level(Game.s,id)==rank+1,"Upgrade through actual control")
		check(_fits(shop) and shop.purchase_button.disabled,"Max rank remains legible")
		await _photo("11-"+id+"-max")


func _buy_all() -> void:
	_new()
	Game.s.world.atlas.cores={"1":26,"2":58,"4":92,"5":107}
	Game.s.discoveries={"event/rescue":42,"elite/26":42,"harvest/pearls":42,"harvest/antitoxin":42,"elite/92":42}
	Game.s.credits=12000
	var original:Dictionary=Game.s.gear.duplicate(true)
	for id in Outfit.IDS:
		for i in Outfit.PRICES[id].size():
			var cost:=Outfit.cost(Game.s,id)
			for key in cost:
				if key=="credits":continue
				if key in Game.Catalog.SALVAGE:
					var shortage:=Outfit.shortage(id,key)
					var saved_cash:int=Game.s.credits
					check(not Outfit.restock(id,key) and not Game.trade(key,true) and saved_cash==Game.s.credits,"No merchant substitute for "+key)
					if shortage>0:Game.give(key,shortage)
				elif key in Outfit.FIELD_ONLY:
					check(not Outfit.restock(id,key) and not Game.trade(key,true),"Unique materials cannot be bought")
					check(not Outfit.purchase(id),"Missing unique material prevents upgrade")
					if key=="carapace":
						var depth:int={2:26,4:58,6:92}[i+1]
						check(Outfit.depth_limit(Game.s)>depth,"Guardian reachable before the next barrier")
						Game.elite_loot(depth)
					else:
						check(Outfit.depth_limit(Game.s)>72,"Amber reachable before the next barrier")
						Game.give("antitoxin")
				else:
					var n:=Outfit.shortage(id,key)
					if n>0:
						check(not Outfit.restock(id,key) and not Game.trade(key,true),"Direct warehouse restock disabled for "+key)
						Game.give(key,n)
			var before:Dictionary={}
			for key in cost:before[key]=Game.count(key)
			if id=="bit" and i in [6,7]:
				check(Game.has(cost) and not Outfit.requirement(Game.s,id).is_empty(),"A stocked warehouse does not unlock deep drilling")
				check(not Outfit.purchase(id) and Outfit.level(Game.s,id)==i,"Withhold the upgrade until the field objective")
				for key in cost:check(Game.count(key)==before[key],"Rejected bit preserves "+key)
				if i==6:
					Game.s.discoveries["event/cargo"]=42
				else:
					Game.s.world.atlas.chapters={"6":{"day":Game.s.day,"choice":0}}
					Game.Keepsakes.learn(Game.s,6,0)
				check(Outfit.requirement(Game.s,id).is_empty(),"Alternate non-repeating story route unlocks this bit")
			check(Outfit.purchase(id) and Outfit.level(Game.s,id)==i+1,"Upgrade "+id+" "+str(i+1))
			for key in cost:check(Game.count(key)==before[key]-cost[key],"Exact transaction for "+key)
			if id=="bit":
				check(Outfit.depth_limit(Game.s)==Outfit.LIMIT[i+1],"Layer unlocked")
				check(Game.count("carapace")==0 and Game.count("antitoxin")==0,"No duplicate rare material")
		var saved:int=Game.s.credits
		check(not Outfit.purchase(id) and Game.s.credits==saved,"Upper grade ceiling "+id)
	check(Game.s.gear==original,"Independent drill speed and propulsion")
	check(Outfit.depth_limit(Game.s)==460,"Full endless depth")
	var state:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s)))
	check(Game.storage._valid(state) and state.protection==Game.s.protection,"Storage round trip")
	Game.s.phase="dive"
	Game.s.protection.bit=0
	check(not Outfit.restock("bit","ore") and not Outfit.purchase("bit"),"Surface transactions only")


# Test physical limits on an open shaft. This deliberately removes the help
# of solid walls and still exercises the normal tether, movement and drill.
class Shaft extends Cave:
	var floor_row := 460
	var wall := 999
	var cuts := 0

	func tile(x:int,y:int) -> String:
		if y>=depth or absi(x)>half_width:return "bedrock"
		return "rock" if y==floor_row or x==wall else "air"

	func fluid_at(_p:Vector2)->String:
		return "air"

	func dig(_x:int,_y:int) -> void:
		cuts+=1


class Feedback extends RefCounted:
	func quake(_n):pass
	func burst(_where,_tint,_n,_v):pass
	func ring(_where,_tint,_n,_v):pass
	func float_text(_where,_text,_tint):pass


func _rig() -> Dive:
	var d:=Dive.new()
	var field:=Shaft.new()
	field.width=353
	field.half_width=176
	field.depth=460
	field.gate=Vector2i(-80,436)
	d.cave=field
	d.view=Feedback.new()
	d.hud=Feedback.new()
	d.hp=100
	d.oxygen=150
	d.field_kit=Outfit.new(Game.s)
	d.rope.setup(field,Vector2(10,-9),480,[])
	return d


func _layers() -> void:
	_new()
	for lv in Outfit.LIMIT.size():
		Game.s.protection.bit=lv
		var d:=_rig()
		var field:=d.cave as Shaft
		var y:int=Outfit.LIMIT[lv]
		var plane:=y*d.TILE-d.FOOT.y
		d.rope.move_axis(1,y*d.TILE-2)
		d.vel.y=180
		d._step_body(DT,0,false,false)
		check(is_equal_approx(d.actor.y,plane) and d.grounded,"Fall cannot bypass depth %d"%y)
		check(d.rope.fits(d.actor),"Physical feet remain outside bedrock")
		d._step_body(.06,1,false,false)
		check(d.actor.y<=plane+.01 and d.actor.x>10,"Horizontal approach cannot evade limit")
		if lv<Outfit.LIMIT.size()-1:
			field.floor_row=y
			d.aim=Vector2.DOWN
			d._drill(.8)
			d._excavate(Vector2i(0,y),true)
			check(field.cuts==0 and is_zero_approx(d.drill_part),"Drill and blast respect grade %d"%lv)
			check("破层钻头" in d.hint_text,"Missing grade is signalled")
			check(d.field_kit.allows(d,Vector2i(2,y-1)),"Mining above limit remains available")
			field.floor_row=field.depth
			d.rope.move_axis(1,25.0)
			var previous:=d.actor.y
			d._step_body(DT,0,false,false)
			check(d.actor.y<=previous,"Loaded overdeep position cannot sink further")
		d._step_body(.4,0,false,true)
		check(d.actor.y<plane,"Reeling up remains possible")
		d.free()
	Game.s.protection.bit=0
	var lab:=_rig()
	lab.combat_tuning={"pulse":{}}
	lab.rope.move_axis(1,48*20)
	lab._step_body(.1,0,false,false)
	check(lab.actor.y>48*20-9 and lab.field_kit.allows(lab,Vector2i(0,64)),"Combat sandbox bypass")
	lab.free()


func _hazards() -> void:
	_new()
	var points:Dictionary={}
	for y in range(20,396):
		for x in range(-100,101,4):
			var zone:=Outfit.Habitats.zone_at(x,y,Game.s.seed_id,Game.s.climate)
			var danger:=Outfit.danger(zone,y)
			if danger!="" and not points.has(danger):
				points[danger]=Vector2i(x,y)
		if points.size()==3:break
	if not check(points.size()==3,"All risk types present on the story planet"):return
	for id in ["mask","rod","shell"]:
		for rank in 4:
			Game.s.protection[id]=rank
			var d:=_rig()
			var cell:Vector2i=points[id]
			d.depth=cell.y
			d.rope.center=d.center_of(cell)
			var kit:=d.field_kit
			d.fauna.boss_active=true
			kit.tick(d,9.0)
			check(d.hp==100 and d.oxygen==150,"Guardian duel not taxed")
			d.fauna.boss_active=false
			d.climbing=true
			kit.tick(d,9.0)
			check(d.hp==100 and d.oxygen==150,"No penalty while returning")
			d.climbing=false
			if id=="mask":
				kit.tick(d,1.0)
				check(is_equal_approx(d.oxygen,150.0-Outfit.FILTER[rank]),"Filter grade "+str(rank))
			else:
				kit.tick(d,6.6)
				check(kit.charging()==(rank<3) and d.hp==100,"Warning before damage")
				var saved:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(kit.packed())))
				kit=Outfit.new(Game.s,saved)
				check(kit.charging()==(rank<3),"Warning survives save")
				if rank<3:check(kit.target.is_equal_approx(d.actor),"Preserved target")
				kit.tick(d,1.5)
				var penalty:float=Outfit.SHOCK[rank] if id=="rod" else Outfit.HEAT[rank]
				check(is_equal_approx(d.hp,100.0-penalty),"Damage by grade "+id+str(rank))
				kit.tick(d,.1)
				check(not kit.charging() and is_equal_approx(d.hp,100.0-penalty),"No repeated hit")
			d.free()
	Game.s.protection.rod=0
	var moving:=_rig()
	moving.depth=points.rod.y
	moving.rope.center=moving.center_of(points.rod)
	moving.field_kit.tick(moving,7.0)
	moving.rope.center.x+=Outfit.STRIKE_RADIUS+12
	moving.field_kit.tick(moving,1.1)
	check(moving.hp==100,"Leaving the ring avoids lightning")
	moving.free()


func _headlamp() -> void:
	_new()
	var d:=_rig()
	var field:=d.cave as Shaft
	var p:=Vector2i(0,50)
	var last:=0
	for rank in 4:
		d.seen=PackedByteArray()
		d.seen.resize(field.width*(field.depth+1))
		d.field_kit.lamp=rank
		d._reveal(p)
		var count:=d.seen.count(1)
		check(count>last,"Each lamp grade illuminates more open ground")
		last=count
	field.wall=4
	d.seen.fill(0)
	d._reveal(p)
	check(d.surveyed(Vector2i(4,p.y)) and not d.surveyed(Vector2i(5,p.y)),"Opaque rock still occludes the lamp")
	d.free()


func _live_dive() -> void:
	_new()
	Game.s.gear.rope=4
	Game.s.gear.armor=4
	Game.s.gear.drill=4
	Game.s.protection.lamp=2
	if not check(Game.start_dive(),"Real expedition starts"):return
	var d:=Dive.new()
	d.theme=UI.make_theme()
	UI.place(self,d,UI.RECT)
	d.set_physics_process(false)
	check(d.field_kit and d.field_kit.lamp==2,"Load installed lamps at the winch")
	check(d.cave.width==353 and d.cave.depth==400,"Continuous story planet")
	for i in 2400:
		d.advance(DT,0,true,false,Vector2.DOWN)
		if d.depth>=48 and d.grounded and "破层钻头" in d.hint_text:break
	check(d.depth==48 and d.hp>0,"Story shaft stops alive at the first barrier, depth %d"%d.depth)
	d.use_supply("bomb")
	check(d.active_bombs.size()==1,"Barrier test bomb starts countdown fuse")
	for i in 165:d.advance(DT,0,true,false,Vector2.DOWN)
	check(d.active_bombs.is_empty() and d.depth==48 and d.deepest<=48,"Detonated countdown bomb and gravity cannot bypass this layer")
	await _photo("07-barrier")
	d.sync_save()
	check(Game.s.dive.has("field_kit") and Game.storage._valid(Game.s),"Save includes protection timers")
	var saved:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	d.free()
	Game.s=saved
	d=Dive.new()
	d.theme=UI.make_theme()
	UI.place(self,d,UI.RECT)
	d.set_physics_process(false)
	check(d.depth==48 and d.field_kit.lamp==2 and d.field_kit.cap==48,"Restore at barrier")
	d.show_card("return")
	d.start_recall()
	d._physics_process(DT)
	check(Game.s.phase=="base" and Game.s.evening,"Safe recall available")
	d.free()


func _amber_run() -> void:
	# The deep route starts with supplied funds, common stock and the two
	# earlier elite drops. Do not move the actor, edit terrain or clear foes.
	_new()
	Game.s.discoveries={"elite/26":42}
	Game.s.world.atlas.cores={"1":26,"2":58}
	Game.s.site_x=100
	Game.s.credits=5000
	for id in ["stone","ore","crystal","chip"]:
		Game.give(id,30)
	Game.give("carapace",2)
	for id in ["rope","armor","drill","oxygen","pack"]:
		for lv in 2:check(Game.upgrade(id),"Route kit "+id)
	for lv in 4:check(Outfit.purchase("bit"),"Open layer "+str(lv))
	check(Outfit.purchase("mask") and not Outfit.purchase("bit"),"Mask available before amber")
	check(Game.start_dive(),"Enter east well")
	var d:=Dive.new()
	d.theme=UI.make_theme()
	UI.place(self,d,UI.RECT)
	d.set_physics_process(false)
	var bed:=Vector2i(96,188)
	check(d.cave.stops.has(100) and d.harvest.beds.has(bed),"Available winch and physical amber shelf")
	for frame in 5600:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45:d.use_supply("med")
		if d.oxygen<28:d.use_supply("air")
		var offset:=d.center_of(bed)-d.actor
		if offset.length()<=35 and d.harvest.use(d,bed) and Game.count("antitoxin",true)==1:
			break
		if d.actor.y<d.TILE*185.5:
			d.advance(DT,0,true,false,Vector2.DOWN)
		else:
			var dx:=signi(roundi(offset.x)) if absf(offset.x)>12 else 0
			d.advance(DT,dx,false,offset.y < -20,Vector2(dx,0))
	print("Amber route · ",d.depth," m · ",d.actor," · ",d.hp," HP · ",d.oxygen," s · ",d.exposure)
	if not check(Game.count("antitoxin",true)==1 and Game.count("antitoxin")==0,"Reach the shelf and collect amber into the backpack"):
		d.free()
		return
	check(d.depth>175 and absf(d.actor.x-d.center_of(bed).x)<36,"Winch descent followed by lateral movement")
	await _photo("08-amber-return")
	d.show_card("return")
	d.start_recall()
	d._physics_process(DT)
	check(Game.s.phase=="base" and Game.count("antitoxin")==1,"Amber banked on return")
	check(Outfit.purchase("bit") and Outfit.depth_limit(Game.s)==276 and Game.count("antitoxin")==0,"Consume this amber for the 276-tile drill")
	d.free()


func _ready() -> void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots=arg.trim_prefix("--shots=")
	if not shots.is_empty():
		if DisplayServer.get_name()=="headless" or not shots.is_absolute_path() or DirAccess.make_dir_recursive_absolute(shots)!=OK:
			get_tree().quit(1)
			return
		get_window().size=Vector2i(1440,810)
		await get_tree().process_frame
	await _camp()
	_buy_all()
	_layers()
	_hazards()
	_headlamp()
	await _live_dive()
	if "--amber" in OS.get_cmdline_user_args():await _amber_run()
	print("Protection • %d checks • %d errors" % [checks,errors])
	await Sound.shutdown()
	get_tree().quit(1 if errors else 0)
