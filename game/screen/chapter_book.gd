extends Control
## The altitude strip is an index of known signals. A selection only
## selects a legal shaft. Only the cook moves on the crash planet.
signal closed
signal convoy
signal wilds
signal berth(x:int)
signal supply(id:String)
const InlayBook=preload("res://game/screen/inlay_book.gd")
const Ink=preload("res://game/ui/breeze.gd")
const L=preload("res://game/ui/ledger.gd")
const UI=preload("res://game/ui/ui.gd")
const Cast=preload("res://game/art/cast.gd")
const Parts=preload("res://game/core/keepsakes.gd")
const Ports=preload("res://game/core/districts.gd")
const Kit=preload("res://game/core/outfit.gd")
const ART:=[preload("res://game/art/horizons/biomes-1.png"),preload("res://game/art/horizons/biomes-2.png"),
	preload("res://game/art/horizons/biomes-3.png"),preload("res://game/art/horizons/biomes-4.png")]
const SCENES:=[1,2,4,6,13,9,14,15]
const TONES:=[Color("ffda85"),Color("ffad80"),Color("72d6ff"),Color("acdd79"),Color("ff895e"),Color("dab0ff"),Color("fff38d"),Color("7fffe6")]
const INK:=Color("091723")
const KINDS:=["引路","风道","折光","伏猎","首领","机关","调度","抉择"]
const XPOS:=[200,179,201,258,242,196,170,222]
var rows:Array=[]
var selected:=0
var t:=0.
var paper:Control
var buttons:Array[Button]=[]
var upgrading:=false
var preview:=0
var inlays:InlayBook


# The two mirrors are well off-axis. A 52 m line can reach the clam
# but cannot complete the folded path back from the light source.
static func _reach(item:Dictionary)->int:
	return item.y+(20 if item.index==2 else 0)


static func _route(item:Dictionary)->String:
	var bit:=0
	while bit<Kit.LIMIT.size()-1 and Kit.LIMIT[bit]<=item.y:bit+=1
	var reach:=1
	while reach<4 and Game.rope_range(reach)<=_reach(item):reach+=1
	return "初始装备" if bit==0 else "%d 阶破层钻 · %d 级绳"%[bit,reach]


func _next_part(item:Dictionary)->String:
	if item.done or item.port>Ports.unlocked(Game.s):return ""
	if Game.attr("rope")<=_reach(item):return "rope"
	if Kit.depth_limit(Game.s)<=item.y:return "bit"
	if item.index==2 and Kit.level(Game.s,"lamp")==0:return "lamp"
	if item.index==3 and Kit.level(Game.s,"mask")==0:return "mask"
	return ""


func _supply()->void:
	if upgrading:return
	var id:=_next_part(rows[selected])
	if not id.is_empty():supply.emit(id)


func _ready()->void:
	rows=Game.Chapters.manifest(Game.s)
	if rows.is_empty():return
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp:=ShaderMaterial.new()
	crisp.shader=preload("res://game/art/pixel_crisp.gdshader")
	material=crisp
	for item in rows:
		if not item.done:
			selected=item.index
			break
	for i in rows.size():
		var row:Dictionary=rows[i]
		var b:=Ink.key(self,Rect2(343,153+i*69,389,66),_select.bind(i),
			Ports.NAMES[row.port]+"   ·   "+row.title+"    "+str(i+1),_draw_chapter.bind(i))
		buttons.append(b)
	Ink.key(self,Rect2(1270,67,58,52),closed.emit,"收起航记    F / Esc",func(b):
		Ink.text(b,Vector2(10,38),"×",36,Ink.Gold if b.is_hovered() else Ink.Fog,40,UI.CENTER))
	Ink.link(self,Rect2(298,70,141,57),"cap","逐潮纪",wilds.emit,"野外共生与晚市手艺    0",Ink.Aqua,23)
	var ticket:=Ink.link(self,Rect2(449,70,183,57),"shuttle","夜航专列",convoy.emit,
		"连续护送，三站一趟    9\n从双月星盘或余烬列车接通信号。",Ink.Aqua,24)
	ticket.mark=Game.Convoy.opened(Game.s) and not Game.Convoy.logbook(Game.s).get("paid",false)
	if InlayBook.Inlays.enabled(Game.s):
		var gem:=Ink.link(self,Rect2(644,70,195,57),"crystal","遗迹镶片",_inlays,
			"遗迹镶片    I",Ink.Aqua,23)
		gem.name="Inlays"
		gem.mark=not Kit.requirement(Game.s,"bit").is_empty()
	paper=UI.layer(self)
	_select(selected)


