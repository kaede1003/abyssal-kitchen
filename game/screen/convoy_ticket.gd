extends Control
## A perforated through ticket. The train marks the next uncompleted stop.
## Browsing the schedule cannot change a signal or buy any equipment.
signal closed
signal journal
signal berth(x:int)
signal supply(id:String)
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const L=preload("res://game/ui/ledger.gd")
const Cast=preload("res://game/art/cast.gd")
const Route=preload("res://game/world/convoy.gd")
const Letter=preload("res://game/food/convoy_letter.gd")
const Kit=preload("res://game/core/outfit.gd")
const Carriage=preload("res://game/world/vault_chapter_art.gd")
const VaultSky=preload("res://game/art/horizons/biomes-4.png")
const NIGHT:=Color("102538")
const JADE:=Color("81eccb")
const TEA:=Color("ffce83")
const CARD:=Color("fff0cc")
const PRINT:=Color("472e34")
const RUST:=Color("b34430")
const COLUMNS:=[244,514,784]
var rows:Array
var steps:Array
var selected:=0
var peaceful:=false
var clock:=0.
var ready_to_depart:=false
var details:Control
var keys:Array[Button]=[]


func _ready()->void:
	rows=Route.manifest(Game.s)
	var book:=Route.logbook(Game.s)
	steps=book.get("steps",[])
	selected=mini(steps.size(),2)
	peaceful=book.has("echo") or (steps.size()==3 and steps[2]==2)
	ready_to_depart=Route.opened(Game.s) and Route.PORT<=Route.Ports.unlocked(Game.s) and steps.size()<3 and not Game.s.evening
	L.link(self,"Back",Rect2(127,92,205,55),"journal","深井航记",journal.emit,"回到深井航记    Esc",Ink.Fog,22)
	Ink.key(self,Rect2(1259,91,54,50),closed.emit,"合上车票    F",func(b):
		Ink.text(b,Vector2(0,36),"×",34,Ink.Gold if b.is_hovered() else Ink.White,52,UI.CENTER))
	for i in 3:
		keys.append(Ink.key(self,Rect2(COLUMNS[i]-121,357,242,111),_select.bind(i),
			("查看两条路线" if i==2 else "查看"+Route.NAMES[i])+"    "+str(i+1),_station.bind(i)))
	var bookend:=steps.size()==3
	var travel_text:="回到航记" if bookend else "前往西 40 井"
	if not ready_to_depart and not bookend:travel_text="等待清晨" if Game.s.evening else "等待接通"
	var hint:="前往井口后，自行下潜。三站可连走，交接进度保留。    Enter"
	if not ready_to_depart:
		hint="回到深井航记" if bookend else ("明早出发" if Game.s.evening else "先在双月星盘或余烬列车完成一次交接")
	L.action(self,"Board",Rect2(588,621,287,72),"journal" if bookend else "compass",travel_text,_travel,hint,bookend or ready_to_depart)
	_stub(book)
	details=UI.layer(self)
	_select(selected)
	L.appear(self,Vector2(0,10),.12)


func _travel()->void:
	if steps.size()==3:
		journal.emit()
		return
	if not ready_to_depart or Game.s.evening:return
	if Game.s.world.district!=Route.PORT and not Game.move_district(Route.PORT):return
	berth.emit(Route.X)


func _part()->String:
	if steps.size()==3 or not Route.opened(Game.s):return ""
	if Game.s.gear.rope<4:return "rope"
	if Kit.level(Game.s,"bit")<7:return "bit"
	return ""


func _supply()->void:
	var item:=_part()
	if item!="":supply.emit(item)


