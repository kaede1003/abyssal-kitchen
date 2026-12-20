extends Control
## The four niches are optional field destinations. This chart only moves
## the ship and compares outcomes. The physical choice happens underground.
signal closed
signal journal
signal reef
signal berth(x:int)
signal supply(id:String)
const Wild=preload("res://game/world/biosphere.gd")
const Companion=preload("res://game/world/symbiont.gd")
const Tasting=preload("res://game/food/wild_tasting.gd")
const Kit=preload("res://game/core/outfit.gd")
const Ink=preload("res://game/ui/breeze.gd")
const L=preload("res://game/ui/ledger.gd")
const UI=preload("res://game/ui/ui.gd")
const Cast=preload("res://game/art/cast.gd")
const BG:=[preload("res://game/art/horizons/biomes-1.png"),preload("res://game/art/horizons/biomes-2.png"),
	preload("res://game/art/horizons/biomes-3.png"),preload("res://game/art/horizons/biomes-4.png")]
const ART:=[4,9,6,12]
const NIGHT:=Color("0a1c2c")
const SEA:=Color("153046")
const FORMS:=[["双生","风授","虫害"],["追光","避光","猎潮"],["沉珠","浮珠","双珠"],["蜜蜂","雷蛾","双扑"]]
const LEADS:=[
	["菌丝一半结出蓝芽，一半长着赤瘤。","风把一只授粉蜂吹进了花道。","菌帽下，蛀虫正沿着菌丝巡游。"],
	["散落两岸的鱼苗会跟着光走。","这一群胆怯的小鱼，见到光就掉头。","牙齿划开水面，幼鱼四下奔逃。"],
	["巨鲸的脊骨还会动。琥珀滚向低处。","轻过海水的琥珀，总往高处走。","脊骨上藏着两颗能独立锁定的琥珀。"],
	["刃枭俯冲时，花巢里的蜂群是你的盟友。","电光来自蛾群，别让它们蓄满电。","第一扑落空，刃枭还会回身再扑。"]]
var rows:Array
var selected:=0
var t:=0.
var controls:Control
var buttons:Array[Button]=[]


func _ready()->void:
	rows=Wild.manifest(Game.s)
	if rows.is_empty():return
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp:=ShaderMaterial.new()
	crisp.shader=preload("res://game/art/pixel_crisp.gdshader")
	material=crisp
	L.link(self,"Journal",Rect2(131,70,178,58),"journal","深井航记",journal.emit,"回到航记    F",Ink.Fog)
	L.link(self,"Reef",Rect2(336,70,196,58),"carapace","活礁沉城",reef.emit,"鲸骨湾　·　潮铳工坊    7",Ink.Gold)
	Ink.key(self,Rect2(1264,69,58,57),closed.emit,"合上    Esc",func(b):
		Ink.text(b,Vector2(0,38),"×",37,Ink.Gold if b.is_hovered() else Ink.White,50,UI.CENTER))
	var first:=-1
	for i in rows.size():
		if not rows[i].done and first<0:first=i
		buttons.append(Ink.key(self,Rect2(124,200+117*i,395,112),_select.bind(i),
			rows[i].title+"    "+str(i+1)+"\n"+rows[i].hint,_ribbon.bind(i)))
	controls=UI.layer(self)
	_select(maxi(0,first))
	L.appear(self,Vector2(0,9),.14)


func _process(dt:float)->void:
	if not Game.settings.motion:return
	t+=dt
	queue_redraw()


func _next(row:Dictionary)->String:
	if row.done or row.port>Wild.Ports.unlocked(Game.s):return ""
	if Game.attr("rope")<=row.y+4:return "rope"
	if Kit.depth_limit(Game.s)<=row.y:return "bit"
	if row.index==2 and Kit.level(Game.s,"mask")==0:return "mask"
	return ""


