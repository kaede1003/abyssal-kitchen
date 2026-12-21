extends Control

const Instruments = preload("res://game/ui/instruments.gd")
const UI = preload("res://game/ui/ui.gd")
const Surface = preload("res://game/art/surface.gd")
const Workshop = preload("res://game/screen/workshop.gd")
const Cave = preload("res://game/world/caverns.gd")
const Ground=preload("res://game/screen/ground_hud.gd")
const Device=preload("res://game/field/overlay.gd")
const Ink=preload("res://game/ui/breeze.gd")
const Art=preload("res://game/field/artwork.gd")
var view: Node2D
var hud: Control
var overlay: Control
var modal_id := ""
var haul_page:=0
var nav_stack:Array[Dictionary]=[]

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view = Surface.new()
	add_child(view)
	hud = UI.layer(self)
	view.instruments.connect(_show_instruments)
	rebuild()
	if not Game.s.debrief.is_empty():
		_debrief()

func _show_instruments(alpha:float)->void:
	hud.modulate.a=alpha
	hud.visible=alpha>.01 and not is_instance_valid(overlay)

func can_shift_shaft()->bool:
	return Game.s.mode!="story"

func rebuild()->void:
	UI.clear(hud)
	hud.visible=true
	Ground.render(self)

func _teardown_overlay()->void:
	if is_instance_valid(overlay):
		overlay.hide()
		overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
		remove_child(overlay)
		overlay.queue_free()
		overlay=null

func _snapshot_overlay()->Dictionary:
	if not is_instance_valid(overlay) or modal_id in ["","haul","skip"]:
		return {}
	if modal_id=="workshop":
		return {"kind":"workshop","page":overlay.page,"pick":overlay.pick.duplicate()}
	if modal_id=="protection":
		return {"kind":"device","id":"protection","selected":overlay.selected}
	return {"kind":"device","id":modal_id}

func _restore_overlay(entry:Dictionary)->void:
	if entry.get("kind","")=="workshop":
		_mount_book(int(entry.get("page",0)),"",entry.get("pick",[]))
	else:
		_mount_device(str(entry.get("id","")),entry)

func _navigate_child(dest:String)->void:
	if dest=="gear":
		open_book(0,"",true)
	else:
		open_device(dest,true)

func open_record(section:int)->void:
	if not Game.s.world.get("journey",false):return
	open_device("journey")
	overlay._open(section)
	for i in overlay.rows.size():
		if not overlay.rows[i].get("done",false):
			overlay._choose(i)
			break


func _combat_return(id:String)->void:
	if not nav_stack.is_empty() and nav_stack.back().get("id","")=="protection":
		var entry:Dictionary=nav_stack.pop_back()
		entry.selected=id
		_teardown_overlay()
		_restore_overlay(entry)
		return
	open_device("protection",true)
	if modal_id=="protection":overlay._select(id)


func _supply_report(key:String)->void:
	if not Game.s.world.get("journey",false):return
	open_device("journey",true)
	overlay._open(4)
	# The ready list is re-sorted every visit. Match the same commission,
	# never a stale list index. Payment is still a separate player choice.
	var row:int=overlay.rows.find_custom(func(order):return order.key==key)
	if row>=0:overlay._choose(row)


func open_device(which:String, push_parent:=false)->void:
	if which=="gear":
		open_book(0,"",push_parent)
		return
	var from_bench:=which=="life_support" and modal_id=="protection"
	var part:String=overlay.selected if from_bench else "bit"
	if push_parent and is_instance_valid(overlay) and modal_id not in ["","haul","skip"]:
		if not nav_stack.is_empty() and nav_stack.back().get("kind","")=="device" and nav_stack.back().get("id","")==which:
			var back_entry:Dictionary=nav_stack.pop_back()
			_teardown_overlay()
			_restore_overlay(back_entry)
			return
		var snap:=_snapshot_overlay()
		if not snap.is_empty():nav_stack.append(snap)
	elif not push_parent:
		nav_stack.clear()
	_teardown_overlay()
	_mount_device(which,{"from_bench":from_bench,"part":part})