func _inlays()->void:
	if inlays or upgrading or not InlayBook.Inlays.enabled(Game.s):return
	for child in get_children():child.hide()
	inlays=InlayBook.new()
	inlays.back.connect(handle_back)
	inlays.berth.connect(berth.emit)
	inlays.supply.connect(supply.emit)
	UI.place(self,inlays,UI.RECT,Control.MOUSE_FILTER_STOP)
	queue_redraw()


func _select(idx:int)->void:
	selected=posmod(idx,rows.size())
	upgrading=false
	preview=maxi(0,rows[selected].choice)
	_refresh()


func _mark(i:int)->Vector2:
	return Vector2(XPOS[i],185+69*i)


func _process(dt:float)->void:
	if not Game.settings.motion:return
	t+=dt
	queue_redraw()


func terrain(canvas:CanvasItem,n:int,dst:Rect2,shade:Color)->void:
	var tile:Texture2D=ART[n/4]
	var size:=tile.get_size()*.5
	var h:=minf(size.y,size.x*dst.size.y/dst.size.x)
	var w:=minf(size.x,size.y*dst.size.x/dst.size.y)
	var top:=Vector2(size.x*(n%2)+.5*(size.x-w),size.y*((n%4)/2)+.48*(size.y-h))
	canvas.draw_texture_rect_region(tile,dst,Rect2(top,Vector2(w,h)),shade)


func _draw_chapter(b:Button,i:int)->void:
	var item:Dictionary=rows[i]
	var hot:=i==selected or b.is_hovered()
	var tone:Color=TONES[i]
	if hot:
		var curve:=PackedVector2Array([Vector2(4,7),Vector2(358,4),Vector2(385,33),Vector2(360,61),Vector2(4,59),Vector2(-8,33)])
		b.draw_colored_polygon(curve,Color(tone,.145 if i==selected else .08))
		b.draw_line(Vector2(2,19),Vector2(2,48),tone,4)
	Cast.item(b,Vector2(38,32),item.icon,3.0 if hot else 2.5)
	Ink.text(b,Vector2(78,41),item.title,23,tone if hot else Ink.White,188)
	Ink.text(b,Vector2(250,40),"%d m"%item.y,20,Ink.Fog,72,UI.RIGHT)
	if item.done:
		b.draw_polyline(PackedVector2Array([Vector2(337,32),Vector2(344,40),Vector2(358,23)]),Ink.Aqua,3)
	elif item.port>Ports.unlocked(Game.s):
		b.draw_rect(Rect2(340,30,12,10),Ink.Fog)
		b.draw_arc(Vector2(346,30),4,PI,TAU,12,Ink.Fog,2)
	if Parts.slot(Game.s)==i:b.draw_circle(Vector2(64,17),4,Ink.Gold)


