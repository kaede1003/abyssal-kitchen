extends RefCounted
## A single sky and ground vignette holds all navigation. The playable ship
## and its docking corridor remain clear at every supported window size.
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const Dial=preload("res://game/ui/instruments.gd")
const SkyMeter=preload("res://game/screen/sky_meter.gd")
const Weather=preload("res://game/food/service_weather.gd")
const Data=preload("res://game/field/records.gd")
const Portrait=preload("res://game/art/robot/wardrobe.png")
const NAV:=[["rope","装备","主武器与装备升级    1"],["stove","餐厅","设施和雇员    2"],["pack","仓库","补货与交易    3"],["repair","船坞","维修与燃料    4"],["journal","日志","任务与情报    5"]]

static func render(camp)->void:
	var hud:Control=camp.hud
	var s:=Game.s
	var env:Dictionary=Data.db().skies[s.get("climate",0)]
	var Outfit=preload("res://game/core/outfit.gd")
	var D=preload("res://game/core/districts.gd")
	var Meals=preload("res://game/core/shore_suppers.gd")
	var Guests=preload("res://game/food/regulars.gd")
	Ink.tint(hud,Rect2(0,0,1440,146),Color("081020d8"))
	Ink.tint(hud,Rect2(0,618,1440,192),Color("070e20ea"),true)

	# 1. Top-left compact status pill (Chef, Day, Planet, Sky Clock)
	Ink.backplate(hud,Rect2(18,14,412,86),.84)
	var h:int=int(s.look)
	var face:=Ink.key(hud,Rect2(26,20,74,74),camp.open_device.bind("chef"),"主厨机体    C",func(b):
		var v:=Vector2(0,-2 if b.is_hovered() else 0)
		b.draw_texture_rect_region(Portrait,Rect2(Vector2(2,2)+v,Vector2(70,68)),Rect2(h%16*128+33,h/16*112+5,56,51))
	)
	face.name="Profile"
	Ink.label(hud,"第 %d 天"%s.day,Rect2(110,19,138,40),26)
	var day:=Ink.link(hud,Rect2(108,58,144,36),"guard" if s.protected_sky else "signal",s.planet,
		camp.open_device.bind("hangar"),("故事模式" if s.mode=="story" else "无尽航行")+"\n"+s.planet,
		Ink.Fog if s.protected_sky else Ink.Pink,19)
	day.name="Planet"
	var terms:=Weather.caption(int(env.index),s.protected_sky,s.get("world",{}).has("continent"))
	if not s.protected_sky:terms+="\n加装 %d 星币"%int(env.cost)
	var meter:=SkyMeter.new()
	meter.conditions="%s  %s    V\n%s"%[env.name,env.module,terms]
	var forecast:=Ink.key(hud,Rect2(256,16,168,82),camp.open_device.bind("hangar"),"",meter.draw_meter)
	forecast.name="Atmosphere"
	forecast.add_child(meter)

	# 2. Top-center compact single-line objective badge (+ contextual quick chips)
	var next:Array=camp._goal()
	var obj_w:=clampf(UI.FONT.get_string_size(L10n.t(next[1]),0,-1,20).x+72.0,190.0,340.0)
	Ink.backplate(hud,Rect2(444,18,obj_w,50),.78)
	var target:Callable=camp.open_device.bind("journey") if next[1].begins_with("黑匣子") else camp.open_book.bind(4)
	if next.size()>3:target=camp.open_record.bind(next[3])
	Ink.link(hud,Rect2(456,18,obj_w-16,49),next[0],next[1],target,next[2],Ink.Gold,20).name="GoalChip"
	var chip_x:=454.0+obj_w
	if s.market and chip_x<840.0:
		Ink.backplate(hud,Rect2(chip_x,18,96,50),.78)
		Ink.link(hud,Rect2(chip_x+10,18,82,49),"fuel","黑市",camp.open_book.bind(2,"market"),"灰帽商人  %d 格燃料"%s.market_left,Ink.Aqua,19).name="MarketChip"
		chip_x+=106.0
	if not s.quest.is_empty() and Game.count(s.quest.item)>=s.quest.qty and chip_x<840.0:
		Ink.backplate(hud,Rect2(chip_x,18,112,50),.78)
		Ink.link(hud,Rect2(chip_x+10,18,98,49),"journal","可交付",camp.open_book.bind(4),Game.quest_text(),Ink.Aqua,19).name="QuestChip"

	# 3. Top-right resources + Manual + Pause pill
	Ink.backplate(hud,Rect2(918,14,504,64),.84)
	var top:=[["coin",str(s.credits),"星币",2],["star",str(s.rep),"口碑",1],["fuel","%d/%d"%[s.fuel,s.max_fuel],"星际燃料",3]]
	var rx:=[932,1076,1164]
	var rw:=[134,82,116]
	for i in 3:
		var tab:Array=top[i]
		Ink.link(hud,Rect2(rx[i],20,rw[i],52),tab[0],tab[1],camp.open_book.bind(tab[3]),tab[2],Ink.White,23)
	Dial.key(hud,"book",Rect2(1284,18,60,56),camp._manual,"随船手册    F1","","plain",1.12)
	Dial.key(hud,"pause",Rect2(1352,18,60,56),camp._pause,"暂停    Esc","","plain",1.12)

	# 4. Bottom-left unified icon-first hub dock (Workshop, Protection, Ship, Pack, Explore)
	var has_prot:=Outfit.enabled(s)
	var pending_comm:=0
	if s.world.has("journey"):
		for item:Dictionary in Game.Commissions.offers(s):
			if item.ready:pending_comm+=1
	var supper_ready:=false
	if s.world.has("atlas"):
		var order:=Meals.request(s)
		supper_ready=not order.is_empty() and int(order.get("left",1))==0
	var prot_ready:=false
	if has_prot:
		for id in Outfit.IDS:
			var bill:=Outfit.cost(s,id)
			if not bill.is_empty() and Game.has(bill) and Outfit.requirement(s,id).is_empty():
				prot_ready=true
				break
	var dock_items:Array=[
		{"name":"Workshop","icon":"drill","label":"工坊","call":camp.open_book.bind(0),"tip":"工坊与餐厅    Tab\n装备、餐厅、仓库、船坞与日志","mark":s.new_quest or Game.can_leave()}
	]
	if has_prot:
		dock_items.append({"name":"Protection","icon":"armor","label":"防护","call":camp.open_device.bind("protection"),"tip":"井下防护    U\n破层钻头、面具、喷气背包与环境防护","mark":prot_ready})
	dock_items.append({"name":"Hangar","icon":"ship","label":"飞船","call":camp.open_device.bind("hangar"),"tip":"星港船坞    V","mark":not s.protected_sky})
	dock_items.append({"name":"Pack","icon":"pack","label":"背包","call":camp.open_device.bind("pack"),"tip":"随身背包    B","mark":false})
	var explore_mark:bool=pending_comm>0 or supper_ready or (Guests.available() and not Guests.pinned().is_empty())
	dock_items.append({"name":"Explore","icon":"compass","label":"探索","call":camp.open_device.bind("explore"),"tip":"探索与档案\n图鉴、成就、矿区、航记与常客","mark":explore_mark})
	var tile_w:=100
	var tile_gap:=6
	var dock_w:=dock_items.size()*tile_w+(dock_items.size()-1)*tile_gap+24
	Ink.backplate(hud,Rect2(18,694,dock_w,96),.86)
	for i in dock_items.size():
		var item:Dictionary=dock_items[i]
		var b:=Ink.tile(hud,Rect2(30+i*(tile_w+tile_gap),700,tile_w,84),item.icon,item.label,item.call,item.tip,20)
		b.name=item.name
		b.mark=item.mark

	# 5. Bottom-center ship relocation pill (Endless Mode ONLY; fixed shaft in Story Mode!)
	if camp.can_shift_shaft() and not s.evening:
		Ink.backplate(hud,Rect2(604,704,248,78),.82)
		var where:="中央井" if s.site_x==0 else ("%s %d m"%["西" if s.site_x<0 else "东",absi(s.site_x)])
		var site:=Ink.label(hud,where,Rect2(658,708,140,56),22,Ink.White,UI.CENTER)
		UI.tip(site,"移泊换井口（不耗燃料）")
		var sites:Array=camp.stops()
		var here:=sites.find(s.site_x)
		for dx in [-1,1]:
			var hint:="向西移泊    A" if dx<0 else "向东移泊    D"
			var b:=Dial.key(hud,"left" if dx<0 else "right",Rect2(610 if dx<0 else 792,709,54,54),camp._drive.bind(dx),hint,"","plain",1.12)
			b.disabled=here+dx<0 or here+dx>=sites.size()
		for k in sites.size():
			var current:=k==here
			UI.swatch(hud,Rect2(669+110.0*k/maxf(1.0,sites.size()-1),767,8 if current else 4,4),Ink.Gold if current else (Ink.Aqua if s.world.get("soundings",{}).has(str(sites[k])) else Color("748999")))

	# 6. Bottom-right primary action cluster
	Ink.backplate(hud,Rect2(1012 if not s.evening else 1158,694,408 if not s.evening else 262,96),.86)
	if not s.evening:
		Ink.link(hud,Rect2(1024,708,136,68),"dinner","营业",camp._skip_prompt,"跳过白天    N\n"+terms,Ink.White,23)
	preload("res://game/screen/first_shift.gd").offer(camp)
	var action:="营业" if s.protected_sky else "舱内营业"
	Ink.main(hud,Rect2(1172,705,234,74),"dinner" if s.evening else "drill",action if s.evening else "下井",camp._primary,"准备晚餐    Enter\n"+terms if s.evening else "进入矿井    Enter")