func _mount_device(which:String, opts:Dictionary={})->void:
	var from_bench:bool=bool(opts.get("from_bench",false))
	var part:String=str(opts.get("part","bit"))
	if which=="explore":
		overlay=preload("res://game/screen/explore_hub.gd").new()
		overlay.navigate.connect(_navigate_child)
		overlay.district_step.connect(func(dx):
			close_modal(false)
			change_district(dx)
		)
		overlay.closed.connect(close_modal)
	elif which=="chapters":
		if not Game.s.world.has("journey"):return
		overlay=preload("res://game/screen/chapter_book.gd").new()
		overlay.wilds.connect(open_device.bind("wilds",true))
		overlay.convoy.connect(open_device.bind("convoy",true))
		overlay.closed.connect(close_modal)
		overlay.berth.connect(_berth)
		overlay.supply.connect(_outfit_for_site)
	elif which=="reef":
		if not Game.s.world.get("journey",false):return
		overlay=preload("res://game/screen/reef_book.gd").new()
		overlay.tides.connect(open_device.bind("wilds",true))
		overlay.closed.connect(close_modal)
		overlay.berth.connect(_berth)
		overlay.supply.connect(_outfit_for_site)
	elif which=="wilds":
		if not Game.s.world.get("journey",false):return
		overlay=preload("res://game/screen/tidebook.gd").new()
		overlay.reef.connect(open_device.bind("reef",true))
		overlay.journal.connect(open_device.bind("chapters",true))
		overlay.closed.connect(close_modal)
		overlay.berth.connect(_berth)
		overlay.supply.connect(_outfit_for_site)
	elif which=="convoy":
		if not Game.s.world.get("journey",false):return
		overlay=preload("res://game/screen/convoy_ticket.gd").new()
		overlay.journal.connect(open_device.bind("chapters",true))
		overlay.closed.connect(close_modal)
		overlay.berth.connect(_berth)
		overlay.supply.connect(_outfit_for_site)
	elif which=="journey":
		if not Game.s.world.has("journey"):return
		overlay=preload("res://game/screen/journey_log.gd").new()
		overlay.closed.connect(close_modal)
		overlay.berth.connect(_berth)
		overlay.bench.connect(open_device.bind("field_build",true))
	elif which=="field_build":
		if not Game.s.world.has("journey"):return
		overlay=preload("res://game/screen/field_build_bench.gd").new()
		overlay.closed.connect(close_modal)
	elif which=="district":
		if not Game.s.world.has("atlas"):return
		overlay=preload("res://game/screen/relay_log.gd").new()
		overlay.closed.connect(close_modal)
		overlay.relocated.connect(move_to_district)
		overlay.chapters.connect(open_device.bind("chapters",true))
		overlay.journey.connect(open_device.bind("journey",true))
	elif which=="research":
		if not Game.Research.available(Game.s):return
		overlay=preload("res://game/screen/research_board.gd").new()
		overlay.closed.connect(close_modal)
	elif which=="guestbook":
		if not Game.s.world.has("continent"):return
		overlay=preload("res://game/food/regular_book.gd").new()
		overlay.closed.connect(close_modal)
	elif which=="life_support":
		if not Game.s.world.get("journey",false):return
		overlay=preload("res://game/screen/life_support.gd").new()
		overlay.from_bench=from_bench
		overlay.protection.connect(_combat_return.bind(part))
		overlay.closed.connect(close_modal)
	elif which=="protection":
		if not Game.s.world.has("continent"):return
		overlay=preload("res://game/screen/outfit_shop.gd").new()
		if opts.has("selected"):overlay.selected=str(opts.selected)
		overlay.source_requested.connect(_parts_source)
		overlay.report_requested.connect(_supply_report)
		overlay.combat_requested.connect(open_device.bind("life_support",true))
		overlay.closed.connect(close_modal)
	elif which=="outfit":
		overlay=preload("res://game/screen/outfit.gd").new()
		overlay.setup(Game.s.look)
		overlay.accepted.connect(_change_style)
		overlay.cancelled.connect(close_modal)
	else:
		overlay=Device.new()
		overlay.setup(null,which)
		overlay.closed.connect(close_modal)
		overlay.navigate.connect(_navigate_child)
	modal_id=which
	hud.visible=false
	UI.place(self,overlay,UI.RECT,Control.MOUSE_FILTER_STOP)
	Sound.fx("open")

