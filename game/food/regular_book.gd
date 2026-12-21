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
	var button:=Ink.key(host,area,open,"常客簿    J\n"+Guests.NAMES[who]+"  "+prompt,func(b):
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
		var b:=Ink.key(page,Rect2(218,210+i*116,442,104),_turn.bind(k),"查看"+Guests.NAMES[k]+"心愿",_portrait.bind(k))
		b.name=k
	Ink.key(page,Rect2(1196,108,54,54),closed.emit,"合上常客簿    Esc",func(b):
		Ink.text(b,Vector2(0,38),"×",36,Ink.Gold if b.is_hovered() else Ink.Fog,54,UI.CENTER))
	var r:=Guests.rank(kind)
	var pinned:=Guests.pinned()
	var is_pinned:=(pinned==kind)
	var invite:String
	var btn_tint:Color
	var btn_tip:String
	if is_pinned:
		invite="取消留座"
		btn_tint=Color("b64a3a")
		btn_tip="已为"+Guests.NAMES[kind]+"预留今夜座位，点击取消    Enter"
	elif not pinned.is_empty():
		invite="改留此客"
		btn_tint=Color("1e6e78")
		btn_tip="当前已为"+Guests.NAMES[pinned]+"留座，点击改留给"+Guests.NAMES[kind]+"    Enter"
	else:
		invite="下次留座" if Game.s.dinner.get("stage")=="report" else "预留座位"
		btn_tint=Color("1e6e78")
		btn_tip="每晚可为一位常客优先留座    Enter"
	_action(Rect2(726,560,210,60),invite,_invite,btn_tip,btn_tint)
	if r==3:
		_action(Rect2(954,560,210,60),"翻看漫画",_replay,"重读这段故事    R",Color("9f4a2f"))
	else:
		var wish:=Guests.request(kind)
		UI.icon(page,wish[0],Vector2(768,412),4.3)
		if wish[1]!="":UI.icon(page,wish[1],Vector2(812,434),2.6)
	queue_redraw()


func _action(area:Rect2,title:String,press:Callable,tip:String,tint:Color)->void:
	Ink.key(page,area,press,tip,func(b):
		var hot:bool=b.is_hovered()
		var st:=UI.box(tint.lightened(.12) if hot else tint,Ink.Gold if hot else tint.lightened(.3),10,2)
		st.anti_aliasing=true
		st.corner_detail=6
		b.draw_style_box(st,Rect2(Vector2.ZERO,b.size))
		Ink.text(b,Vector2(0,39),title,23,Ink.White,b.size.x,UI.CENTER,false))


func _portrait(b:Control,k:String)->void:
	var hot:bool=(k==kind or b.is_hovered())
	var card:=Rect2(2,4,b.size.x-4,b.size.y-8)
	var bg:=Color("1b344ee8") if k==kind else (Color("14283fd4") if b.is_hovered() else Color("0d1c2eb8"))
	var rim:=Ink.Gold if k==kind else (Color("7bc0d299") if b.is_hovered() else Color("3b5c7066"))
	var st:=UI.box(bg,rim,11,2 if k==kind else 1)
	st.anti_aliasing=true
	st.corner_detail=6
	b.draw_style_box(st,card)
	if k==kind:
		b.draw_rect(Rect2(3,12,4,b.size.y-24),Ink.Gold)
	Cast.guest(b,Vector2(52,82),clock,k,1,"idle",2.35)
	Ink.text(b,Vector2(106,44),Guests.NAMES[k],25,Ink.Gold if hot else Ink.White,180)
	var rk:=Guests.rank(k)
	var stars:=""
	for s_i in 3:
		stars+="★" if s_i<rk else "☆"
	Ink.text(b,Vector2(106,76),"心愿 "+stars,17,Ink.Gold if rk>0 else Ink.Fog,160)
	if Guests.pinned()==k:
		Ink.pill(b,Rect2(b.size.x-104,32,88,30),"已留座",Ink.Aqua,15)
	elif rk>=3:
		Ink.pill(b,Rect2(b.size.x-88,32,72,30),"知己",Ink.Gold,15)


func _draw()->void:
	draw_rect(UI.RECT,Color("050c1ad4"))
	Ink.console_frame(self,Rect2(174,88,1092,634),0.96,Color("6bb0c2"),Color("e8b96d"))
	draw_line(Vector2(214,174),Vector2(1226,174),Color("6bb0c248"),1.5)
	draw_line(Vector2(688,200),Vector2(688,676),Color("6bb0c238"),1.5)
	Cast.item(self,Vector2(246,133),"dinner",3.4)
	Ink.text(self,Vector2(280,145),"常客簿",32,Ink.Gold,240)
	var pinned:=Guests.pinned()
	var status_txt:String="当前留座："+str(Guests.NAMES[pinned]) if not pinned.is_empty() else "当前未留座（随到随坐）"
	Ink.pill(self,Rect2(726,115,310,38),status_txt,Ink.Aqua if not pinned.is_empty() else Ink.Fog,17)
	Ink.text(self,Vector2(226,658),"每晚最多预留 1 位常客优先入席",18,Ink.Fog,430)
	# Right detail console
	Ink.text(self,Vector2(726,238),Guests.NAMES[kind],34,Ink.White,300)
	if Guests.pinned()==kind:
		Ink.pill(self,Rect2(1064,208,116,36),"已留座",Ink.Aqua,18)
	elif Guests.rank(kind)>=3:
		Ink.pill(self,Rect2(1080,208,100,36),"知己",Ink.Gold,18)
	var entry:=Guests.memory(kind)
	var n:=Guests.rank(kind)
	var sub:="初次来访" if entry.is_empty() else "来过 %d 晚  上次点了%s"%[entry.visits,Game.item_name(entry.last_dish)]
	Ink.text(self,Vector2(726,282),sub,19,Ink.Fog,470)
	draw_line(Vector2(726,304),Vector2(1210,304),Color("6bb0c248"),1.5)
	if n>=3:
		Ink.text(self,Vector2(726,366),"《"+Guests.STORIES[kind]+"》",30,Ink.Aqua,470)
		Ink.text(self,Vector2(726,422),"“给我留个老位子吧。”",23,Ink.White,470)
		Ink.text(self,Vector2(726,474),"留座时额外赠送一壶热茶",20,Ink.Gold,470)
	else:
		var wish:=Guests.request(kind)
		Ink.text(self,Vector2(726,350),"“"+wish[2]+"”",21,Ink.White,480)
		Ink.text(self,Vector2(856,422),Guests.dish(kind),29,Ink.Aqua,350)
		if wish[1]!="":
			Ink.text(self,Vector2(726,482),"需要当日采回  "+Game.item_name(wish[1]),22,Ink.Gold,470)
			Ink.text(self,Vector2(726,518),Game.item_tip(wish[1]).get_slice("。",0),18,Ink.Fog,480)
		else:
			Ink.text(self,Vector2(726,486),"今晚心愿菜品",20,Ink.Fog,470)
	var foot:="心愿进度  %d / 3"%n
	Ink.text(self,Vector2(726,658),foot,18,Ink.Fog,320)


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
