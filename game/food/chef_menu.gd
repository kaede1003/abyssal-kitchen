extends Control
## One handwritten guest request on the right and the ship's private menu
## on the left. The same surface becomes a recipe album after service.
signal closed
const Shift=preload("res://game/food/shift.gd")
const Chef=Shift.Chef
const Art=preload("res://game/food/counter.gd")
const Cast=preload("res://game/art/cast.gd")
const Artwork=preload("res://game/field/artwork.gd")
const Marks=preload("res://game/food/marks.gd")
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const DARK:=Color("15313b")
const BRASS:=Color("d8a05e")
const PARCHMENT:=Color("fff4de")
const MUTED:=Color("a9c9c4")
var shift:Shift
var index:=0
var page:Control
var rows:Array=[]
var options:Array[String]=[]
var cursor:=0
var order:Dictionary
var sample:=""
var issue:=""
var clock:=0.0


static func tag(host:Control,current:Shift,open:Callable)->void:
	if not Chef.available(Game.s):return
	var d:Dictionary=current.d
	var id:String=d.report.get("course","") if d.stage=="report" else d.get("private_order",{}).get("id","")
	var j:=Chef.IDS.find(id)
	var head:="私房菜"
	var line:="访客心愿" if d.stage=="prep" else "随行餐"
	var tip:="深井私房菜    K  或  ↑\n预留一席，收款后记入本星菜册。"
	if j>=0:
		line=Chef.title(Game.s,j)
		if d.stage=="prep":
			head="已留席"
			tip="开张后优先接待    K\n改选其他招牌菜会取消这次留席。"
		else:
			head="新菜录入"
			tip="含私房菜金  +%d 星币\n选择一种随行餐    K"%d.report.course_surcharge
	var key:=Ink.key(host,Rect2(946,83,210,68),open,tip,func(b):
		b.draw_style_box(UI.box(Color("173842f6"),Ink.Gold if b.is_hovered() else Color("729998"),13,2),Rect2(0,2,210,62))
		Cast.item(b,Vector2(34,33),Chef.RECIPES[j] if j>=0 else "dinner",3.55)
		Ink.text(b,Vector2(67,27),head,18,Ink.Gold,133)
		Ink.text(b,Vector2(67,52),line,20,Ink.White,136))
	key.name="ChefMenu"
	key.mark=d.report.has("course")


func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	rows=Chef.entries(Game.s)
	page=UI.layer(self)
	var focus:String=shift.d.get("private_order",{}).get("id",Chef.album(Game.s).get("active",""))
	if shift.d.stage=="prep" and not shift.d.has("private_order"):
		for j in rows.size():
			var choices:=Chef.samples(Game.s,j)
			if Chef.issue(shift,j,choices[0] if choices else "").is_empty():
				focus=Chef.IDS[j]
				break
	_turn(maxi(0,Chef.IDS.find(focus)))


func _turn(n:int)->void:
	index=posmod(n,rows.size())
	options=Chef.samples(Game.s,index)
	cursor=maxi(0,options.find(shift.d.get("private_order",{}).get("sample","")))
	_update()


func _switch(direction:int)->void:
	if options.size()<2 or rows[index].done:return
	cursor=posmod(cursor+direction,options.size())
	_update()


func _update()->void:
	UI.clear(page)
	order=rows[index]
	sample=options[cursor] if options else ""
	issue=Chef.issue(shift,index,sample)
	if shift.d.has("bento"):issue="首席已留给夜航船饭"
	for j in rows.size():
		var r:Dictionary=rows[j]
		var button:=Ink.key(page,Rect2(221,216+73*j,435,69),_turn.bind(j),r.hint+"    "+str(j+1),_option.bind(j))
		button.name="Course_"+r.id
	Ink.key(page,Rect2(1180,113,60,58),closed.emit,"收起    Esc",func(b):
		Ink.text(b,Vector2(3,39),"×",37,Ink.Gold if b.is_hovered() else Ink.Fog,52,UI.CENTER,false))
	var active:bool=Chef.album(Game.s).get("active","")==order.id
	var booked:bool=shift.d.get("private_order",{}).get("id")==order.id
	var action:=""
	var detail:=""
	if order.done:
		action="收起随行餐" if active else "携带随行餐"
		detail="仅在本颗星球生效，一次携带一种。   Enter"
	elif shift.d.stage=="prep":
		action="取消留席" if booked else "为客人留席" if issue.is_empty() else ""
		detail="备菜时随时可以取消，不扣食材。   Enter"
	if not action.is_empty():
		Ink.main(page,Rect2(810,566,331,73),order.dish,action,_choose,detail).name="SetCourse"
	if order.done:
		Marks.stamp(page,"随行中" if active else "已收录",Rect2(525,140,115,39))
	elif options.size()>1 and shift.d.stage=="prep":
		for dir in [-1,1]:
			Ink.key(page,Rect2(769 if dir<0 else 1120,387,56,54),_switch.bind(dir),"选择野味    ← / →",func(b):
				Ink.text(b,Vector2(0,34),"‹" if dir<0 else "›",38,Ink.Gold if b.is_hovered() else Ink.Aqua,55,UI.CENTER,false))
	queue_redraw()


func _choose()->void:
	var ok:=false
	if order.done:
		ok=Chef.equip(Game,"" if Chef.album(Game.s).get("active")==order.id else order.id)
	elif shift.d.stage=="prep":
		var cancel:bool=shift.d.get("private_order",{}).get("id")==order.id
		ok=shift.reserve_course("" if cancel else order.id,sample)
	if ok:
		Sound.fx("select")
		closed.emit()
	else:Sound.fx("deny")