func _change_style(value:int)->void:
	Game.s.look=value
	Game.save_game()
	close_modal(true)

func _goal() -> Array:
	var s := Game.s
	if s.mode=="endless" and s.world.has("law_seed") and s.protected_sky and not s.evening:
		for letter in Game.PlanetStories.entries(s):
			if not letter.done and not letter.locked:
				var note:String=letter.hint+"   P · 星闻"
				if Game.can_leave():note+="    船坞可启航"
				return [letter.icon,letter.title,note,7]
	if Game.can_leave():
		return ["compass","可以启航了","前往船坞查看航线。启航后，下一站的店面要重新布置。"]
	var mainland:bool=s.world.has("continent")
	if mainland and not s.protected_sky:
		var sky:Dictionary=Game.Records.db().skies[s.climate]
		return ["guard","风暴避险  "+sky.module,"机库装好%s后恢复接驳。没有防护时仍可给当地人供应应急餐。"%sky.module]
	if mainland and s.evening and s.clues<3:
		var amount:=Game.local_food_count()
		if amount>0:
			var lead:="第三条情报还需要星际来客。" if s.clues==2 else "当晚可获一条情报。"
			return ["dinner","今日鲜货 %d 份"%amount,"上桌一份今日收获，招待三位客人可得一份星酵。"+lead]
		if s.clues>0:
			return ["dinner","晚市整备补给","今晚可以赚星币。明日带回灯菇或蟹肉做招牌，继续打听情报。"]
	if mainland and s.mode=="endless" and s.clues==0:
		return ["compass","第 %d 站 巡回餐厅"%s.visited,"带回本星鲜货做晚餐，赚取星酵。也可留下挑战守卫。"]
	if s.mode=="endless" and s.clues==0:
		return ["compass","第 %d 站 巡回餐厅"%s.visited,"经营换星酵，在船坞提炼燃料后换星。也可留下挑战守卫。"]
	if s.evening and s.clues<2:
		return ["dinner","听听食客的故事","招待三位客人，打听古门的第一条线索。"]
	if s.clues==0:
		return ["drill","第一顿晚餐","按住 S 下凿，采集灯菇和铜矿。R 返航。"]
	if s.clues==1 and mainland:
		return ["signal","古门传闻 1/3","带回今日食材做一道菜，招待三位客人。机库需要岩板 2、铜矿 2 和 75 星币。"]
	if s.clues==1:
		return ["signal","古门传闻 1/3","服务 3 人。机库需岩板 2、铜矿 2 和 75 星币。"]
	if s.clues==2 and s.shop.hangar==0:
		return ["hangar","把机库修起来","到「餐厅」装机库，星际客人才会来。缺少材料可在仓库补货。"]
	if s.clues==2 and mainland:
		return ["signal","星际来客 2/3","用今日收获做晚餐，招待至少三人，其中一位要来自太空。"]
	if s.clues==2:
		return ["signal","星际来客 2/3","有机库了。今晚招待一位星际客人，并让至少 3 位食客满意。"]
	if s.mode=="story" and s.world.get("district",0)>0 and s.repaired==3 and not Game.Districts.home_clear(s):
		return ["core","返回着陆坡","还需击败着陆坡的古门守卫。从地表返回着陆坡，再从古门进入。"]
	if Game.Districts.needs_route(s):
		var next:=Game.Journey.recommended(s)
		var limit:=preload("res://game/core/outfit.gd").depth_limit(s)
		if s.repaired==3 or limit>=Game.Journey.DEPTHS[next]:
			return ["signal","黑匣子 "+Game.Journey.TITLES[next],Game.Journey.HINTS[next]+"   P"]
	if s.mode=="story" and s.repaired==3 and Game.Districts.home_clear(s):
		return ["fuel","离港燃料","航道已打通。用星酵提炼燃料后启航。"]
	if not s.boss_dead:
		if mainland and s.mode=="story" and s.repaired<3:
			var next_hunt:=Game.gate_depth()
			for depth in Game.PARTS:
				if s.repaired<=Game.PARTS.keys().find(depth) and Game.count(Game.PARTS[depth])==0:
					next_hunt=depth
					break
			var kit=preload("res://game/core/outfit.gd")
			var bit:=kit.level(s,"bit")
			if kit.depth_limit(s)<next_hunt:
				if bit==4 and Game.count("antitoxin")==0:
					if kit.level(s,"mask")==0:
						return ["repair","缺少防毒面具","在井下防护中制作面具，才能采集毒沼琥珀。"]
					return ["signal","毒沼琥珀","下潜至 72 米探索毒沼寻找琥珀。"]
				if kit.shortage("bit","carapace")>0:
					if s.world.has("journey") and Game.Journey.DRILLS.has(bit+1):
						var clue:int=Game.Journey.DRILLS[bit+1]
						return ["signal","黑匣子 "+Game.Journey.TITLES[clue],Game.Journey.HINTS[clue]+" 取得配方后可用模组代替甲核。"]
					return ["repair","再取一枚甲核","可重战已发现的地层首领。每位首领次日恢复。甲核可修船，也可升级钻头。"]
				return ["drill","破层钻头 %d 级"%(bit+1),"当前钻头只能抵达 %d 米。打开井下防护查看材料。"%kit.depth_limit(s)]
			if Game.attr("rope")<next_hunt+4:
				return ["rope","升级牵引绳","下一站在地下 %d 米。为绕过岩层留出余量。"%next_hunt]
			if Game.PARTS.has(next_hunt):
				var part:String=Game.PARTS[next_hunt]
				for order in Game.Commissions.offers(s):
					if order.ready and order["items"].has(part):
						return ["repair",Game.item_name(part),"黑匣子 → 委托，选择「"+order.title+"」的物资回报。"]
				return ["repair",Game.item_name(part),Game.bounty(next_hunt)]
		var gate := Cave.vault_column(Game.cave_seed(),s.world.has("continent"))
		var where := "%s %d 米" % ["西" if gate<0 else "东",absi(gate)]
		if Game.attr("rope")<Game.gate_depth()+12:
			return ["rope","古门在地下 %d 米"%Game.gate_depth(),"延长牵引绳，再移到原点以%s的井口下潜。" % where]
		return ["core","古门入口 "+where,Game.Records.row(s.warden).counter]
	if s.repaired<3:
		if Game.count("core")==0:
			return ["pack","找回地心焰","沿原路下井，按 M 查找遗失包。靠近物资后按 E 拾取。"]
		return ["repair","重燃引擎 %d/3" % s.repaired,"到船坞完成维修。缺少普通材料时，可前往仓库补货。"]
	if mainland:
		return ["fuel","下一站的燃料","用当天带回的食材招待客人。一份星酵可在船坞提炼两格燃料。"]
	return ["fuel","下一站的燃料","每服务 3 位客人能获得一份星酵。在船坞用它提炼 2 格燃料。"]