func _draw()->void:
	if rows.is_empty():return
	draw_rect(UI.RECT,Color("020b15cb"))
	var edge:=PackedVector2Array([Vector2(86,91),Vector2(119,57),Vector2(480,57),Vector2(500,47),Vector2(977,47),Vector2(999,57),Vector2(1310,57),Vector2(1352,98),Vector2(1352,710),Vector2(1311,751),Vector2(123,751),Vector2(86,714)])
	draw_colored_polygon(edge,Color("112332"))
	edge.append(edge[0])
	draw_polyline(edge,INK,12)
	draw_polyline(edge,Color("679599"),2)
	if inlays:return
	var tone:Color=TONES[selected]
	Ink.text(self,Vector2(128,113),"深井航记",32,Ink.Gold,164)

	Ink.text(self,Vector2(850,108),"随船挂件",19,Ink.Fog,92)
	var worn:=Parts.slot(Game.s)
	Ink.text(self,Vector2(951,108),"空置" if worn<0 else Parts.NAMES[worn],20,Ink.Aqua,146)
	Cast.item(self,Vector2(1119,99),"coin",2.4)
	Ink.text(self,Vector2(1147,107),str(Game.s.credits),21,Ink.Gold,116)
	draw_line(Vector2(118,136),Vector2(1317,136),Color("426775"),2)
	for i in 8:
		var y:=145+71*i
		terrain(self,SCENES[i],Rect2(111,y,201,72),Color(.7,.83,.94,.76))
		for j in 10:
			var shade:=Color(INK,.66*(1.-j*.10))
			for top in [y+2*j,y+70-j*2]:draw_rect(Rect2(111,top,201,2),shade)
	draw_rect(Rect2(111,145,201,569),Color("04101f44"))
	var line:=PackedVector2Array([Vector2(200,145)])
	for i in 8:line.append(_mark(i))
	draw_polyline(line,INK,7)
	draw_polyline(line,Color("ffa358"),2.8)
	for i in 8:
		var center:=_mark(i)
		draw_circle(center,8,INK)
		draw_circle(center,4.5,TONES[i] if rows[i].done else Ink.Fog)
		if i==selected:
			draw_circle(center,32,Color(INK,.64))
			draw_arc(center,33+sin(t*3)*2,0,TAU,38,tone,2.)
			Cast.chef(self,center+Vector2(0,19),t,1,"idle","drill",2.1)
	var band:=Rect2(766,154,545,153)
	terrain(self,SCENES[selected],band,Color.WHITE)
	for i in 28:
		draw_rect(Rect2(766+19*i,154,20,153),Color(INK,.93*(1.-i/27.)))
	for i in 70:
		var p:=Vector2(806+fposmod(i*89.7,486),171+fposmod(i*33.-t*(1+i%7),124.))
		draw_rect(Rect2(p,Vector2.ONE*(1+i%3)),Color(tone,.44+.25*sin(t+float(i))))
	Ink.text(self,Vector2(791,200),KINDS[selected]+"    /    "+Ports.NAMES[rows[selected].port],22,tone,361)
	Ink.text(self,Vector2(790,266),rows[selected].title,39,Ink.White,349)
	Cast.item(self,Vector2(1243,233+sin(t*2)*3),rows[selected].icon,6.5)
	draw_line(Vector2(773,464),Vector2(1306,464),Color("41606d"),1.5)


func _travel()->void:
	if upgrading:return
	var item:Dictionary=rows[selected]
	if item.done or Game.s.evening or item.port>Ports.unlocked(Game.s):return
	if item.port!=Game.s.world.district and not Game.move_district(item.port):return
	berth.emit(item.x)


func _mount()->void:
	if not upgrading and Parts.mount(Game,selected):_refresh()


func _upgrade()->void:
	if not Parts.owned(Game.s,selected) or Parts.tuned(Game.s,selected):return
	if upgrading:
		if not Parts.improve(Game,selected):
			Sound.fx("deny")
			return
	upgrading=not upgrading
	_refresh()


func _toggle()->void:
	if rows[selected].done or upgrading:return
	preview=1-preview
	_refresh()