func key_pressed(code:Key)->void:
	match code:
		KEY_K,KEY_ESCAPE,KEY_BACKSPACE:closed.emit()
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:_choose()
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:_turn(code-KEY_1)
		KEY_UP,KEY_W:_turn(index-1)
		KEY_DOWN,KEY_S:_turn(index+1)
		KEY_LEFT,KEY_A:_switch(-1)
		KEY_RIGHT,KEY_D:_switch(1)


func _option(b:Button,j:int)->void:
	var row:Dictionary=rows[j]
	var chosen:=index==j
	if chosen or b.is_hovered():
		b.draw_colored_polygon(PackedVector2Array([Vector2(0,7),Vector2(431,2),Vector2(416,34),Vector2(431,65),Vector2(0,63)]),Color("e4c495") if chosen else Color("efdbb8"))
		if chosen:Art.tile(b,0,7,5,56,Art.OXIDE)
	Cast.item(b,Vector2(43,34),row.dish,4.3)
	Ink.text(b,Vector2(94,43),row.title,25,Art.OXIDE if chosen else Art.PRINT,189,HORIZONTAL_ALIGNMENT_LEFT,false)
	var status:=str(row.depth)+" m"
	if row.done:status="随行" if Chef.album(Game.s).get("active")==row.id else "已收录"
	elif shift.d.stage=="prep" and shift.d.get("private_order",{}).get("id")==row.id:status="已留席"
	Ink.text(b,Vector2(282,42),status,20,Art.LEAF if row.done else Art.BROWN,107,UI.RIGHT,false)
	if j<5:Art.dashed(b,8,70,410)


func _label(y:int,text:String,color:Color,px:=22)->void:
	var font:=px
	while UI.FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font).x>472 and font>16:font-=1
	Ink.text(self,Vector2(740,y),text,font,color,472,UI.CENTER,false)


func _origin()->String:
	if index not in [1,2,4]:return order.where
	var chart:=Game.local_chart()
	var k:=[1,2,4].find(index)
	var bed:Vector2i=chart.beds[k] if not chart.is_empty() else _fixed_bed(k)
	return "%s %d 格   ·   地下 %d 米"%["东" if bed.x>=0 else "西",absi(bed.x),bed.y]


func _fixed_bed(k:int)->Vector2i:
	return preload("res://game/world/planet_routes.gd").FIXED_BEDS[k]


func _draw()->void:
	draw_rect(UI.RECT,Color("060b18cf"))
	Art.rounded(self,Rect2(174,97,1092,622),Color("070b1aa8"),22)
	Art.rounded(self,Rect2(174,89,1092,619),Art.WOOD,20)
	Art.rounded(self,Rect2(178,93,1084,605),BRASS,18)
	Art.rounded(self,Rect2(181,96,1078,599),DARK,17)
	Art.paper(self,Rect2(196,112,487,566),418)
	Art.tile(self,214,117,6,546,Color("e7ac7a"))
	Art.tile(self,226,117,2,546,Color("e7ac7a"))
	Ink.text(self,Vector2(257,172),"深井私房菜",34,Art.LEAF,265,HORIZONTAL_ALIGNMENT_LEFT,false)
	Art.dashed(self,233,198,418)
	for coord in [Vector2(701,118),Vector2(701,670),Vector2(1236,670)]:
		draw_circle(coord,6,BRASS)
		draw_circle(coord+Vector2(0,-1),3,Art.BRIGHT)
	Art.glow(self,Vector2(809,249),Vector2(125,116),Color("53837478"))
	Cast.guest(self,Vector2(810,277),clock,order.guest,1,"idle",4.1)
	Ink.text(self,Vector2(903,184),Shift.GUESTS[order.guest][0],21,Ink.Aqua,259,HORIZONTAL_ALIGNMENT_LEFT,false)
	Ink.text(self,Vector2(900,237),order.title,32,Ink.Gold,299,HORIZONTAL_ALIGNMENT_LEFT,false)
	Ink.text(self,Vector2(903,277),Game.item_name(order.dish)+"  ·  +%d 星币"%Chef.EXTRA[index],20,MUTED,327,HORIZONTAL_ALIGNMENT_LEFT,false)
	_label(336,"「"+(Chef.ANSWERS[index] if order.done else Chef.REQUESTS[index])+"」",PARCHMENT,24)
	Art.dashed(self,754,366,444)
	if order.done:
		_label(428,"随行餐",Ink.Gold,24)
		_label(486,order.bonus,Ink.Aqua,25)
	else:
		if not sample.is_empty() and shift.d.stage=="prep":
			var icon:=Artwork.texture(sample)
			draw_texture_rect(icon,Rect2(830,386,57,57),false)
			Ink.text(self,Vector2(901,421),Game.item_name(sample),23,Ink.Aqua,216,HORIZONTAL_ALIGNMENT_LEFT,false)
			_label(467,"另加一份月白蚌" if index==5 else "当日采收",MUTED,19)
		else:
			_label(426,order.where,Ink.Aqua,21)
			if index in [1,2,4]:_label(467,_origin(),MUTED,20)
		_label(531,"随行餐  ·  "+order.bonus,PARCHMENT,21)
		if shift.d.stage=="report":_label(614,"下次营业可留席",MUTED)
		elif not issue.is_empty():_label(614,issue,Art.BRIGHT,23)


func _process(dt:float)->void:
	if Game.settings.motion:
		clock+=dt
		queue_redraw()
