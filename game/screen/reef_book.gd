extends Control
## A route map and fitting bench. Previewing combinations is free, even
## when the ingredients are native to a planet the pilot has not seen.
signal closed
signal tides
signal berth(x:int)
signal supply(id:String)
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const L=preload("res://game/ui/ledger.gd")
const Art=preload("res://game/screen/reef_ink.gd")
const Cast=preload("res://game/art/cast.gd")
const Gun=preload("res://game/world/reef_gun.gd")
const Reef=preload("res://game/world/reef.gd")
const Kit=preload("res://game/core/outfit.gd")
const FORMS:=[["顺潮","逆潮"],["火闸","风箱"],["悬门","沉门"],["横扫","回潮"]]
const LEADS:=[
	["青藻养出柔韧的活根。","棘藻的种荚能穿透甲片。"],
	["横压的晶釉能让光束转弯。","中空鸣腔借震波推开敌群。"],
	["西棺中的潮灵能替你挡下一击。","东龛供着统领沉城弩炮的王印。"],
	["打开青锁，让它卸下沉城。","取出红核，锻造首领甲核。"]]
var rows:Array=[]
var paper:Control
var selected:=0
var layout:=Reef.EMPTY
var t:=0.
var pins:Array[Button]=[]
var confirming:=false


func _ready()->void:
	rows=Reef.manifest(Game.s)
	if rows.is_empty():return
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp:=ShaderMaterial.new()
	crisp.shader=preload("res://game/art/pixel_crisp.gdshader")
	material=crisp
	layout=Reef.loadout(Game.s)
	L.link(self,"Tides",Rect2(114,70,197,55),"cap","逐潮纪",tides.emit,"返回逐潮纪    8",Ink.Aqua)
	Ink.key(self,Rect2(1276,68,50,55),closed.emit,"返回地表    Esc",func(b):
		Ink.text(b,Vector2(0,39),"×",36,Ink.Gold if b.is_hovered() else Ink.White,46,UI.CENTER))
	for i in 4:
		var item:Dictionary=rows[i]
		var pos:Vector2=Art.PINS[i]
		var rect:=Rect2(pos-Vector2(137,80),Vector2(274,172))
		if i>1:rect=Rect2(pos-Vector2(69,70),Vector2(348,140))
		pins.append(Ink.key(self,rect,_select.bind(i),item.title+"    "+str(i+1)+"\n"+item.hint,_caption.bind(i)))
	var nest:=Reef.nest(Game.s)
	if nest.open:
		rows.append(nest)
		pins.append(Ink.key(self,Rect2(592,502,220,66),_select.bind(4),"晶翼巢   ·   5\n"+nest.hint+"\n晶翅和甲核能复刻一件错过的部件。",_side_trip))
	paper=UI.layer(self)
	for i in [3,2,0,1]:
		if not rows[i].done and rows[i].open:
			selected=i
			break
	_select(selected)
	L.appear(self,Vector2(0,9),.14)


func _process(dt:float)->void:
	if not Game.settings.motion:return
	t+=dt
	queue_redraw()


func _caption(b:Button,i:int)->void:
	var row:Dictionary=rows[i]
	var left:=-1 if i<2 else 150
	var top:=159 if i<2 else 67
	var wide:=274 if i<2 else 177
	var align:int=UI.CENTER if i<2 else HORIZONTAL_ALIGNMENT_LEFT
	var tone:Color=Reef.COLORS[i] if i==selected or b.is_hovered() else Ink.White
	Ink.text(b,Vector2(left,top),row.title,25,tone,wide,align)
	var suffix:String=row.choices[row.choice] if row.done else (FORMS[i][row.variant] if row.open else "封存")
	Ink.text(b,Vector2(left,top+31),"%d m   ·   %s"%[row.y,suffix],20,Ink.Aqua if row.done else Ink.Fog,wide,align)


func _side_trip(b:Button)->void:
	var glow:=b.is_hovered() or selected==4
	var label:="96 m  晶翼巢" if not rows[4].done else ("已复刻" if Game.s.world.atlas.has("imprint") else "晶翅已入库")
	Cast.item(b,Vector2(24,30),"crystal",2.85)
	Ink.text(b,Vector2(49,38),label,22,Ink.Gold if glow else Ink.Aqua,170)
	if glow:b.draw_line(Vector2(26,55),Vector2(182,55),Ink.Gold,2)


