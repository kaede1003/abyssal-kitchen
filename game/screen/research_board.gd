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
const NAVY:=Color("f2e4c6fa")
const STEEL:=Color("61482f")
const AQUA:=Color("16695e")
const BRASS:=Color("9a520d")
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
		_routes.draw_polyline(PackedVector2Array([from,from+Vector2(0,20),to-Vector2(0,12),to]),Color(tint,.78),2,true)
		_routes.draw_circle(from,9,Color("faf1dc"))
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
		badge.add_theme_stylebox_override("panel",UI.box(Color("e2f1ea") if selected<2 else Color("f3dfad"),AQUA if selected<2 else BRASS,14,1))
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
	var is_sel: bool = selected == i
	var is_hot: bool = b is BaseButton and (b as BaseButton).is_hovered()
	var card:=Rect2(0,4,b.size.x,b.size.y-8)
	var bg:=Color("fff6e3") if is_sel else (Color("f8edd5") if is_hot else Color("f3e5c6"))
	var rim:=tone if is_sel else (Color(tone,0.65) if is_hot else Color("8b694088"))
	b.draw_style_box(UI.box(bg,rim,10,2 if is_sel else 1),card)
	if is_sel or is_hot:
		b.draw_rect(Rect2(2,12,4,b.size.y-24),tone)
	UI.Cast.item(b,Vector2(38,52),Lab.ICONS[id],3.4)
	Ink.text(b,Vector2(72,33),Lab.TITLES[id],22,Ink.White if is_sel else Ink.Fog,162)
	if Lab.active(Game.s,id):
		Ink.pill(b,Rect2(244,14,84,22),"已装配",tone,13)
	for j in Lab.MAX_RANK:
		var p:=Vector2(78+j*18,51)
		L._diamond(b,p,4.6,tone if j<n else Color("c7b28b"))
	Ink.text(b,Vector2(228,56),"Lv.%d / %d"%[n,Lab.MAX_RANK],14,tone if n>0 else Ink.Fog,100,UI.RIGHT,false)
	var track:=Rect2(72,81,256,11)
	b.draw_style_box(UI.box(Color("e2cfa9"),Color("8a663d"),5,1),track)
	if n>=Lab.MAX_RANK:
		Ink.text(b,Vector2(72,75),"研究进度",13,STEEL,92,HORIZONTAL_ALIGNMENT_LEFT,false)
		Ink.text(b,Vector2(168,75),"满级",13,AQUA,160,UI.RIGHT,false)
		b.draw_style_box(UI.box(AQUA,Color.TRANSPARENT,4,0),Rect2(track.position+Vector2(2,2),track.size-Vector2(4,4)))
	else:
		var prog:=Lab.progress(Game.s)
		var req:=maxi(1,int(Lab.REQUIRED[n]))
		var ready:=prog>=req
		var ratio:=clampf(float(prog)/float(req),0.0,1.0)
		var fill_col:=AQUA if ready else Ink.Gold
		var val_txt:="%d / %d  已达标"%[prog,req] if ready else "%d / %d"%[prog,req]
		Ink.text(b,Vector2(72,75),"研究进度",13,STEEL,92,HORIZONTAL_ALIGNMENT_LEFT,false)
		Ink.text(b,Vector2(168,75),val_txt,13,fill_col,160,UI.RIGHT,false)
		if ratio>0.0:
			var fw:=maxf(4.0,(track.size.x-4.0)*ratio)
			b.draw_style_box(UI.box(fill_col,Color.TRANSPARENT,4,0),Rect2(track.position+Vector2(2,2),Vector2(fw,track.size.y-4.0)))


func _blueprint() -> void:
	for x in range(92,824,24):
		draw_line(Vector2(x,132),Vector2(x,391),Color("7d58301e"))
	for y in range(132,392,24):
		draw_line(Vector2(92,y),Vector2(824,y),Color("7d58301e"))
	var center:=Vector2(450,258)
	L._glow(self,center,260,Color("b4874626"))
	for k in 4:
		var a:=k*PI*.5+.1
		draw_arc(center,145,a,a+1.37,32,Color("7d583055"),1.6,true)


func _effect(id: String, n: int) -> String:
	match id:
		"torque":return "钻速 +%d%%    载重 +%d kg"%[n*3,n*2]
		"oxygen":return "供氧 +%d 秒    容积 +%d 格"%[n*7,n]
		"griddle":return "前六份鲜味家常菜  每份 +%d"%(n*3)
		_:return "前三份鲜味深层特餐  每份 +%d"%(n*5)


func _draw() -> void:
	draw_rect(UI.RECT,Color("160e07d8"))
	Ink.console_frame(self,Rect2(47,43,1346,724),0.96,Ink.Aqua,Ink.Brass)
	draw_line(Vector2(87,119),Vector2(1354,119),Color("7d583055"),1.5)
	draw_line(Vector2(863,156),Vector2(863,704),Color("7d583055"),1.5)
	draw_line(Vector2(906,443),Vector2(1355,443),Color("7d583055"),1.5)
	UI.Cast.item(self,Vector2(116,81),"chip",3.7)
	Ink.text(self,Vector2(159,95),"舰载工艺",32,Ink.Gold,215)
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