func _select(index:int)->void:
	selected=posmod(index,4)
	var row:Dictionary=rows[selected]
	for b in buttons:b.queue_redraw()
	UI.clear(controls)
	var tone:Color=Companion.COLORS[selected]
	var style:String=FORMS[selected][row.variant]
	var coast:String=Wild.Ports.NAMES[row.port]
	var well:="%s %d 井"%["西" if row.x<0 else "东",absi(row.x)]
	L.label(controls,coast+"   ·   "+well,589,183,450,40,22,tone)
	L.label(controls,row.title,585,224,435,80,48)
	L.label(controls,style+"   ·   "+LEADS[selected][row.variant],589,307,684,46,22,Ink.White)
	var path:String=row.hint
	Ink.key(controls,Rect2(563,155,742,234),Callable(),path,func(_b):pass)
	var finished:bool=row.done
	var equipped:=Wild.slot(Game.s)==selected
	var ready:=Tasting.pages(Game.s).has(str(selected))
	var flavor:String=Tasting.TITLE[selected]+"   ·   "+Tasting.TECHNIQUE[selected]
	var fading:=Color("8593a3")
	for i in 2:
		var chosen:bool=i==row.choice
		var bright:bool=not finished or chosen
		var y:=411+85*i
		var nameplate:String=Wild.NAMES[selected] if i==0 else flavor
		var benefit:String=Companion.BENEFIT[selected] if i==0 else Tasting.BENEFIT[selected]
		var label:String=row.choices[i]
		if chosen:
			if i==0:label="共生中" if equipped else "已留种"
			else:label="已上桌" if ready else "待上桌"
		L.label(controls,label,587,y,104,37,21,tone if bright else fading)
		L.label(controls,nameplate,698,y,566,37,24,Ink.White if bright else fading)
		L.label(controls,benefit,698,y+35,570,35,20,Ink.Fog if bright else fading)
		var tip:="本星一次收获，留种与采鲜只选其一。\n"
		if i==0:tip+="可在此切换共生物，同一时间只能带一只。"+("按 L 发声。" if selected==2 else "")
		else:tip+="晚市预订，端给客人后习得本星手艺。"
		Ink.key(controls,Rect2(570,y,710,75),Callable(),tip,func(_b):pass)
	var need:=_next(row)
	var locked:bool=Wild.Ports.unlocked(Game.s)<row.port
	if row.choice==0:
		L.action(controls,"Equip",Rect2(1007,620,277,73),row.icon,"让它休息" if equipped else "结成共生",_activate,"只在本星生效    X")
	elif row.choice==1:
		L.label(controls,"已习得  ·  "+Tasting.TECHNIQUE[selected] if ready else "晚市可预订  ·  "+Tasting.TITLE[selected],776,628,490,58,24,Ink.Gold,UI.RIGHT)
	else:
		var label:="修复船体" if locked else ("清晨可出发" if Game.s.evening else "前往井口")
		var note:="修复船体，开放"+coast if locked else ("明早再来" if Game.s.evening else "前往井口后，自行下潜    Enter\n"+path)
		L.action(controls,"Berth",Rect2(1007,620,277,73),"compass",label,_activate,note,not locked and not Game.s.evening)
	if not need.is_empty():
		L.link(controls,"Kit",Rect2(584,630,382,52),"drill" if need=="bit" else ("armor" if need=="mask" else need),"建议升级"+str(Kit.LABEL.get(need,"牵引绳")),_supply,"查看所需材料    T",Ink.Gold)
	else:
		L.label(controls,"收获   "+Game.cost_text(Wild.GIFTS[selected]),585,625,413,61,19,Ink.Fog)
	queue_redraw()


func _supply()->void:
	var id:=_next(rows[selected])
	if not id.is_empty():supply.emit(id)


func _activate()->void:
	var row:Dictionary=rows[selected]
	if row.done:
		if Wild.mount(Game,selected):_select(selected)
		return
	if Game.s.evening or row.port>Wild.Ports.unlocked(Game.s):return
	if row.port!=Game.s.world.district and not Game.move_district(row.port):return
	berth.emit(row.x)


func _scene(c:CanvasItem,i:int,r:Rect2,col:Color)->void:
	var k:int=ART[i]
	var tex:Texture2D=BG[k/4]
	var sz:=tex.get_size()*.5
	var crop:=Vector2(sz.x,sz.x*r.size.y/r.size.x)
	if crop.y>sz.y:crop*=sz.y/crop.y
	var start:=Vector2(k%2,k%4/2)*sz+(sz-crop)*.5
	c.draw_texture_rect_region(tex,r,Rect2(start,crop),col)


