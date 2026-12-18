extends Control
## A pocket guestbook used both before departure and after closing.
signal closed
const Guests=preload("res://game/food/regulars.gd")
const Comic=preload("res://game/food/regular_comic.gd")
const Cast=preload("res://game/art/cast.gd")
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const Marks=preload("res://game/food/marks.gd")
const BOOK=preload("res://game/field/images/field-notes.png")
const PEN:=Color("492b30")
const RED:=Color("af3c28")
const TEAL:=Color("176766")
const FADED:=Color("805e4c")
var kind:=Guests.focus()
var comic:Control
var page:Control
var clock:=0.0


static func tag(host:Control,area:Rect2,open:Callable,letters:Array=[])->void:
	if not Guests.available():return
	var who:String=letters.back() if not letters.is_empty() else Guests.focus()
	var prompt:=Guests.hint(who)
	var title:String="常客簿" if Guests.pinned().is_empty() else "已留座"
	if not letters.is_empty():title="新来信" if Guests.rank(who)<3 else "新故事"
	var button:=Ink.key(host,area,open,"常客簿   ·   J\n"+Guests.NAMES[who]+"   "+prompt,func(b):
		var w:int=int(b.size.x)
		b.draw_style_box(UI.box(Color("122337ed"),Color("ffd28c" if b.is_hovered() else "63878e"),14,2),Rect2(0,2,w,62))
		b.draw_line(Vector2(56,10),Vector2(56,56),Color("74939980"),2)
		Cast.guest(b,Vector2(29,54),.6,who,1,"idle",1.55)
		Ink.text(b,Vector2(70,27),title,18,Ink.Gold,w-76)
		Ink.text(b,Vector2(70,53),Guests.dish(who),21,Ink.White,w-76)
		for j in 3:
			b.draw_circle(Vector2(w-55+14*j,21),4,Ink.Gold if Guests.rank(who)>j else Color("697984"))
	)
	button.name="Guestbook"


func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	if Game.s.phase=="dinner" and Game.s.dinner.get("stage")=="report":
		var letters:Array=Game.s.dinner.report.get("letters",[])
		if not letters.is_empty():kind=letters.back()
	page=UI.layer(self)
	_turn(kind)


func _turn(who:String)->void:
	kind=who
	UI.clear(page)
	for i in 3:
		var k:String=Guests.IDS[i]
		var b:=Ink.key(page,Rect2(286,257+i*99,384,94),_turn.bind(k),Guests.NAMES[k]+"   ·   "+str(i+1),_portrait.bind(k))
		b.name=k
	Ink.key(page,Rect2(1133,171,49,50),closed.emit,"合上常客簿   ·   J",func(b):
		Ink.text(b,Vector2(0,35),"×",36,RED if b.is_hovered() else PEN,49,UI.CENTER,false))
	var r:=Guests.rank(kind)
	var invite:="取消留座" if Guests.pinned()==kind else "下次留座" if Game.s.dinner.get("stage")=="report" else "预留座位"
	_action(Rect2(783,507,187,60),invite,_invite,"留座的常客优先入席   ·   Enter",TEAL)
	if r==3:
		_action(Rect2(981,507,187,60),"翻看漫画",_replay,"重读这段故事   ·   R",RED)
		Marks.stamp(page,"知己",Rect2(1061,251,84,42))
	else:
		var wish:=Guests.request(kind)
		UI.icon(page,wish[0],Vector2(816,388),4.2)
		if wish[1]!="":UI.icon(page,wish[1],Vector2(858,410),2.6)
		if Guests.pinned()==kind:Marks.stamp(page,"留座",Rect2(1061,251,84,42))
	queue_redraw()


func _action(area:Rect2,title:String,press:Callable,tip:String,tint:Color)->void:
	Ink.key(page,area,press,tip,func(b):
		b.draw_style_box(UI.box(tint.lightened(.1) if b.is_hovered() else tint,tint.darkened(.2),7,2),Rect2(Vector2.ZERO,b.size))
		Ink.text(b,Vector2(0,39),title,24,Ink.White,b.size.x,UI.CENTER,false))