func _pause() -> void:
	Game.menu_requested.emit("pause")

func _manual() -> void:
	Game.menu_requested.emit("help")

func stops()->Array[int]:
	var s:=Game.s
	var radius:=Cave.dimensions(Game.cave_seed(),s.world.continent.story).x/2 if s.world.has("continent") else 48
	return Cave.docks(radius)

func change_district(direction:int)->void:
	var count:=Game.Districts.unlocked(Game.s)
	if not count or Game.s.evening:return
	var index:=posmod(int(Game.s.world.district)+direction,count+1)
	move_to_district(index,signi(direction))


func move_to_district(index:int,aim_dir:=0)->void:
	var count:=Game.Districts.unlocked(Game.s)
	if not count or Game.s.evening:return
	var old:=int(Game.s.world.district)
	if index==old or index<0 or index>count:return
	var departure:=Game.cave_seed()
	if not Game.move_district(index):return
	view.transfer(departure,aim_dir if aim_dir!=0 else (1 if index>old else -1))
	if is_instance_valid(overlay) and modal_id=="district":
		close_modal(false)
	else:
		rebuild()


func _parts_source(index:int,choice:int)->void:
	open_device("chapters",true)
	overlay._select(index)
	if overlay.preview!=choice:overlay._toggle()


func _outfit_for_site(id:String)->void:
	if id=="rope":
		open_book(0,"rope",true)
	else:
		open_device("protection",true)
		overlay._select(id)


