extends Control
## An illustrated opening page leads directly into a live landing.
const UI = preload("res://game/ui/ui.gd")
const Flight = preload("res://game/art/flight.gd")
const Cosmos = preload("res://game/space/cosmos.gd")
const Planet = preload("res://game/space/pixel_planet.gd")
const Vista = preload("res://game/art/vista.gd")
const Cast = preload("res://game/art/cast.gd")
var t:=0.0
var page: Control
var flight
var status: Label
var stage: String
var stage_time:=0.0
var skip: Button

class Frame extends Control:
	var scene:=0
	var time:=0.0
	var planet
	var debris: Array=[]
	func _ready() -> void:
		clip_contents=true
		if scene==0:
			planet=Planet.new(Game.s.biome,Game.s.seed_id,171,true)
			add_child(planet)
			for j in range(18):
				var item:=Planet.new(3,1938+j*175,82 if j==17 else (5+j*1.69))
				debris.append(item)
				add_child(item)
			_pose()
	func _pose() -> void:
		planet.point(Vector2(505,459),time)
		for i in range(17):
			var pos:=Vector2(fposmod(496+i*116.75-time*(9+i*.43),790)-62,32+fposmod(i*79.5,532))
			if pos.y>128 and pos.y<241 and pos.x>55 and pos.x<445:
				pos.y+=157
			debris[i].point(pos,time)
		debris[17].point(Vector2(40,377),time)
	func _process(dt: float) -> void:
		if Game.settings.motion:
			time+=dt
			if scene==0: _pose()
			queue_redraw()
	func _draw() -> void:
		match scene:
			0:
				Cosmos.stars(self,time,time*4)
				Vista.ship(self,Vector2(268,184+sin(time)*7),time,1,.95,4.9)
				for j in 5:
					draw_line(Vector2(25,151+j*19),Vector2(112+j*16,151+j*19),Color("99e9fe85"),2.0)
			1:
				draw_rect(Rect2(Vector2.ZERO,size),Color("341d35"))
				for j in 12:
					draw_rect(Rect2(51*j,0,6,215),Color("543248"))
				draw_rect(Rect2(38,12,628,159),Color("0d213a"))
				for j in 80:
					var pos:=Vector2(39+posmod(j*73-int(time*32),622),14+(j*89)%152)
					draw_rect(Rect2(pos,Vector2(2+j%9,2)),Color("86a6c9"))
				for j in 4:
					draw_line(Vector2(130+j*165,4),Vector2(73+j*165,186),Color("3a324c"),19)
				draw_rect(Rect2(0,144,800,97),Color("20243d"))
				for j in 18:
					draw_rect(Rect2(19+39*j,161,26,6),Color("fb8866") if j%2 else Color("3cdccc"))
				for x in [19,665]:
					draw_rect(Rect2(x-17,22,35,61),Color("ed5346"))
					draw_rect(Rect2(x-10,22,21,53),Color(1,.72,.39,.66+.34*sin(time*9)))
				Cast.chef(self,Vector2(199,229),time,1,"idle","none",8.5)
				draw_rect(Rect2(354,39,272,99),Color("1a1527"))
				for j in 8:
					draw_rect(Rect2(370+j*30,113,24,10),Color("ee5a4b") if j<2 else Color("593342"))
			2:
				draw_set_transform(Vector2(0,-108),0,Vector2(1.6,1.6))
				Vista.land(self,time,Game.s.biome,12.0,.58,Game.s.seed_id)
				draw_set_transform(Vector2.ZERO)
				Vista.ship(self,Vector2(348,100+sin(time*3)*4),time,1,.28,3.6,true)
				for i in range(5):
					draw_line(Vector2(46+i*22,65+i*13),Vector2(206,74+i*12),Color("ffb853"),3)

func _ready() -> void:
	if Game.s.phase=="intro" and Game.s.intro_page==0:
		_comic()
	elif Game.s.phase=="ending":
		_flight("exit")
	else:
		_flight("entry")