func _refresh()->void:
	UI.clear(paper)
	var item:Dictionary=rows[selected]
	var ids:Array=item.choices
	var tone:Color=TONES[selected]
	var ready:bool=item.port<=Ports.unlocked(Game.s)
	var index:int=selected
	var have:=Parts.owned(Game.s,index)
	var on:=Parts.slot(Game.s)==index
	var tuned:=Parts.tuned(Game.s,index)
	var gear:String=Parts.NAMES[index]
	var loc:=("东" if item.x>0 else "西")+str(absi(item.x))+" 井  ·  地下 "+str(item.y)+" 米"
	var cost:Dictionary=Parts.COSTS[index]
	var text:=str(item.note if item.done else item.hint)
	var hint:=Game.cost_text(Game.Chapters.GIFTS[index][preview])
	if item.done and item.has("endings"):text=item.endings[preview]
	if index==6 and Game.s.world.atlas.has("rail_switch"):
		text="换轨已锁定。回下层接车，上层射灯送火。想换目的地可拉下层红柄。"
	L.para(paper,text,Rect2(778,310,535,76),21,Ink.White)
	var main:String=ids[preview]+"   ·   "+hint
	if item.done:
		L.label(paper,main,778,388,529,48,19,tone)
	else:
		Ink.link(paper,Rect2(778,389,525,46),"arrow",main,_toggle,
			"查看另一种结果    Q / E\n在现场决定带回什么。",tone,19)
	UI.icon(paper,Parts.ICONS[index],Vector2(803,500),3.5)
	L.label(paper,gear+("  ·  已改装" if tuned else ""),848,475,338,48,24,Ink.Gold)
	var effect:String=Parts.EFFECTS[index][int(tuned or upgrading)]
	L.para(paper,effect,Rect2(778,518,528,66),20,Ink.Fog)
	if have and not item.done and not upgrading:
		Ink.link(paper,Rect2(1177,478,144,44),"repair","卸下" if on else "装配",_mount,
			"全船只挂一件，随时换装    X",Ink.Aqua,20)
	if upgrading:
		L.label(paper,Game.cost_text(cost),778,582,540,47,20,Ink.Gold if Game.has(cost) else Ink.Pink)
		Ink.link(paper,Rect2(785,648,168,59),"","返回",handle_back,"保留材料    Esc",Ink.White)
		L.action(paper,"Confirm",Rect2(1006,634,300,75),"repair","确认改装",_upgrade,
			"消耗图示材料    R" if Game.has(cost) else "还缺 "+Game.cost_text(cost,true),Game.has(cost))
	else:
		var required:=_route(item)
		if not ready:required="修好第 %d 段船体后可前往"%(1 if item.port<8 else (2 if item.port<16 else 3))
		elif index==3 and Kit.level(Game.s,"mask")==0:required="需防毒面具"
		elif Game.s.evening:required="清晨可出发"
		L.label(paper,"本星已完成" if item.done else loc+"    ·    "+required,778,580,548,39,19,Ink.Aqua if item.done else Ink.Fog)
		if have and not tuned:
			Ink.link(paper,Rect2(779,646,187,56),"repair","改装预览",_upgrade,"先预览，不扣款    R\n"+Game.cost_text(cost),Ink.Gold,20)
		elif not _next_part(item).is_empty():
			var id:=_next_part(item)
			var cost_now:=Game.upgrade_cost(id) if id=="rope" else Kit.cost(Game.s,id)
			var missing:="可升级" if Game.has(cost_now) else "还缺 "+Game.cost_text(cost_now,true)
			var label:String="牵引绳" if id=="rope" else Kit.LABEL[id]
			Ink.link(paper,Rect2(779,646,210,56),"repair","整备"+label,_supply,
				"查看下一阶  ·  "+label+"    T\n"+missing,Ink.Gold,20)
		if item.done:
			L.action(paper,"Socket",Rect2(1000,634,303,75),Parts.ICONS[index],"卸下挂件" if on else "装配挂件",_mount,"同一时间装备一件    X / Enter")
		else:
			L.action(paper,"Winch",Rect2(1000,634,303,75),"compass","前往"+Ports.NAMES[item.port],_travel,
				"前往井口后，自行下潜    Enter",ready and not Game.s.evening)
	for b in buttons:b.queue_redraw()
	queue_redraw()


func handle_back()->bool:
	if inlays:
		remove_child(inlays)
		inlays.queue_free()
		inlays=null
		for child in get_children():child.show()
		queue_redraw()
		return true
	if not upgrading:return false
	upgrading=false
	_refresh()
	return true


func _unhandled_input(e:InputEvent)->void:
	if not e is InputEventKey or not e.pressed or e.echo:return
	get_viewport().set_input_as_handled()
	if inlays:
		inlays.key_pressed(e.keycode)
		return
	match e.keycode:
		KEY_I:_inlays()
		KEY_ESCAPE,KEY_F:
			if not handle_back():closed.emit()
		KEY_UP,KEY_W:_select(selected-1)
		KEY_DOWN,KEY_S:_select(selected+1)
		KEY_Q,KEY_E,KEY_RIGHT,KEY_LEFT:_toggle()
		KEY_0:wilds.emit()
		KEY_9:convoy.emit()
		KEY_T:_supply()
		KEY_X:_mount()
		KEY_R:_upgrade()
		KEY_ENTER,KEY_SPACE,KEY_KP_ENTER:
			if upgrading:_upgrade()
			elif rows[selected].done:_mount()
			else:_travel()
		_:
			if e.keycode>=KEY_1 and e.keycode<=KEY_8:_select(e.keycode-KEY_1)
