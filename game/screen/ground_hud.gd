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
	Ink.tint(hud,Rect2(0,0,1440,174),Color("081020dc"))
	Ink.tint(hud,Rect2(0,577,1440,233),Color("070e20ee"),true)
	Ink.backplate(hud,Rect2(18,13,437,96))
	Ink.backplate(hud,Rect2(745,13,674,70))
	Ink.backplate(hud,Rect2(1328,103,78,316))
	Ink.backplate(hud,Rect2(18,693,447,102))
	Ink.backplate(hud,Rect2(1004 if not s.evening else 1157,692,409 if not s.evening else 256,94))
	if not s.evening: Ink.backplate(hud,Rect2(588,695,264,89))
	var h:int=int(s.look)
	var face:=Ink.key(hud,Rect2(24,19,80,78),camp.open_device.bind("chef"),"主厨机体    C",func(b):
		var v:=Vector2(0,-3 if b.is_hovered() else 0)
		b.draw_texture_rect_region(Portrait,Rect2(Vector2(2,1)+v,Vector2(79,72)),Rect2(h%16*128+33,h/16*112+5,56,51))
	)
	face.name="Profile"
	Ink.label(hud,"第 %d 天"%s.day,Rect2(118,19,149,44),29)
	# The numeral counts restaurant shifts. Only the clock on its right
	# follows the local sunrise, even before a new shift has started.
	var day:=Ink.link(hud,Rect2(116,61,150,42),"guard" if s.protected_sky else "signal",s.planet,
		camp.open_device.bind("hangar"),("故事" if s.mode=="story" else "无尽")+"    ·    "+s.planet+"\n晚市结束后开始下一个营业日。",
		Ink.Fog if s.protected_sky else Ink.Pink,21)
	day.name="Planet"
	var terms:=Weather.caption(int(env.index),s.protected_sky,Game.s.get("world",{}).has("continent"))
	if not s.protected_sky:terms+="\n机库停运 · 加装 %d 星币"%int(env.cost)
	var meter:=SkyMeter.new()
	meter.conditions=env.name+"   ·   "+env.module+"    V\n"+terms
	var forecast:=Ink.key(hud,Rect2(270,17,181,88),camp.open_device.bind("hangar"),"",meter.draw_meter)
	forecast.name="Atmosphere"
	forecast.add_child(meter)
	var top:=[["coin",str(s.credits),"星币",2],["star",str(s.rep),"口碑",1],["fuel","%d / %d"%[s.fuel,s.max_fuel],"星际燃料",3]]
	for i in 3:
		var tab:Array=top[i]
		Ink.link(hud,Rect2([758,945,1073][i],20,[177,114,170][i],53),tab[0],tab[1],camp.open_book.bind(tab[3]),tab[2],Ink.White,25)
	Dial.key(hud,"book",Rect2(1252,16,68,62),camp._manual,"随船手册    F1")
	Dial.key(hud,"pause",Rect2(1340,16,68,62),camp._pause,"暂停    Esc")
	preload("res://game/food/regular_book.gd").tag(hud,Rect2(475,17,248,67),camp.open_device.bind("guestbook"))
	if s.world.has("atlas"):
		preload("res://game/screen/relay_log.gd").station(camp)
	if s.world.has("journey"):
		# In the story the robot walks across the whole foreground.
		# Keep a clear lane above the controls, level with the district dial.
		var row_y:int=626 if s.mode=="story" else 609
		var height:int=58 if s.mode=="story" else 66
		var button_y:int=row_y+(2 if s.mode=="story" else 6)
		Ink.backplate(hud,Rect2(919,row_y,238,height))
		var chapter:=Ink.link(hud,Rect2(940,button_y+1,202,50),"journal","深井航记",camp.open_device.bind("chapters"),
			"地层故事与随船挂件    F\n前往一处井口，寻找岩层中的信号。",Ink.Gold,22)
		chapter.name="Chapters"
		Ink.backplate(hud,Rect2(1166,row_y,246,height))
		Ink.link(hud,Rect2(1175,button_y+1,118,50),"cap","逐潮纪",camp.open_device.bind("wilds"),
			"逐潮纪    8\n循迹而下，留种共生或采鲜入菜。",Ink.Aqua,22).name="Wilds"
		Ink.link(hud,Rect2(1298,button_y+1,111,50),"carapace","沉城",camp.open_device.bind("reef"),
			"活礁沉城    7\n探索鲸骨湾的两条支路，装配脉冲枪的藻芯与瓷环。",Ink.Gold,22).name="Reef"
		var local:bool=s.world.has("law_seed")
		var tip:="返航线索、考察与巢穴    P"
		if local:tip=preload("res://game/world/planet_laws.gd").hint(s.seed_id)+"    P"
		Ink.backplate(hud,Rect2(21,row_y,331,height))
		var log_button:=Ink.link(hud,Rect2(38,button_y,147,54),"signal","星球" if local else "黑匣子",camp.open_device.bind("journey"),tip,Ink.Aqua,22)
		log_button.name="Journey"
		var amount:=0
		var payout:=0
		for item:Dictionary in Game.Commissions.offers(s):
			if item.ready:
				amount+=1
				payout+=int(item.price)
		if amount:
			Ink.backplate(hud,Rect2(362,row_y,163,height))
			var award:=Ink.link(hud,Rect2(368,button_y,152,54),"coin","待领  %d"%amount,camp.open_record.bind(4),
				"委托回报    R\n可选物资或星币，最多 %d 星币。"%payout,Ink.Gold,21)
			award.name="Awards"
		Ink.link(hud,Rect2(203,button_y,143,54),"repair","遗物",camp.open_device.bind("field_build"),"遗物工坊    Z\n探索和追猎解锁图纸。下潜按 Z 使用。",Ink.Gold,22).name="Relics"
	var next:Array=camp._goal()
	var show_job:bool=not s.quest.is_empty() and Game.count(s.quest.item)>=s.quest.qty
	var width:=maxf(215.0,UI.FONT.get_string_size(next[1],0,-1,21).x+76)
	Ink.backplate(hud,Rect2(19,116,width,52+(int(s.market)+int(show_job))*48),.71)
	var target:Callable=camp.open_device.bind("journey") if next[1].begins_with("黑匣子") else camp.open_book.bind(4)
	if next.size()>3:target=camp.open_record.bind(next[3])
	Ink.link(hud,Rect2(33,116,width-20,49),next[0],next[1],target,next[2],Ink.Gold,21)
	if s.market:
		Ink.link(hud,Rect2(33,170,198,44),"fuel","黑市",camp.open_book.bind(2,"market"),"灰帽商人    ·    %d 格燃料" % s.market_left,Ink.Aqua)
	if not s.quest.is_empty() and Game.count(s.quest.item)>=s.quest.qty:
		Ink.link(hud,Rect2(33,211 if s.market else 166,211,46),"journal","交付委托",camp.open_book.bind(4),Game.quest_text(),Ink.Aqua)
	for i in 5:
		var nav:Array=NAV[i]
		var b:=Ink.tile(hud,Rect2(24+i*87,699,79,91),nav[0],nav[1],camp.open_book.bind(i),nav[2])
		b.mark=(i==4 and s.new_quest) or (i==3 and Game.can_leave())
	var tools:=[["ship","舰队","hangar","V"],["journal","图鉴","book","G"],["achievement","成就","medals","H"],["pack","背包","pack","B"]]
	for i in 4:
		var tool:Array=tools[i]
		var key:=Ink.tile(hud,Rect2(1330,112+i*77,75,67),tool[0],"",camp.open_device.bind(tool[2]),tool[1]+"    "+tool[3])
		key.mark=i==0 and not s.protected_sky
	if not s.evening:
		var where:="中央井" if s.site_x==0 else ("%s %d m" % ["西" if s.site_x<0 else "东",absi(s.site_x)])
		var site:=Ink.label(hud,where,Rect2(646,705,148,60),23,Ink.White,UI.CENTER)
		UI.tip(site,"主厨选择井口  ·  飞船留守" if s.mode=="story" else "移泊换井口    ·    不耗燃料")
		var sites:Array=camp.stops()
		var here:=sites.find(s.site_x)
		for dx in [-1,1]:
			var hint:="向西移泊    A" if dx<0 else "向东移泊    D"
			if s.mode=="story":hint="西侧井口    A" if dx<0 else "东侧井口    D"
			var b:=Dial.key(hud,"left" if dx<0 else "right",Rect2(590 if dx<0 else 787,705,63,61),camp._drive.bind(dx),hint,"","plain",1.22)
			b.disabled=here+dx<0 or here+dx>=sites.size()
		for k in sites.size():
			var current:=k==here
			UI.swatch(hud,Rect2(657+120.0*k/(sites.size()-1),769,8 if current else 4,4),Ink.Gold if current else (Ink.Aqua if s.world.get("soundings",{}).has(str(sites[k])) else Color("748999")))
		Ink.link(hud,Rect2(1012,708,139,67),"dinner","营业",camp._skip_prompt,"跳过白天    N\n"+terms,Ink.White,24)
	preload("res://game/screen/first_shift.gd").offer(camp)
	var action:="营业" if s.protected_sky else "舱内营业"
	Ink.main(hud,Rect2(1168,701,230,74),"dinner" if s.evening else "drill",action if s.evening else "下井",camp._primary,"准备晚餐    Enter\n"+terms if s.evening else "进入矿井    Enter")