func _draw()->void:
	if rows.is_empty():return
	draw_rect(UI.RECT,Color("030c19d9"))
	var edge:=PackedVector2Array([Vector2(82,103),Vector2(126,48),Vector2(572,48),Vector2(593,34),Vector2(854,34),Vector2(875,48),Vector2(1317,48),Vector2(1358,96),Vector2(1358,705),Vector2(1319,760),Vector2(126,760),Vector2(82,709)])
	draw_colored_polygon(edge,Art.DEEP)
	edge.append(edge[0])
	draw_polyline(edge,Color("050f1e"),12.)
	draw_polyline(edge,Color("55848c"),2.)
	Ink.text(self,Vector2(500,112),"鲸骨湾   ·   活礁沉城",35,Ink.Gold,440,UI.CENTER)
	Ink.text(self,Vector2(995,105),Game.s.planet,23,Ink.Fog,233,UI.RIGHT)
	draw_line(Vector2(114,136),Vector2(1324,136),Color("2f5564"),2)
	Art.bay(self,t)
	Art.routes(self,rows,selected,t)
	Art.preview(self,Vector2(1085,290),layout,t)
	if not confirming:
		for i in 2:
			Ink.text(self,Vector2(853,446+68*i),["藻芯","瓷环"][i],20,Ink.Fog,60)
		draw_line(Vector2(852,543),Vector2(1315,543),Color("2f5564"),2)
	Ink.text(self,Vector2(875,186),"潮铳   ·   脉冲枪直射",21,Ink.Aqua,427,UI.CENTER)
	draw_line(Vector2(115,697),Vector2(808,697),Color("2f5564"),2)


func _travel()->void:
	var row:Dictionary=rows[selected]
	if Game.s.evening or row.done or not row.open or Reef.Ports.unlocked(Game.s)<row.port:return
	if row.port!=Game.s.world.district and not Game.move_district(row.port):return
	berth.emit(row.x)


func _cycle(socket:int)->void:
	_pick(socket,posmod(layout[socket]+2,3)-1)


func _pick(socket:int,id:int)->void:
	layout[socket]=-1 if layout[socket]==id else id
	_select(selected)


func _stamp(b:Button,socket:int,id:int)->void:
	var hot:=layout[socket]==id
	var owned:=Reef.available(Game.s,socket,id)
	var hue:Color=Art.COLORS[2*socket+id]
	if hot or b.is_hovered():
		b.draw_colored_polygon(PackedVector2Array([Vector2(0,32),Vector2(14,6),Vector2(171,6),Vector2(189,30),Vector2(171,53),Vector2(14,53)]),Color(hue,.15 if hot else .07))
	if hot:b.draw_line(Vector2(20,54),Vector2(161,54),hue,2.)
	Cast.item(b,Vector2(40,30),Art.ICONS[2*socket+id],2.8,Color.WHITE if owned else Color("758093"))
	Ink.text(b,Vector2(70,38),Reef.CHOICES[socket][id],23,hue if hot else (Ink.White if owned else Ink.Fog),88)
	if Reef.built(Game.s,socket,id):L._diamond(b,Vector2(155,30),5,hue)
	elif not owned:
		b.draw_rect(Rect2(148,29,14,10),Ink.Fog)
		b.draw_arc(Vector2(155,28),4,PI,TAU,10,Ink.Fog,2)


func _fit()->void:
	var bill:=Reef.cost(Game.s,layout)
	if bill.get("carapace",0)==1 and not confirming and Game.has(bill):
		confirming=true
		queue_redraw()
		UI.clear(paper)
		L.label(paper,"复刻  ·  "+Gun.title(layout),852,444,461,45,26,Ink.Gold)
		L.para(paper,"将消耗本星唯一的晶翅及以下材料，原来的部件可以继续使用。",Rect2(852,500,461,85),22)
		L.label(paper,Game.cost_text(bill),852,586,460,49,23,Ink.White)
		L.link(paper,"Cancel",Rect2(857,665,160,56),"","取消",_select.bind(selected),"取消    Esc")
		L.action(paper,"Confirm",Rect2(1066,656,240,74),"repair","确认复刻",_fit,"确认复刻    X")
		return
	if Reef.fit(Game,layout):_select(selected)