func _berth(shaft:int)->void:
	if Game.s.evening or not stops().has(shaft):return
	view.move_to(shaft)
	close_modal(false)


func _drive(dx: int) -> void:
	if not can_shift_shaft():
		return
	var sites:=stops()
	var i:=sites.find(Game.s.site_x)+dx
	if not Game.s.evening and i>=0 and i<sites.size():
		view.move_to(sites[i])
		rebuild()

func open_book(index: int, section: String="", push_parent:=false) -> void:
	if is_instance_valid(overlay) and modal_id=="workshop" and not push_parent:
		overlay.select(index,section)
		return
	if push_parent and is_instance_valid(overlay) and modal_id not in ["","haul","skip"]:
		if not nav_stack.is_empty() and nav_stack.back().get("kind","")=="workshop":
			var back_entry:Dictionary=nav_stack.pop_back()
			_teardown_overlay()
			_restore_overlay(back_entry)
			if section!="" or index!=overlay.page:
				overlay.select(index,section)
			return
		var snap:=_snapshot_overlay()
		if not snap.is_empty():nav_stack.append(snap)
	elif not push_parent:
		nav_stack.clear()
	_teardown_overlay()
	_mount_book(index,section)

func _mount_book(index:int, section:String="", saved_pick:Array=[])->void:
	overlay = Workshop.new()
	modal_id = "workshop"
	if not saved_pick.is_empty() and saved_pick.size()==overlay.pick.size():
		overlay.pick = saved_pick.duplicate()
	UI.place(self,overlay,UI.RECT,Control.MOUSE_FILTER_STOP)
	overlay.closed.connect(close_modal)
	overlay.navigate.connect(_navigate_child)
	overlay.report_requested.connect(_supply_report)
	overlay.select(index,section)
	Sound.fx("open")

func close_modal(pop_stack:=true) -> void:
	var was_haul:=modal_id=="haul"
	_teardown_overlay()
	if was_haul:
		Game.s.debrief = {}
		Game.save_game()
	modal_id = ""
	if pop_stack and not nav_stack.is_empty():
		var parent:Dictionary=nav_stack.pop_back()
		_restore_overlay(parent)
		return
	nav_stack.clear()
	rebuild()

func _primary() -> void:
	if Game.s.evening:
		Game.start_dinner()
	else:
		Game.start_dive()

func _skip_prompt() -> void:
	if Game.s.evening or is_instance_valid(overlay):
		return
	overlay=UI.layer(self,UI.RECT,true)
	modal_id="skip"
	UI.swatch(overlay,UI.RECT,Color("090d1bb8"))
	var p := UI.panel(overlay,Rect2(391,250,658,310))
	UI.label(p,"今天直接开店？",Rect2(40,30,580,60),33)
	UI.paragraph(p,"将跳过今天的探索。",Rect2(40,97,578,86),21,UI.SKY)
	UI.button(p,"继续整备",Rect2(40,208,271,61),close_modal)
	UI.button(p,"提前营业",Rect2(337,208,278,61),Game.start_dinner,"primary")

