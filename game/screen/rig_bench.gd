extends Control
## A permanent fitting and an optional charge share the same selector.
## The bill and both resulting values stay visible before the player pays.
signal closed
const Rig=preload("res://game/core/rig.gd")
const Core=preload("res://game/core/crosscut.gd")
const Ink=preload("res://game/ui/breeze.gd")
const L=preload("res://game/ui/ledger.gd")
const UI=preload("res://game/ui/ui.gd")
const Dial=preload("res://game/ui/instruments.gd")
const STATS:=["横向钻速","绳索延长","百米以下额外耗氧"]
const STAGES:=["未安装","Ⅰ","Ⅱ"]
const TINT:=[Ink.Gold,Ink.Aqua,Color("3c5e8a")]
var selected:=0
var panel:Control
var hub:Control
var clock:=0.


func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	L.shade(self,1190,1220,.72)
	hub=UI.layer(self)
	hub.draw.connect(_draw_hub)
	panel=UI.layer(self)
	Dial.key(self,"close",Rect2(1320,29,70,72),closed.emit,"返回    Esc","","plain",1.35)
	_refresh()


func key_pressed(code:Key)->void:
	if code>=KEY_1 and code<=KEY_3:_pick(code-KEY_1)
	elif code in [KEY_DOWN,KEY_RIGHT]:_pick(posmod(selected+1,3))
	elif code in [KEY_UP,KEY_LEFT]:_pick(posmod(selected-1,3))
	elif code in [KEY_ENTER,KEY_KP_ENTER]:_pay(false)
	elif code==KEY_X:_pay(true)
	elif code in [KEY_TAB,KEY_G]:closed.emit()


func _pick(i:int)->void:
	if selected==i:return
	selected=i
	_refresh()


func _pay(boost:bool)->void:
	var ok:=Rig.boost(Game,selected) if boost else Rig.build(Game,selected)
	if not ok:
		Sound.fx("deny")
		return
	_refresh()


func _stat(i:int,level:int)->String:
	match i:
		0:return "+%d%%"%Rig.CUT[level]
		1:return "+%d m"%Rig.LENGTH[level]
		_:return "−%d%%"%Rig.SAVING[level]


func _route_tip(i:int,level:=-1)->String:
	var bonus:=Rig.route_bonus(Game.s,i,level)
	if bonus==0:return ""
	match i:
		0:return "\n离井至少 %d 米，横采矿床钻速 +%d%%"%[Rig.FLANK,bonus]
		1:return "\n顺风滑行速度 +%d%%"%bonus
		_:return "\n顺风滑行耗氧 −%d%%"%bonus


func _refresh()->void:
	UI.clear(panel)
	var s:=Game.s
	var level:=Rig.rank(s,selected)
	var charge:=Rig.power(s)
	var tint:Color=TINT[selected]
	Ink.backplate(panel,Rect2(46,24,1348,86),.94,false)
	Ink.backplate(panel,Rect2(46,126,446,646),.95)
	Ink.backplate(panel,Rect2(860,126,534,646),.95)
	UI.icon(panel,Rig.ICONS[selected],Vector2(678,364),13.)
	L.label(panel,"深井改装",78,29,363,70,35,Ink.Gold)
	for i in 4:
		var key:String=["chip","relic","crystal","credits"][i]
		var icon:=UI.icon(panel,"coin" if key=="credits" else key,Vector2(739+145*i,64),3.1)
		UI.tip(icon,Game.item_name(key))
		L.label(panel,str(Game.count(key)),770+145*i,41,103,46,23,Ink.Gold)
	for i in 3:
		var title:=str(Rig.NAMES[i])+"    "+str(i+1)
		var row:=Ink.key(panel,Rect2(68,166+154*i,402,126),_pick.bind(i),title+_route_tip(i),_branch.bind(i))
		row.name="Part%d"%i
	L.link(panel,"Back",Rect2(68,684,305,68),"","‹  装备强化",closed.emit,"返回    Esc",Ink.Fog,23)
	L.label(panel,Rig.NAMES[selected],889,145,470,62,34,tint)
	L.label(panel,STATS[selected],891,225,285,47,23,Ink.Fog)
	L.label(panel,_stat(selected,level) if level>0 else "未安装",1178,225,180,47,24,Ink.White,UI.RIGHT)
	var bill:=Rig.cost(s,selected)
	if not bill.is_empty():
		var can:=Rig.ready(s,selected)
		var label:="永久改装" if can else "需到达 %d m"%Rig.LIMIT[level]
		var hint:="永久改装    Enter" if can else label
		if not can and level==0 and Rig.gulf(s):
			label="抵达 %d m 或 %d m+ 岩芯"%[Rig.LIMIT[0],Rig.CORE_DEPTH]
			hint=label+"\n在 %d 米深处离井 %d 米横钻，带回岩芯也可安装。"%[Rig.CORE_DEPTH,Core.span(Rig.CORE_DEPTH/Core.WIDTH)]
		L.label(panel,label,891,287,292,46,21,Ink.Fog if can else Ink.Pink)
		L.label(panel,_stat(selected,level+1),1190,287,168,46,25,tint,UI.RIGHT)
		_bill(bill,386)
		L.action(panel,"Build",Rect2(1124,350,234,72),Rig.ICONS[selected],"强化" if level else "安装",_pay.bind(false),hint+_route_tip(selected,level+1),can and Game.has(bill))
	else:
		L.label(panel,"改装已完成",891,287,465,46,23,Ink.Aqua)
	L.rule(panel,891,458,467)
	L.label(panel,"单次过载",891,485,265,53,26,Ink.Gold)
	L.label(panel,_stat(charge if charge>=0 else selected,3),1166,485,192,53,26,Ink.Gold,UI.RIGHT)
	if charge>=0:
		L.label(panel,"已过载",891,553,169,54,21,Ink.Aqua)
		L.label(panel,Rig.NAMES[charge],1060,553,298,54,23,Ink.Aqua,UI.RIGHT)
	else:
		_bill(Rig.BOOST,585)
		L.action(panel,"Boost",Rect2(1124,549,234,72),"crystal","过载",_pay.bind(true),"单次过载    X"+_route_tip(selected,3),level>0 and Game.has(Rig.BOOST))
	var note:="先安装改装件。" if charge<0 and level==0 else "下次下井可过载一件，替代原加成。"
	L.para(panel,note,Rect2(891,631,467,87),20,Ink.Fog)
	hub.queue_redraw()