func _ribbon(b:Button,i:int)->void:
	var tone:Color=Companion.COLORS[i]
	var strong:=i==selected or b.is_hovered()
	_scene(b,i,Rect2(0,0,385,106),Color.WHITE if strong else Color(.64,.74,.81))
	for j in 35:b.draw_rect(Rect2(j*11,0,11,106),Color(NIGHT,.78-.52*sin(j*.045)))
	if strong:b.draw_rect(Rect2(0,0,4,106),tone)
	var row:Dictionary=rows[i]
	Ink.text(b,Vector2(28,42),row.title,26,tone if strong else Ink.White,236)
	var marker:String=row.choices[row.choice] if row.done else FORMS[i][row.variant]
	Ink.text(b,Vector2(29,78),"%d m     ·     %s"%[row.y,marker],20,Ink.Fog,246)
	Cast.item(b,Vector2(329,51),row.icon,4.3 if strong else 3.7)
	if Wild.slot(Game.s)==i:b.draw_circle(Vector2(363,18),5,tone)


func _draw()->void:
	if rows.is_empty():return
	draw_rect(UI.RECT,Color("010e1fd3"))
	var rim:=PackedVector2Array([Vector2(91,101),Vector2(129,55),Vector2(535,55),Vector2(561,42),Vector2(902,42),Vector2(928,55),Vector2(1311,55),Vector2(1349,100),Vector2(1349,692),Vector2(1304,738),Vector2(133,738),Vector2(91,692)])
	draw_colored_polygon(rim,NIGHT)
	rim.append(rim[0])
	draw_polyline(rim,Color("041022"),12)
	draw_polyline(rim,Color("70a3ab"),2)
	Ink.text(self,Vector2(536,111),"逐  潮  纪",35,Ink.Gold,365,UI.CENTER)
	var active:=Wild.slot(Game.s)
	Ink.text(self,Vector2(966,107),"本星共生   ·   "+("暂无" if active<0 else Wild.NAMES[active]),21,Ink.Aqua,275,UI.RIGHT)
	Ink.text(self,Vector2(142,175),Game.s.planet,22,Ink.Gold,336)
	_scene(self,selected,Rect2(560,149,748,238),Color.WHITE)
	for j in 68:draw_rect(Rect2(560+j*11,149,11,238),Color(NIGHT,.96*pow(1.-j/68.,1.35)))
	for j in 34:draw_rect(Rect2(560,387-(j+1)*4,748,4),Color(NIGHT,pow(1.-j/34.,1.7)))
	var tone:Color=Companion.COLORS[selected]
	for j in 50:
		var p:=Vector2(588+fposmod(j*95.3+t*(j%4+1),693.),165+fposmod(j*47.9-t*(j%9+2),182.))
		draw_rect(Rect2(p,Vector2.ONE*(1+j%3)),Color(tone,.35+.26*sin(j+t)))
	for i in 2:draw_line(Vector2(586,397+i*202),Vector2(1274,397+i*202),Color(tone,.37),1.)
	var hub:=Vector2(1186,257+4*sin(1.6*t))
	for j in 4:
		var a:=j*PI*.5+t*.11
		draw_arc(hub,63,a,a+PI*.27,18,Color(tone,.8),2.)
	Cast.item(self,hub,rows[selected].icon,8.)
	for j in 2:
		var y:=444+85*j
		draw_line(Vector2(675,y-22),Vector2(675,y+20),Color(tone,.36),2)
		draw_circle(Vector2(675,y),5,tone if rows[selected].choice==j else SEA)


func _unhandled_input(e:InputEvent)->void:
	if not e is InputEventKey or not e.pressed or e.echo:return
	get_viewport().set_input_as_handled()
	match e.keycode:
		KEY_ESCAPE,KEY_8:closed.emit()
		KEY_F:journal.emit()
		KEY_7:reef.emit()
		KEY_UP,KEY_W,KEY_LEFT,KEY_Q:_select(selected-1)
		KEY_DOWN,KEY_S,KEY_RIGHT,KEY_E:_select(selected+1)
		KEY_T:_supply()
		KEY_X:
			if rows[selected].choice==0:_activate()
		KEY_ENTER,KEY_SPACE,KEY_KP_ENTER:_activate()
		_:
			if e.keycode>=KEY_1 and e.keycode<=KEY_4:_select(e.keycode-KEY_1)