func _debrief() -> void:
	_teardown_overlay()
	nav_stack.clear()
	hud.visible=false
	overlay = UI.layer(self,UI.RECT,true)
	modal_id = "haul"
	var data: Dictionary = Game.s.debrief
	UI.swatch(overlay,UI.RECT,Color("070c18b8"))
	var p := UI.layer(overlay,Rect2(267,143,906,517))
	Ink.backplate(p,Rect2(Vector2.ZERO,p.size),.90)
	UI.icon(p,"heart" if data.dead else "pack",Vector2(67,61),4)
	UI.label(p,"克隆舱已激活" if data.dead else "返航清单",Rect2(110,27,500,63),31,UI.RED if data.dead else UI.MINT)
	UI.label(p,"本次最深   %d 米" % data.depth,Rect2(572,42,251,42),21,UI.DIM,UI.RIGHT)
	UI.swatch(p,Rect2(40,112,788,2),UI.BORDER)
	if data.dead:
		var lost: Array = Game.s.world.get("lost",[])
		var note := "背包留在了井下。"
		if not lost.is_empty():
			var pt: Dictionary = lost.back()
			note = "遗失包  横坐标 %d  地下 %d 米" % [pt.x,pt.y]
		UI.paragraph(p,note,Rect2(53,154,750,168),24,UI.CREAM)
	elif data.haul.is_empty():
		UI.paragraph(p,"空手返航。井道已记录。",Rect2(50,158,760,157),24,UI.CREAM)
	else:
		var i := 0
		var pages:=ceili(float(data.haul.size())/9)
		haul_page=clampi(haul_page,0,pages-1)
		for id in data.haul.keys().slice(haul_page*9,haul_page*9+9):
			var x := 43+274*(i%3)
			var y := 137+64*(i/3)
			var tex:=Art.texture(id)
			if tex:
				var face:=TextureRect.new()
				face.texture=tex
				face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
				UI.place(p,face,Rect2(x,y+1,47,47))
			else:
				UI.icon(p,id,Vector2(x+22,y+24),3)
			UI.label(p,"%s ×%d" % [Game.item_name(id),data.haul[id]],Rect2(x+52,y,205,48),20)
			i+=1
		if pages>1:
			var prev:=Instruments.key(p,"left",Rect2(635,315,55,50),_flip.bind(-1),"上一页")
			var nxt:=Instruments.key(p,"right",Rect2(786,315,55,50),_flip.bind(1),"下一页")
			prev.disabled=haul_page==0
			nxt.disabled=haul_page==pages-1
			Ink.label(p,"%d / %d"%[haul_page+1,pages],Rect2(689,316,98,50),22,Ink.White,UI.CENTER)
		UI.label(p,"已入仓 %d 种"%data.haul.size(),Rect2(43,322,360,36),19,UI.DIM)
	if not data.dead and Game.s.world.has("atlas"):
		var s:=Game.s
		var D=preload("res://game/core/districts.gd")
		var Meals=preload("res://game/core/shore_suppers.gd")
		var Hearth=preload("res://game/world/hearth.gd")
		var scan:=D.survey(s)
		var order:=Meals.request(s)
		var note_text:=""
		var note_col:=UI.SKY
		var note_tip:=""
		if not order.is_empty() and int(order.get("left",1))==0:
			var dish_name:String=Game.recipes()[order.dish].name
			var fresh_ready:bool=Meals.fresh_for(order.dish)
			note_col=Ink.Gold if fresh_ready else UI.AMBER
			note_text="深井饭盒就绪：今晚供应当日鲜味「%s」可收来信"%dish_name if fresh_ready else "深井饭盒就绪：需当日鲜料烹饪「%s」才可收信"%dish_name
			note_tip="前往晚市备菜页，带有信封徽章的菜品即为本区来信订单。"
		elif scan.tier==0 and scan.seats.size()>=4 and scan.n>=3 and scan.food.is_empty():
			note_col=Ink.Aqua
			note_text="信标即将点亮：今晚供应一份当日鲜味即可点亮「%s」"%D.NAMES[int(s.world.district)]
			note_tip="打烊结算后点亮本区信标并记录舰载研究进度。"
		else:
			note_text="%s  井口 %d/4  发现 %d/3  遗灶复燃 %d 处"%[D.NAMES[int(s.world.district)],scan.seats.size(),scan.n,Hearth.score(s.world)]
			note_tip="按 M 打开深井记录查看本区详情与 24 区航灯总览。"
		var fitted:=preload("res://game/core/inlays.gd").report(s)
		if not fitted.is_empty():
			var names:=PackedStringArray()
			var notes:=PackedStringArray()
			for row in fitted:
				names.append(row[0])
				notes.append("%s  %s  %s  %s"%row)
			note_text=L10n.t("已镶入")+"   "+"  ".join(names)
			note_col=Ink.Gold
			note_tip="\n".join(notes)+"\n"+note_text if names.size()>3 else "\n".join(notes)
		var strip:=UI.label(p,note_text,Rect2(43,360,820,34),19,note_col)
		UI.tip(strip,note_tip)
	Ink.link(p,Rect2(70,404,273,76),"repair","地表整备",close_modal,"返回地表    Esc",Ink.White,24)
	Ink.main(p,Rect2(559,407,280,71),"dinner","备菜营业",Game.start_dinner,"进入晚市    Enter")