func _bill(cost:Dictionary,cy:int)->void:
	for j in cost.size():
		var id:String=cost.keys()[j]
		var x:=906+j*71
		var icon:=UI.icon(panel,"coin" if id=="credits" else id,Vector2(x,cy),2.48)
		UI.tip(icon,Game.item_name(id))
		L.label(panel,str(cost[id]),x+19,cy-24,48,48,21,Ink.White if Game.count(id)>=cost[id] else Ink.Pink)


func _branch(b:Button,i:int)->void:
	var chosen:=selected==i
	var hot:=b.is_hovered()
	var tint:Color=TINT[i]
	var s:=Game.s
	var lv:=Rig.rank(s,i)
	var tone:=tint if chosen or hot else Ink.White
	var card:=Rect2(2,2,b.size.x-4,b.size.y-4)
	var bg:=Color("fff6e3fa") if chosen else (Color("f5e8cbf2") if hot else Color("eddcb9e8"))
	var rim:=tint if chosen else (Color("9a6f3dcc") if hot else Color("7d583066"))
	var st:=UI.box(bg,rim,11,2 if chosen else 1)
	st.anti_aliasing=true
	st.corner_detail=6
	b.draw_style_box(st,card)
	if chosen:
		b.draw_rect(Rect2(4,12,4,b.size.y-24),tint)
		L._glow(b,Vector2(50,63),48,Color(tint,.18))
	UI.Cast.item(b,Vector2(52,63),Rig.ICONS[i],4.8 if chosen else 4.2)
	Ink.text(b,Vector2(104,54),Rig.NAMES[i],24,tone,234)
	Ink.text(b,Vector2(104,88),STATS[i],18,Ink.Fog,230)
	for n in 2:
		L._diamond(b,Vector2(347+20*n,46),7,tint if lv>n else Color("cbb48a"))
	if Rig.power(s)==i:UI.Cast.item(b,Vector2(358,82),"crystal",2.5)


func _process(delta:float)->void:
	if Game.settings.motion:
		clock+=delta
		hub.queue_redraw()


func _draw_hub()->void:
	var c:=Vector2(678,379)
	var tint:Color=TINT[selected]
	L._glow(hub,c,260,Color("1a110977"))
	hub.draw_circle(c,151,Color("f4e6c7f2"),true,-1,true)
	hub.draw_arc(c,155,0,TAU,160,Color("7d5830dd"),2.2,true)
	for j in 60:
		var axis:=Vector2.from_angle(TAU*j/60.)
		hub.draw_line(c+axis*161,c+axis*(173 if j%5==0 else 165),Color(tint,.72 if j%5==0 else .38),2,true)
	for j in 3:
		var a:=clock*.32+j*TAU/3.
		hub.draw_arc(c,144,a,a+.84,36,Color(tint,.78),3,true)
		L._diamond(hub,c+Vector2.from_angle(a+.84)*144,4,tint)
	Ink.text(hub,c+Vector2(-110,96),STAGES[Rig.rank(Game.s,selected)],22,tint,220,UI.CENTER)