func _select(index:int)->void:
	selected=posmod(index,rows.size())
	confirming=false
	UI.clear(paper)
	for pin in pins:pin.queue_redraw()
	var item:Dictionary=rows[selected]
	var tone:Color=Reef.COLORS[selected] if selected<4 else Ink.Aqua
	var status:="西" if item.x<0 else "东"
	var where:="%s %d 井   ·   %d m"%[status,absi(item.x),item.y]
	var heading:String=item.title
	var detail:String=item.hint
	var locked:bool=item.port>Reef.Ports.unlocked(Game.s)
	var action:="前往井口"
	if locked:action="待修船"
	elif item.done:action="已带回"
	elif not item.open:action="未解封"
	elif Game.s.evening:action="待天明"
	if locked:detail="完成两次船体维修后，可前往鲸骨湾。"
	elif not item.open:
		detail="完成上方任一栖地，带着材料开门。" if selected==2 else "先在沉城救出潮灵或取走王印。"
	var note:="两翼任选一处，双翼齐备可免找配重"
	if locked:note="修好两段船体，开放鲸骨湾"
	elif item.done and selected==4:note="晶翅已用" if Game.s.world.atlas.has("imprint") else "晶翅可复刻已探索栖地的另一种部件"
	elif item.done:note=LEADS[selected][item.choice]
	elif not item.open:note=detail
	elif selected==4:note="击散晶翼蝠群，取晶翅复刻另一种部件"
	elif Game.attr("rope")<=item.y:note="需四级绳　·　工坊"
	elif Kit.depth_limit(Game.s)<=item.y:note="需%d阶破层钻　·　防护台"%(6 if item.y<132 else 7)
	elif selected==2:note="两座门已接通" if item.kelp>=0 and item.kiln>=0 else "沿另一条街寻找配重"
	elif selected==3:note="接住潮灵的护泡" if item.city==0 else "依次敲响城钟，唤醒弩炮"
	else:note="   ·   ".join(item.choices)
	L.label(paper,heading,138,484,210,55,29,tone)
	L.label(paper,where,138,533,240,46,22,Ink.White)
	var tip:="前往井口后，自行下潜    Enter\n"+detail
	L.action(paper,"Moor",Rect2(127,599,240,72),"compass",action,_travel,tip,not locked and not item.done and item.open and not Game.s.evening)
	var needed:="rope" if Game.attr("rope")<=item.y else "bit"
	var active:bool=not locked and not item.done and item.open and (Game.attr("rope")<=item.y or Kit.depth_limit(Game.s)<=item.y)
	if active:
		L.link(paper,"Supply",Rect2(128,700,665,50),"repair",note,supply.emit.bind(needed),"查看升级材料    T",Ink.Gold,21)
	else:
		L.label(paper,note,138,700,654,49,21,Ink.Fog)
	for socket in 2:
		for choice in 2:
			var effect:String=LEADS[socket][choice]
			var source:String=rows[socket].title+"   ·   "+Reef.CHOICES[socket][choice]
			if not Reef.available(Game.s,socket,choice):
				effect+="\n取得对应收获后可制作。" if not rows[socket].done else ("\n本星已复刻过，可换星再寻。" if Game.s.world.atlas.has("imprint") else "\n探索东 80 井的晶翼巢可复刻。")
			elif Reef.reverse(Game.s,socket,choice):effect+="\n复刻会消耗本星唯一的晶翅与一枚甲核。"
			Ink.key(paper,Rect2(922+192*choice,407+68*socket,190,60),_pick.bind(socket,choice),source+"\n"+effect,_stamp.bind(socket,choice))
	var nameplate:=Gun.title(layout)
	var shown:=Reef.loadout(Game.s)
	L.label(paper,nameplate,859,550,235,49,27,Ink.Gold)
	L.para(paper,Gun.detail(layout),Rect2(859,598,445,60),21,Ink.White)
	var bill:=Reef.cost(Game.s,layout)
	var missing:=""
	for i in 2:
		if not Reef.available(Game.s,i,layout[i]):missing=rows[i].title
	var same:=shown==layout
	var fee:=Game.cost_text(bill) if not bill.is_empty() else "免费换装"
	if not missing.is_empty():fee="来源   "+missing
	elif bill.get("carapace",0)>1:fee="晶翅仅够一件"
	elif same:fee="当前搭配"
	elif not Game.has(bill):fee="还缺 "+Game.cost_text(bill,true)
	var caption:="装配" if bill.is_empty() else "制作并装配"
	if bill.has("carapace") and Game.has(bill):
		caption="查看复刻"
		if bill.carapace==1:fee="消耗晶翅与甲核"
	if layout==Reef.EMPTY:caption="卸下"
	if not missing.is_empty():caption="仅预览"
	L.label(paper,fee,856,671,214,58,20,Ink.Fog)
	if same:
		L.label(paper,"使用中" if shown!=Reef.EMPTY else "未装配",1075,671,230,58,24,Ink.Aqua,UI.RIGHT)
	else:
		L.action(paper,"Fit",Rect2(1075,658,243,75),"pulse",caption,_fit,
			"确认装配    X\n已装配   "+Gun.title(shown)+"\n制作后随船保留，换装不耗材料。",missing.is_empty() and Game.has(bill) and bill.get("carapace",0)<=1)
	queue_redraw()


func _unhandled_input(e:InputEvent)->void:
	if not e is InputEventKey or not e.pressed or e.echo:return
	get_viewport().set_input_as_handled()
	if confirming:
		if e.keycode==KEY_X:_fit()
		elif e.keycode in [KEY_ESCAPE,KEY_R]:_select(selected)
		return
	match e.keycode:
		KEY_5:
			if rows.size()==5:_select(4)
		KEY_ESCAPE,KEY_7:closed.emit()
		KEY_8:tides.emit()
		KEY_1,KEY_2,KEY_3,KEY_4:_select(e.keycode-KEY_1)
		KEY_UP,KEY_W,KEY_LEFT:_select(selected-1)
		KEY_DOWN,KEY_S,KEY_RIGHT:_select(selected+1)
		KEY_Q:_cycle(0)
		KEY_E:_cycle(1)
		KEY_X:_fit()
		KEY_R:
			layout=Reef.loadout(Game.s)
			_select(selected)
		KEY_T:
			if paper.has_node("Supply"):supply.emit("rope" if Game.attr("rope")<=rows[selected].y else "bit")
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:_travel()
