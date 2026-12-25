extends Control
## Two physical wheels share the diver's vest. Callbacks never store a price
## or inventory snapshot; the crew pays only in the authoritative transaction.
signal closed
const Parts=preload("res://game/core/field_builds.gd")
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const L=preload("res://game/ui/ledger.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Cast=preload("res://game/art/cast.gd")
const ORIGIN:=Vector2(448,408)
const SOCKETS:=[Vector2(230,258),Vector2(175,406),Vector2(230,554),
	Vector2(666,258),Vector2(721,406),Vector2(666,554)]
const BADGE:=["bell","drill","shuttle","gyro","armor","igniter"]
const COPPER:=Color("9b4f26")
const BRASS:=Color("9a520d")
const METAL:=Color("8d6d48")
const DIM:=Color("61482f")
const DARK:=Color("2b1b0e")
const CRISP=preload("res://game/art/pixel_crisp.gdshader")
var selected:=0
var clock:=0.0
var panel:Control
var figure:Control
var sparks:=0.0
var buttons:Array[Button]=[]
var _wait:=0.0


const RELIC_INK:=[Color("1b6a64"),Color("9a520d"),Color("68428c"),Color("2a5682"),Color("2b6b3e"),Color("a43c24")]

static func _ink(c:Color)->Color:
	var idx:=Parts.COLORS.find(c)
	if idx>=0 and idx<RELIC_INK.size():return RELIC_INK[idx]
	return c.darkened(0.45) if c.get_luminance()>0.32 else c


func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	figure=UI.layer(self)
	figure.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var mat:=ShaderMaterial.new()
	mat.shader=CRISP
	figure.material=mat
	figure.draw.connect(_draw_chef)
	panel=UI.layer(self)
	var current:=Parts.selected(Game.s,"primary")
	selected=maxi(0,Parts.IDS.find(current))
	for i in SOCKETS.size():
		var spot:Vector2=SOCKETS[i]
		var tip:String="%s    %d\n%s"%[Parts.NAMES[i],i+1,Parts.ACTIONS[i]]
		var key:=Ink.key(self,Rect2(spot-Vector2(66,59),Vector2(132,135)),_select.bind(i),tip,_socket.bind(i))
		key.name="Part_"+Parts.IDS[i]
		buttons.append(key)
	Dial.key(self,"close",Rect2(1317,42,68,67),closed.emit,"合上工坊    Esc","","plain",1.2)
	_refresh()


func _select(i:int)->void:
	if i==selected:return
	selected=i
	_refresh()


func _reveal_clue()->void:
	if not Parts.reveal_clue(Game,Parts.IDS[selected]):
		Sound.fx("deny")
		return
	_refresh()


func _commit()->void:
	if _wait>0:return
	var id:String=Parts.IDS[selected]
	var owned:=Parts.known(Game.s,id)
	var ok:=Parts.equip(Game,id) if owned else Parts.make(Game,id)
	if not ok:
		Sound.fx("deny")
		return
	if owned:Sound.fx("servo")
	sparks=.5 if Game.settings.motion else 0.0
	_wait=.28
	_refresh()


func _refresh()->void:
	UI.clear(panel)
	var id:String=Parts.IDS[selected]
	var have:=Parts.known(Game.s,id)
	var ready:=Parts.unlocked(Game.s,id)
	var on:=Parts.selected(Game.s,Parts.slot(id))==id
	var is_main:=selected<3
	var kind:="主件" if is_main else "辅件"
	var status:="已装配" if on else ("已入库" if have else ("图纸齐备" if ready else "未解锁"))
	var st_col:=Color("16695e") if on else (Color("8a5318") if (have or ready) else Color("785e42"))
	L.label(panel,Parts.NAMES[selected],998,166,314,52,34,Ink.White)
	var role_badge:=Panel.new()
	role_badge.add_theme_stylebox_override("panel",UI.box(Color("f3e2be") if is_main else Color("e0ede5"),Color("b48342") if is_main else Color("568d83"),6,1))
	UI.place(panel,role_badge,Rect2(1000,224,64,28))
	L.label(panel,kind,1000,224,64,28,16,Color("8c4d14") if is_main else Color("1c5d54"),UI.CENTER)
	L.label(panel,status,1076,220,236,36,19,st_col)
	L.para(panel,Parts.ACTIONS[selected],Rect2(902,284,443,86),23,Ink.White)
	L.rule(panel,902,373,440)
	var revealed:=Parts.clue_revealed(Game.s,id)
	if have:
		var other:=Parts.selected(Game.s,"aux" if selected<3 else "primary")
		L.label(panel,"搭配效果",901,394,425,47,23,BRASS)
		if other.is_empty():
			var pitch:="装入辅件，让主件多一种效果。" if selected<3 else "选择一件主件来触发此效果。"
			L.para(panel,pitch,Rect2(902,465,422,120),22,Ink.Fog)
		else:
			var n:=Parts.IDS.find(other)
			UI.icon(panel,BADGE[n],Vector2(925,468),3.3)
			L.label(panel,Parts.NAMES[n],961,444,356,47,23,_ink(Parts.COLORS[n]))
			L.para(panel,Parts.ACTIONS[n],Rect2(902,507,433,125),21,Ink.Fog)
	else:
		L.label(panel,"制作材料" if ready else "图纸线索",902,384,410,44,23,BRASS)
		if not ready:
			if revealed:
				L.para(panel,Parts.NEEDS[selected],Rect2(902,431,437,79),22,Ink.White)
			else:
				L.label(panel,"???",902,434,124,48,28,DIM)
				var c_bill:=Parts.clue_cost(id)
				var c_can:=Game.has(c_bill)
				L.link(panel,"RevealClue",Rect2(1036,432,298,50),"coin","解锁线索  ×%d"%int(c_bill.get("credits",0)),_reveal_clue,"消耗星币查看图纸线索",BRASS,20,c_can)
		var charge:Dictionary=Parts.COSTS[selected]
		var k:=0
		for item in charge:
			var y:float=(453 if ready else 529)+53*(k/2)
			var x:float=903+226*(k%2)
			var enough:bool=Game.count(item)>=charge[item]
			var icon:=UI.icon(panel,item,Vector2(x+18,y+19),2.94)
			UI.tip(icon,Game.item_name(item)+"  库存 "+str(Game.count(item)))
			var text:String=("星币" if item=="credits" else Game.item_name(item))+" ×"+str(charge[item])
			L.label(panel,text,x+47,y-4,174,46,20,Ink.Fog if enough else Ink.Pink)
			k+=1
	var can:=bool(have or (ready and Game.has(Parts.COSTS[selected])))
	var action:="卸下" if on else ("装配" if have else ("制作并装配" if can else ("材料不足" if ready else "等待图纸")))
	var help:=action+"    Enter\n同一位置的旧件会回到仓库。"
	if not can:help="还缺 "+Game.cost_text(Parts.COSTS[selected],true) if ready else (Parts.NEEDS[selected] if revealed else "???")
	L.action(panel,"Forge",Rect2(1020,644,302,75),BADGE[selected],action,_commit,help,can)
	for b in buttons:b.queue_redraw()
	figure.queue_redraw()
	queue_redraw()



func _process(dt:float)->void:
	_wait=maxf(0.0,_wait-dt)
	if Game.settings.motion:
		clock+=dt
		sparks=maxf(0.0,sparks-dt)
		figure.queue_redraw()
		queue_redraw()


func _unhandled_input(e:InputEvent)->void:
	if not e is InputEventKey or not e.pressed or e.echo:return
	get_viewport().set_input_as_handled()
	match e.keycode:
		KEY_ESCAPE,KEY_Z:closed.emit()
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:_select(e.keycode-KEY_1)
		KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D:_select((selected+3)%6)
		KEY_UP,KEY_W:_select(selected/3*3+posmod(selected-1,3))
		KEY_DOWN,KEY_S:_select(selected/3*3+posmod(selected+1,3))
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:_commit()


func _socket(b:Button,i:int)->void:
	var id:String=Parts.IDS[i]
	var on:=Parts.selected(Game.s,Parts.slot(id))==id
	var ready:=Parts.unlocked(Game.s,id)
	var hot:=selected==i or b.is_hovered()
	var p:=Vector2(66,50)
	var color:Color=_ink(Parts.COLORS[i]) if ready else DIM
	if on or hot:L._glow(b,p,58,Color(color,.18))
	b.draw_circle(p,42,Color("d8c094"),true,-1,true)
	b.draw_circle(p,39,BRASS if hot else (color if on else METAL),false,2.4,true)
	b.draw_circle(p,34,Color("fff6e3") if hot else Color("f6e8c8"),true,-1,true)
	Cast.item(b,p,BADGE[i],4.65 if hot else 4.05,Color.WHITE if ready else Color("a69378"))
	if not ready:
		var lock:=p+Vector2(28,26)
		b.draw_circle(lock,12,Color("f7ecd4"),true,-1,true)
		b.draw_arc(lock-Vector2(0,3),4,PI,TAU,10,BRASS,2,true)
		b.draw_rect(Rect2(lock-Vector2(6,3),Vector2(12,9)),BRASS)
		b.draw_circle(lock+Vector2(0,1),1.5,Color("fff6e3"))
	if on:
		b.draw_circle(p+Vector2(29,-26),10,color,true,-1,true)
		b.draw_polyline(PackedVector2Array([p+Vector2(24,-26),p+Vector2(28,-22),p+Vector2(34,-30)]),Ink.Ivory,2.5,true)
	Ink.text(b,Vector2(0,119),Parts.NAMES[i],22,BRASS if hot else (color if on else Ink.Fog),132,UI.CENTER)


func _draw_chef()->void:
	Cast.chef(figure,ORIGIN+Vector2(-15,71),clock,1,"idle","drill",6.9)
	var gear:=Parts.selected(Game.s,"primary")
	if not gear.is_empty():
		var pin:=ORIGIN+Vector2(-84,-71+sin(clock*2.6)*4)
		var idx:=Parts.IDS.find(gear)
		figure.draw_circle(pin,20,Color("faf1dc"),true,-1,true)
		figure.draw_circle(pin,18,_ink(Parts.COLORS[idx]),false,2.2,true)
		Cast.item(figure,pin,BADGE[idx],2.4)
	Cast.item(figure,Vector2(939,213),BADGE[selected],6.5)


func _dial()->void:
	var tint:Color=_ink(Parts.COLORS[selected])
	var center:=ORIGIN
	L._glow(self,center,260,Color(tint,.11))
	for i in 2:
		var dir:=1 if i else -1
		var rot:=PI if i==0 else 0.0
		var gear:=Parts.selected(Game.s,"primary" if i==0 else "aux")
		var light:Color=_ink(Parts.COLORS[Parts.IDS.find(gear)]) if gear else METAL
		draw_arc(center,255,rot-.67,rot+.67,40,Color("d8c196"),14,true)
		draw_arc(center,255,rot-.67,rot+.67,40,Color(light,.65),3,true)
		for j in 3:
			var socket:=3*i+j
			var hot:bool=gear==Parts.IDS[socket]
			var line:Color=light if hot else Color("b49a74")
			var aim:Vector2=center.direction_to(SOCKETS[socket])
			var link:=PackedVector2Array([SOCKETS[socket],center+aim*185,center+Vector2(dir*140,(j-1)*48)])
			draw_polyline(link,Color("c7ae82"),8,true)
			draw_polyline(link,line,3,true)
			if hot:
				var u:=fposmod(clock*1.4,1.0)
				var sample:=link[0].lerp(link[1],u*2) if u<.5 else link[1].lerp(link[2],u*2-1)
				L._diamond(self,sample,4,BRASS)
	draw_circle(center,149,Color("e7d5af"),true,-1,true)
	draw_circle(center,143,COPPER,false,3,true)
	draw_circle(center,138,Color("9a794f"),false,2,true)
	draw_circle(center,126,Color("f7ecd4"),true,-1,true)
	for i in 60:
		var a:=TAU*i/60
		var v:=Vector2.from_angle(a)
		draw_line(center+v*127,center+v*(138 if i%5==0 else 132),BRASS if i%5==0 else METAL,2,true)
	for i in 4:
		var start:=PI*.5*i+.06+sin(clock*.45)*.13
		draw_arc(center,153,start,start+1.45,32,Color(BRASS,.72),1.7,true)
		draw_arc(center,120,start+.08,start+.88,22,Color(tint,.55),2,true)
	draw_rect(Rect2(center+Vector2(-68,71),Vector2(137,6)),Color("8d6d48"))
	for i in 3:
		var p:=center+Vector2(-26+i*22,92)
		draw_rect(Rect2(p,Vector2(14,6)),tint)
		L._glow(self,p+Vector2(7,3),11,Color(tint,.25))
	if sparks>0:
		for i in 24:
			var dir:=Vector2.from_angle(TAU*i/24)
			var r:=144+(.5-sparks)*(124+35*(i%3))
			draw_line(center+dir*r,center+dir*(r+5),Color(tint,sparks*1.8),2,true)


func _draw()->void:
	draw_rect(UI.RECT,Color("160e07dc"))
	Ink.console_frame(self,Rect2(47,43,1346,724),0.96,Ink.Aqua,Ink.Brass)
	draw_line(Vector2(88,119),Vector2(1351,119),Color("7d583055"),1.5)
	draw_line(Vector2(857,153),Vector2(857,718),Color("7d583055"),1.5)
	Cast.item(self,Vector2(114,83),"relic",3.4)
	Ink.text(self,Vector2(146,95),"遗物工坊",32,Ink.Gold,240)
	Ink.text(self,Vector2(164,178),"主件",24,Ink.Aqua,132,UI.CENTER)
	Ink.text(self,Vector2(600,178),"辅件",24,BRASS,132,UI.CENTER)
	_dial()