func _flip(dir:int)->void:
	haul_page+=dir
	_debrief()

func handle_back() -> bool:
	if not is_instance_valid(overlay):
		return false
	if overlay.has_method("handle_back") and overlay.handle_back():
		return true
	close_modal()
	return true

func _unhandled_input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	var vp:=get_viewport()
	if is_instance_valid(overlay):
		if modal_id in ["haul","skip"] and e.keycode==KEY_ENTER:
			if vp:vp.set_input_as_handled()
			Game.start_dinner()
		elif modal_id in ["workshop","protection","life_support"]:
			if vp:vp.set_input_as_handled()
			overlay.key_pressed(e.keycode)
		return
	if e.keycode>=KEY_1 and e.keycode<=KEY_5:
		if vp:vp.set_input_as_handled()
		open_book(e.keycode-KEY_1)
		return
	match e.keycode:
		KEY_ENTER, KEY_SPACE:
			if vp:vp.set_input_as_handled()
			_primary()
		KEY_LEFT, KEY_A:
			if can_shift_shaft():
				if vp:vp.set_input_as_handled()
				_drive(-1)
		KEY_RIGHT, KEY_D:
			if can_shift_shaft():
				if vp:vp.set_input_as_handled()
				_drive(1)
		KEY_N:
			if vp:vp.set_input_as_handled()
			if Game.s.evening:
				_primary()
			else:
				_skip_prompt()
		KEY_Q:
			if vp:vp.set_input_as_handled()
			change_district(-1)
		KEY_E:
			if vp:vp.set_input_as_handled()
			change_district(1)
		KEY_M:
			if vp:vp.set_input_as_handled()
			open_device("district")
		KEY_Z:
			if vp:vp.set_input_as_handled()
			open_device("field_build")
		KEY_F:
			if vp:vp.set_input_as_handled()
			open_device("chapters")
		KEY_6:
			if vp:vp.set_input_as_handled()
			open_device("life_support")
		KEY_7:
			if vp:vp.set_input_as_handled()
			open_device("reef")
		KEY_8:
			if vp:vp.set_input_as_handled()
			open_device("wilds")
		KEY_9:
			if vp:vp.set_input_as_handled()
			open_device("convoy")
		KEY_P:
			if vp:vp.set_input_as_handled()
			open_device("journey")
		KEY_R:
			if vp:vp.set_input_as_handled()
			open_record(4)
		KEY_T:
			if vp:vp.set_input_as_handled()
			open_device("research")
		KEY_J:
			if vp:vp.set_input_as_handled()
			open_device("guestbook")
		KEY_U:
			if vp:vp.set_input_as_handled()
			open_device("protection")
		KEY_C:
			if vp:vp.set_input_as_handled()
			open_device("chef")
		KEY_B:
			if vp:vp.set_input_as_handled()
			open_device("pack")
		KEY_H:
			if vp:vp.set_input_as_handled()
			open_device("medals")
		KEY_G:
			if vp:vp.set_input_as_handled()
			open_device("book")
		KEY_V:
			if vp:vp.set_input_as_handled()
			open_device("hangar")
		KEY_I:
			if vp:vp.set_input_as_handled()
			open_book(2)
		KEY_TAB:
			if vp:vp.set_input_as_handled()
			open_book(0)