func _portrait(b:Control,k:String)->void:
	var y:=69.0
	if k==kind or b.is_hovered():
		b.draw_rect(Rect2(0,6,384,82),Color("d19b5834"))
		b.draw_rect(Rect2(0,6,5,82),RED)
	b.draw_line(Vector2(0,93),Vector2(384,93),Color("98573135"),2)
	Cast.guest(b,Vector2(53,y+8),clock,k,1,"idle",2.35)
	Ink.text(b,Vector2(111,55),Guests.NAMES[k],26,RED if k==kind else PEN,166,HORIZONTAL_ALIGNMENT_LEFT,false)
	for i in 3:
		var p:=Vector2(286+31*i,46)
		b.draw_circle(p,10,RED if i<Guests.rank(k) else Color("c299754d"))
		if i<Guests.rank(k):b.draw_circle(p,4,Color("ffe7b5"))


func _draw()->void:
	draw_rect(UI.RECT,Color("080f21bc"))
	draw_texture_rect(BOOK,Rect2(189,109,1062,598),false)
	_line(294,229,"深夜常客",37,TEAL)
	_line(292,595,"飞船餐厅   ·   来客簿",21,FADED)
	_line(782,221,Guests.NAMES[kind],34,PEN)
	var entry:=Guests.memory(kind)
	var n:=Guests.rank(kind)
	if entry.is_empty():_line(784,274,"第一张便笺",21,RED)
	else:_line(784,274,"来过 %d 晚   ·   上次点了%s"%[entry.visits,Game.item_name(entry.last_dish)],20,FADED)
	draw_line(Vector2(784,295),Vector2(1166,295),Color("b88b6599"),2)
	if n>=3:
		_line(784,352,"《"+Guests.STORIES[kind]+"》",30,TEAL)
		_line(784,412,"“给我留个老位子吧。”",24,PEN)
		_line(784,465,"留座时多带一壶茶",21,RED)
	else:
		var wish:=Guests.request(kind)
		_line(784,339,"“"+wish[2]+"”",21,PEN)
		_line(895,400,Guests.dish(kind),29,TEAL)
		if wish[1]!="":
			_line(784,455,"当天采回   "+Game.item_name(wish[1]),23,RED)
			_line(784,489,Game.item_tip(wish[1]).get_slice("。",0),18,FADED)
		else:_line(784,458,"今晚的心愿",21,FADED)
	_line(786,597,"已留座   ·   "+Guests.NAMES[Guests.pinned()] if not Guests.pinned().is_empty() else "随到随坐",19,FADED)


func _line(x:int,y:int,s:String,font:int,tint:Color)->void:
	Ink.text(self,Vector2(x,y),s,font,tint,390,HORIZONTAL_ALIGNMENT_LEFT,false)


func _process(dt:float)->void:
	if not Game.settings.motion or is_instance_valid(comic):return
	clock+=dt
	for i in mini(3,page.get_child_count()):page.get_child(i).queue_redraw()


func _invite()->void:
	if Guests.invite(kind):_turn(kind)


func _replay()->void:
	if Guests.rank(kind)<3 or is_instance_valid(comic):return
	comic=Comic.new()
	add_child(comic)
	comic.play(kind)


func handle_back()->bool:
	if is_instance_valid(comic):
		comic.finish()
		return true
	return false


func _unhandled_input(event:InputEvent)->void:
	if is_instance_valid(comic) or not event is InputEventKey or not event.pressed or event.echo:return
	get_viewport().set_input_as_handled()
	var j:=Guests.IDS.find(kind)
	match event.keycode:
		KEY_1,KEY_2,KEY_3:_turn(Guests.IDS[event.keycode-KEY_1])
		KEY_LEFT,KEY_A:_turn(Guests.IDS[(j+2)%3])
		KEY_RIGHT,KEY_D:_turn(Guests.IDS[(j+1)%3])
		KEY_J,KEY_ESCAPE:closed.emit()
		KEY_R:_replay()
		KEY_ENTER,KEY_KP_ENTER:_invite()
