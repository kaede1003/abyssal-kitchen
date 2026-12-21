extends Control
## Blueprint for the current hull. Either rig can be paired with either oven.
signal closed
const Lab=preload("res://game/core/research.gd")
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const L=preload("res://game/ui/ledger.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Hulls=preload("res://game/art/hulls.gd")
const Samples=preload("res://game/field/artwork.gd")
const NAVY:=Color("0a172bf7")
const STEEL:=Color("7e9db2")
const AQUA:=Color("78e8e1")
const BRASS:=Color("ffcb7c")
const ROUTES:=[Vector2(261,393),Vector2(639,393)]
var selected:=0
var sample:=""
var panel: Control
var _hero: Control
var _routes: Control
var clock:=0.0
var cooldown:=0.0


func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_hero=UI.layer(self)
	_hero.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp:=ShaderMaterial.new()
	crisp.shader=preload("res://game/art/pixel_crisp.gdshader")
	_hero.material=crisp
	_hero.draw.connect(_draw_hero)
	draw.connect(_hero.queue_redraw)
	_routes=UI.layer(self)
	_routes.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_routes.draw.connect(_draw_routes)
	draw.connect(_routes.queue_redraw)
	panel=UI.layer(self)
	Dial.key(self,"close",Rect2(1313,32,70,72),closed.emit,"返回营地    Esc","","plain",1.25)
	_refresh()


func _draw_hero() -> void:
	Hulls.preview(_hero,Game.s.hull,Rect2(133,123,592,259),1.0)
	UI.Cast.chef(_hero,Vector2(141,365),clock,1,"idle","drill",3.0)


func _draw_routes() -> void:
	for i in 2:
		var from:=Vector2(354+179*i,334)
		var to:Vector2=ROUTES[i]
		var tint:=AQUA if i==0 else BRASS
		_routes.draw_polyline(PackedVector2Array([from,from+Vector2(0,20),to-Vector2(0,12),to]),Color(tint,.72),2,true)
		_routes.draw_circle(from,9,Color("081627"))
		_routes.draw_circle(from,6+sin(clock*3)*1.2,tint)
		_routes.draw_circle(to,4,tint)
		Ink.text(_routes,to+Vector2(-160,33),"下潜舱" if i==0 else "料理舱",23,tint,320,UI.CENTER)


func _process(dt: float) -> void:
	cooldown=maxf(0.0,cooldown-dt)
	if Game.settings.motion:
		clock+=dt
		queue_redraw()


func _choose(i: int) -> void:
	if i==selected:return
	selected=i
	sample=""
	_refresh()


func _material(dir: int) -> void:
	var options := Lab.samples(Game.s)
	if options.is_empty():return
	options.push_front("")
	sample=options[posmod(options.find(sample)+dir,options.size())]
	_refresh()


func _switch() -> void:
	if Lab.equip(Game,Lab.IDS[selected]):
		Sound.fx("servo")
		_refresh()


func _develop(id: String, n: int) -> void:
	if cooldown>0.0:return
	if id!=Lab.IDS[selected] or not Lab.develop(Game,id,n,sample):
		Sound.fx("deny")
		return
	cooldown=.4
	Sound.fx("upgrade")
	if Game.count(sample)==0:sample=""
	_refresh()


func _refresh() -> void:
	UI.clear(panel)
	var s:=Game.s
	var id:String=Lab.IDS[selected]
	var level:=Lab.rank(s,id)
	var n:=Lab.progress(s)
	var maxed:=level==Lab.MAX_RANK
	var choices:=Lab.samples(s)
	if sample not in choices:sample=""
	for i in Lab.IDS.size():
		var name_:String=Lab.IDS[i]
		var x:=92+378*(i/2)
		var y:=448+121*(i%2)
		var text:String=Lab.TITLES[name_]+"    "+str(i+1)+"\n同一舱室只可启用一项，换装不花星币。"
		if Lab.rank(s,name_):text+="\n现有 "+_effect(name_,Lab.rank(s,name_))
		var b:=Ink.key(panel,Rect2(x,y,345,108),_choose.bind(i),text,_branch.bind(i))
		b.name=name_
	var cost:=Lab.quote(s,id,sample)
	var active:=Lab.active(s,id)
	if level>0 and not active:
		L.link(panel,"Mount",Rect2(921,665,176,66),"repair","装配",_switch,"装配已完成的工艺    R\n替换本舱室当前装配。",AQUA)
	elif active:
		var badge:=Panel.new()
		badge.add_theme_stylebox_override("panel",UI.box(Color("163d4990"),AQUA if selected<2 else BRASS,14,1))
		UI.place(panel,badge,Rect2(920,676,126,44))
		L.label(panel,"已装配",920,676,126,44,21,AQUA if selected<2 else BRASS,UI.CENTER)
	if not maxed:
		var ready:bool=n>=Lab.REQUIRED[level] and Game.has(cost)
		var hint:="研究并装配    Enter\n同舱的原工艺保留，可免费换回。"
		if n<Lab.REQUIRED[level]:hint="还差 %d 点。首次考察、追猎、私房菜各 2 点。\n最多 24 点，与航灯总数取高。\n每种行星地质首次采获另加 3 点。"%(Lab.REQUIRED[level]-n)
		elif not ready:hint="还缺  "+Game.cost_text(cost,true)
		L.action(panel,"Develop",Rect2(1090,666,252,73),Lab.ICONS[id],"研究并装配",_develop.bind(id,level),hint,ready)
		var tags:=cost.keys()
		for i in tags.size():_cost(tags[i],cost[tags[i]],450+46*i)
		if not choices.is_empty():
			var legend:="换用本区原料" if sample.is_empty() else "切换材料"
			L.link(panel,"Material",Rect2(918,602,270,52),"pack",legend,_material.bind(1),
				"轮换材料    Q / E\n同生境的野生原料可替代稀有物资，省两成星币。",BRASS,20)
		else:
			L.label(panel,"可用本区野生原料替代，省两成星币",923,604,435,46,19,STEEL)
	queue_redraw()


func _cost(id: String, count: int, y: int) -> void:
	var have:=Game.count(id)
	var unit:=UI.layer(panel,Rect2(915,y,441,44))
	if id.begins_with("D"):
		var icon:=TextureRect.new()
		icon.texture=Samples.texture(id)
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		UI.place(unit,icon,Rect2(3,1,42,42))
	else:UI.icon(unit,id,Vector2(24,22),2.65)
	var label:=Game.item_name(id)
	var size:=mini(21,floori(195/maxf(1.0,label.length())))
	L.label(unit,label,59,0,199,44,size,Ink.White)
	L.label(unit,"× %d"%count,255,0,91,44,21,AQUA if have>=count else Ink.Pink,UI.RIGHT)
	L.label(unit,"余 %d"%have,345,0,95,44,17,STEEL,UI.RIGHT)
	if id.begins_with("D"):UI.tip(unit,Game.Records.row(id).detail)
	else:UI.tip(unit,Game.item_tip(id) if id!="credits" else "营业收入与交易所得")


func _branch(b: Control, i: int) -> void:
	var tone:=AQUA if i<2 else BRASS
	var id:String=Lab.IDS[i]
	var n:=Lab.rank(Game.s,id)
	if selected==i or b.is_hovered():
		b.draw_colored_polygon(PackedVector2Array([Vector2(0,9),Vector2(342,9),Vector2(322,47),Vector2(342,97),Vector2(0,97)]),Color(tone,.14 if selected==i else .06))
		b.draw_line(Vector2(0,9),Vector2(0,97),tone,4)
	UI.Cast.item(b,Vector2(47,52),Lab.ICONS[id],4.0)
	Ink.text(b,Vector2(94,50),Lab.TITLES[id],25,Ink.White if selected==i else Ink.Fog,146)
	for j in Lab.MAX_RANK:
		var p:=Vector2(101+j*23,74)
		L._diamond(b,p,6,tone if j<n else Color("41576a"))
	if Lab.active(Game.s,id):
		Ink.text(b,Vector2(233,48),"已装配",17,tone,89)


func _blueprint() -> void:
	for x in range(92,824,24):
		draw_line(Vector2(x,132),Vector2(x,391),Color("6197ae17"))
	for y in range(132,392,24):
		draw_line(Vector2(92,y),Vector2(824,y),Color("6197ae17"))
	var center:=Vector2(450,258)
	L._glow(self,center,271,Color("2588c54c"))
	for k in 4:
		var a:=k*PI*.5+.1
		draw_arc(center,145,a,a+1.37,32,Color("90cfdd48"),1.5,true)


func _effect(id: String, n: int) -> String:
	match id:
		"torque":return "钻速 +%d%%    载重 +%d kg"%[n*3,n*2]
		"oxygen":return "供氧 +%d 秒    容积 +%d 格"%[n*7,n]
		"griddle":return "前六份鲜味家常菜  每份 +%d"%(n*3)
		_:return "前三份鲜味深层特餐  每份 +%d"%(n*5)


func _draw() -> void:
	draw_rect(UI.RECT,Color("050c1ad8"))
	Ink.console_frame(self,Rect2(47,43,1346,724),0.96,Color("6bb0c2"),Color("e8b96d"))
	draw_line(Vector2(87,119),Vector2(1354,119),Color("6bb0c248"),1.5)
	draw_line(Vector2(863,156),Vector2(863,704),Color("6bb0c248"),1.5)
	draw_line(Vector2(906,443),Vector2(1355,443),Color("6bb0c248"),1.5)
	UI.Cast.item(self,Vector2(116,81),"chip",3.7)
	Ink.text(self,Vector2(159,95),"舰载工艺",32,Ink.Gold,215)
	Ink.text(self,Vector2(348,92),Game.s.ship_name,23,STEEL,254)
	Ink.text(self,Vector2(608,92),"研究进度  %d 点"%Lab.progress(Game.s),22,AQUA,278)
	UI.Cast.item(self,Vector2(990,81),"yeast",3)
	Ink.text(self,Vector2(1018,92),str(Game.count("yeast")),23,Ink.White,100)
	UI.Cast.item(self,Vector2(1136,81),"credits",3)
	Ink.text(self,Vector2(1166,92),str(Game.s.credits),23,BRASS,145)
	_blueprint()
	var id:String=Lab.IDS[selected]
	var level:=Lab.rank(Game.s,id)
	var tone:=AQUA if selected<2 else BRASS
	UI.Cast.item(self,Vector2(961,206),Lab.ICONS[id],6)
	Ink.text(self,Vector2(1030,196),Lab.TITLES[id],32,Ink.White,327)
	var stage:="尚未研究" if level==0 else ("已达满级" if level==Lab.MAX_RANK else "%d 级"%level)
	Ink.text(self,Vector2(1032,235),stage,22,tone,314)
	var note:String=["加速破岩，仍需对应钻头。","氧气瓶和货舱同步扩容。","鲜货入汤、烤蟹或蟹串，另收小费。","现采月白蚌或焰心果入菜，另收小费。"][selected]
	Ink.text(self,Vector2(918,289),note,21,Ink.Fog,430)
	var next:=mini(level+1,Lab.MAX_RANK)
	Ink.text(self,Vector2(918,340),_effect(id,next),23,tone,433)
	if level<Lab.MAX_RANK:
		var need:=int(Lab.REQUIRED[level])-Lab.progress(Game.s)
		var gate:="研究还差 %d 点"%need if need>0 else "研究条件已达成"
		Ink.text(self,Vector2(918,402),"升至 %d 级  "%next+gate,21,Ink.Pink if need>0 else Ink.White,438)
	else:
		Ink.text(self,Vector2(918,402),"本项工艺已达最高等级",21,Ink.White,438)
		var center:=Vector2(1125,550)
		L._glow(self,center,107,Color(tone,.24))
		draw_arc(center,74,0,TAU,72,Color(tone,.55),2,true)
		draw_arc(center,68,0,TAU,72,Color(tone,.45),1,true)
		for i in 8:
			L._diamond(self,center+Vector2.RIGHT.rotated(i*PI/4.0)*74,6,tone)
		for side in [-1,1]:
			for i in 3:
				var stem:=Vector2(side*147,-16+i*16)
				draw_line(center+stem,center+Vector2(side*89,stem.y),Color(tone,.48),2)
				L._diamond(self,center+stem,4,tone)
		UI.Cast.item(self,center,"achievement",6)
	UI.Cast.item(self,Vector2(124,711),"ship",3)
	Ink.text(self,Vector2(161,720),"每舱可装配一项工艺，换星后保留。",21,STEEL,627)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:return
	get_viewport().set_input_as_handled()
	match event.keycode:
		KEY_LEFT,KEY_RIGHT:_choose(selected^2)
		KEY_UP,KEY_DOWN:_choose(selected^1)
		KEY_1,KEY_2,KEY_3,KEY_4:_choose(event.keycode-KEY_1)
		KEY_T,KEY_ESCAPE:closed.emit()
		KEY_R:_switch()
		KEY_Q,KEY_E:_material(-1 if event.keycode==KEY_Q else 1)
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:_develop(Lab.IDS[selected],Lab.rank(Game.s,Lab.IDS[selected]))