func _comic() -> void:
	stage="page"
	page=UI.layer(self)
	UI.swatch(page,UI.RECT,Color("0b1425"))
	UI.label(page,"序章    /    一家从天而降的餐厅",Rect2(53,23,1010,66),33,UI.CREAM)
	UI.label(page,"胡椒号  ·  航行日志    001",Rect2(948,34,432,47),18,UI.DIM,UI.RIGHT)
	var bounds:=[Rect2(55,108,615,477),Rect2(688,108,697,228),Rect2(688,355,697,230)]
	var lines:=["外环小行星带。今晚本来只要送一份外卖。","砰！一块陨石砸穿了引擎。","下方发现岩石行星。只能迫降了！"]
	for i in range(3):
		var r:Rect2=bounds[i]
		UI.swatch(page,r.grow(4),UI.CREAM)
		var cell:=Frame.new()
		cell.scene=i
		UI.place(page,cell,r)
		var w:float = minf(r.size.x-28,UI.FONT.get_string_size(lines[i],0,-1,20).x+30)
		UI.swatch(cell,Rect2(13,r.size.y-60,w,46),UI.CREAM)
		UI.label(cell,lines[i],Rect2(25,r.size.y-60,w-22,46),20,UI.INK)
		if i==1:
			UI.label(cell,"引 擎 离 线",Rect2(353,35,269,79),32,UI.RED,UI.CENTER)
	UI.label(page,"“还好，厨房能用。”",Rect2(53,613,915,67),37,UI.GOLD)
	UI.label(page,"附近有人家。说不定，一碗热汤就能换到回家的线索。",Rect2(57,680,983,65),22,UI.SKY)
	UI.button(page,"紧急着陆",Rect2(1047,643,339,79),_next,"primary",25)

func _flight(kind: String) -> void:
	if is_instance_valid(page):
		page.queue_free()
	stage=kind
	stage_time=0
	page=UI.layer(self)
	flight=Flight.new()
	var site:Dictionary=Game.launch_site()
	flight.setup(site,kind!="entry",Game.s.phase=="intro")
	page.add_child(flight)
	var p:=UI.panel(page,Rect2(25,23,398,61),Color("101b2ee7"),UI.BORDER)
	UI.icon(p,"ship",Vector2(34,31),3)
	var label:String = Game.s.planet
	UI.label(p,("着陆   ·   " if kind=="entry" else "离港   ·   ")+label,Rect2(66,0,320,61),22)
	status=UI.outline(UI.label(page,flight.caption(),Rect2(201,697,1038,61),26,UI.CREAM,UI.CENTER),7)
	skip=UI.button(page,"跳过",Rect2(1183,703,215,57),_next,"quiet",19)
	if not Game.settings.motion:
		call_deferred("_next")

func _summary() -> void:
	stage="summary"
	status.hide()
	skip.hide()
	var p:=UI.panel(page,Rect2(32,119,386,260),Color("101b2eec"),UI.BORDER)
	UI.label(p,"新店开张",Rect2(27,17,315,48),26,UI.MINT)
	UI.label(p,"转让收入   +%d 星币" % Game.s.landing.sale,Rect2(27,77,323,42),20,UI.CREAM)
	UI.label(p,"航行消耗   %d 格燃料"% Game.s.landing.cost,Rect2(27,118,323,44),20,UI.SKY)
	UI.icon(p,Game.s.landing.gift if Game.s.landing.qty>0 else "map",Vector2(48,204),3.5)
	UI.label(p,"着陆礼   %s ×%d" % [Game.item_name(Game.s.landing.gift),Game.s.landing.qty] if Game.s.landing.qty>0 else "故地重访  ·  井道保留",Rect2(81,172,285,62),21,UI.GOLD)
	UI.button(page,"开始探索",Rect2(1017,692,365,72),_next,"primary",23)

func _process(dt: float) -> void:
	t+=dt
	stage_time+=dt
	if stage in ["page","summary"]:
		return
	flight.advance(dt)
	status.text=flight.caption()
	if stage_time>=Flight.DURATION:
		_next()

func _next() -> void:
	match stage:
		"page":
			Game.s.intro_page=1
			Game.save_game()
			_flight("entry")
		"entry":
			if Game.s.phase=="intro":
				Game.go("base")
			else:
				flight.at=Flight.DURATION
				flight.queue_redraw()
				_summary()
		"exit":
			Game.finish_takeoff()
		"summary":
			Game.s.landing={}
			Game.go("base")

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER,KEY_SPACE]:
		get_viewport().set_input_as_handled()
		_next()