func _select(which:int)->void:
	selected=posmod(which,3)
	UI.clear(details)
	var row:Dictionary=rows[selected]
	var msg:=""
	match selected:
		0:
			msg="在上层转镜，循光钻开配重。" if row.map==0 else "在下层装回棱镜，沿光向下射穿暗锁。"
			msg+="回井接应，上层是幼鲸，下层是重舱。"
		1:
			if steps.is_empty():msg="重舱靠绞盘吊起，幼鲸要用灯引路。选一侧凿通泊位，再把回执带回主井。"
			elif row.cargo==1:msg="灯光能安抚幼鲸。凿通前往泊位的水道，引它入港，带回执回到井口。"
			else:msg="收绳吊起重舱，绳发红时松开。凿通一侧泊位送货，再带回执回井。"
		2:
			if peaceful:
				msg="青灯通往侧道。向上钻，架网挡住落石。红帘前熄灯，金环前点灯，护送至暗港。"
			else:
				msg=("古库有两道电刺。" if row.rail else "铸坊有一道电刺。")+"用直射或热能刃截刺，躲开扑击。翻身时断尾或击心。"
			for side in 2:
				var quiet:=side==0
				var title:="回声栈道" if quiet else "裂隙截击"
				var help:="预览绕行    X\n井下靠近末站按 L，或点青灯。" if quiet else "预览正面战斗    X\n井下靠近末站按 E，或点橙灯。"
				var key:=Ink.link(details,Rect2(482+side*211,94,194,48),"crystal" if quiet else "blade",
					title,_preview.bind(quiet),help,JADE if quiet==peaceful else Ink.Fog,22)
				key.mark=quiet==peaceful
	L.para(details,msg,Rect2(154,477,721,90),23,Ink.White)
	var prompt:="可分段返航，完成的交接会保留"
	if steps.size()==3:
		prompt="夜航船饭  ·  已收录" if Route.logbook(Game.s).has("bento") else "本星特餐  ·  夜航船饭"
	elif selected==2 and Route.opened(Game.s):
		prompt="末站可选青灯绕行或橙灯迎战" if row.echo.is_empty() else "避难棚已接应  ·  从青灯处续程"
	elif not Route.opened(Game.s):prompt="先完成双月星盘或余烬列车"
	elif Game.s.evening:prompt="明晨出发"
	elif not steps.is_empty():prompt="下次从"+Route.NAMES[steps.size()]+"继续  ·  旧井可快降"
	var tagline:=L.label(details,prompt,154,576,720,41,21,JADE)
	if steps.size()==3:
		tagline.mouse_filter=Control.MOUSE_FILTER_STOP
		UI.tip(tagline,"晚市备菜时按 B 留席。本星限供应一次。")
	elif steps.size() in [1,2]:
		tagline.mouse_filter=Control.MOUSE_FILTER_STOP
		UI.tip(tagline,"在主井按住向下，沿打通的井道快降。松开或转向即退出。")
	if _part()!="":
		var id:=_part()
		var bill:=Game.upgrade_cost(id) if id=="rope" else Kit.cost(Game.s,id)
		L.link(details,"Gear",Rect2(155,630,319,54),"repair","整备"+("牵引绳" if id=="rope" else "破层钻头"),
			_supply,"查看下一阶    T\n"+Game.cost_text(bill),TEA)
	else:
		L.label(details,"花火脊   ·   西 40 井",154,630,400,50,23,TEA)
	for key in keys:key.queue_redraw()
	queue_redraw()


func _stamp(text:String,top:int,fs:=21,tint:=PRINT,h:=43)->Label:
	var node:=UI.label(self,text,Rect2(985,top,286,h),fs,tint)
	node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return node


func _stub(book:Dictionary)->void:
	var paid:=steps.size()==3
	_stamp("沿 岸 夜 车",196,29,RUST)
	_stamp("花火脊    ·    第 %02d 天"%int(book.get("day",Game.s.day)),243,19)
	_stamp(("星图" if rows[0].map==0 else "棱镜")+"   /   "+("铸坊线" if rows[0].rail==0 else "古库线"),304,22)
	if paid:
		_stamp(Route.CHOICES[0][steps[0]]+"  ·  "+Route.CHOICES[1][steps[1]],351)
		_stamp(Route.BOONS[steps[2]],399,19,RUST,60)
		var note:=Letter.text(book)
		if note.is_empty():note="夜班乘客会把回信带来。" if Game.s.day==book.day else "那夜没有回信，只留下一枚泊位的邮戳。"
		_stamp(note,467,18,PRINT,146)
	else:
		_stamp("七阶破层钻  ·  四级绳索",351,20)
		_stamp("接应对象",416,18,RUST)
		_stamp(Route.CHOICES[0][steps[0]] if steps.size() else "重舱  /  幼鲸",449,23)
		var reward:=Game.cost_text(Route.goods(steps)) if steps.size()>1 else "重舱带回模组与蓝晶，幼鲸带回月白蚌与银鳗。"
		_stamp("安全返航",503,18,RUST)
		_stamp(reward,535,19,PRINT,78)


func _preview(quiet:bool)->void:
	peaceful=quiet
	_select(2)


func _station(b:Button,i:int)->void:
	var lit:=selected==i or b.is_hovered()
	var tone:=TEA if lit else Ink.White
	var position:=Vector2(121,18)
	b.draw_circle(position,15,NIGHT)
	b.draw_arc(position,12,0,TAU,24,JADE if steps.size()>i else tone,3.)
	b.draw_circle(position,6,JADE if steps.size()>i else (TEA if lit else Color("44667b")))
	Ink.text(b,Vector2(0,64),"裂隙岔口" if i==2 else Route.NAMES[i],25,tone,242,UI.CENTER)
	var txt:String=Route.CHOICES[i][steps[i]] if steps.size()>i else str(rows[i].y)+" 米"
	Ink.text(b,Vector2(0,99),txt,20,JADE if steps.size()>i else Ink.Fog,242,UI.CENTER)
	if selected==i:b.draw_line(Vector2(80,109),Vector2(162,109),TEA,3.)


func _process(dt:float)->void:
	if Game.settings.motion:
		clock+=dt
		queue_redraw()


func _draw()->void:
	if rows.is_empty():return
	draw_rect(UI.RECT,Color("030b1acb"))
	var plate:=PackedVector2Array([Vector2(103,112),Vector2(142,77),Vector2(1298,77),Vector2(1337,112),Vector2(1337,691),Vector2(1298,730),Vector2(142,730),Vector2(103,691)])
	draw_colored_polygon(plate,NIGHT)
	plate.append(plate[0])
	draw_polyline(plate,Color("071423"),12.)
	draw_polyline(plate,Color("53758a"),2.)
	var sz:=VaultSky.get_size()*.5
	var strip:=Rect2(132,154,790,214)
	draw_texture_rect_region(VaultSky,strip,Rect2(sz.x,sz.y*.18,sz.x,sz.x*214./790.),Color(.85,.92,1))
	for i in 48:
		draw_rect(Rect2(132+16*i,154,17,214),Color(NIGHT,.98*pow(1.-i/48.,2)))
	for i in 60:
		var pos:=Vector2(144+fposmod(61*i+clock*6.,764.),165+fposmod(41*i+cos(clock+i)*5.,172.))
		draw_rect(Rect2(pos,Vector2.ONE*(1+i%3)),Color(TEA,.52+.36*sin(clock+i)))
	Ink.text(self,Vector2(161,236),"夜航专列",50,Ink.White,490)
	Ink.text(self,Vector2(164,280),Game.s.planet+"   ·   地下货运线",21,TEA,512)
	draw_line(Vector2(132,375),Vector2(922,375),Color("487482"),5)
	var stop:=mini(steps.size(),2)
	draw_line(Vector2(132,375),Vector2(COLUMNS[stop],375),JADE,4)
	var at:=Vector2(COLUMNS[stop],335+roundf(sin(clock*2.)*2))
	draw_set_transform(at,0.,Vector2.ONE*2.8)
	Carriage._engine({"task":{"stage":0,"way":1,"travel":clock*11.,"returning":steps.size()==3},"RETURN":1},self,Vector2.ZERO,clock)
	draw_set_transform(Vector2.ZERO)
	draw_line(Vector2(153,566),Vector2(878,566),Color("3b5566"),1.)
	var ticket:=Rect2(949,154,355,535)
	draw_rect(ticket,CARD)
	for edge in [949,1304]:
		for y in range(165,690,21):draw_circle(Vector2(edge,y),5,NIGHT)
		draw_circle(Vector2(edge,293),14,NIGHT)
	draw_dashed_line(Vector2(966,293),Vector2(1287,293),Color("b88d62"),2,8)
	for x in range(985,1269,5):
		var bar:=1+posmod(hash(Vector2i(x,Game.s.seed_id)),4)
		draw_rect(Rect2(x,630,bar,26),PRINT)


# The main scene intercepts Esc (including controller B) before the
# focused control receives _unhandled_input.
func handle_back()->bool:
	journal.emit()
	return true


func _unhandled_input(e:InputEvent)->void:
	if not e is InputEventKey or not e.pressed or e.echo:return
	get_viewport().set_input_as_handled()
	match e.keycode:
		KEY_F:closed.emit()
		KEY_9,KEY_ESCAPE:handle_back()
		KEY_A,KEY_LEFT,KEY_Q,KEY_UP:_select(selected-1)
		KEY_D,KEY_RIGHT,KEY_E,KEY_DOWN:_select(selected+1)
		KEY_1,KEY_2,KEY_3:_select(e.keycode-KEY_1)
		KEY_T:_supply()
		KEY_X:_preview(not peaceful if selected==2 else true)
		KEY_ENTER,KEY_SPACE,KEY_KP_ENTER:_travel()
