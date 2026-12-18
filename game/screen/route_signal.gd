extends Control
## A non-modal radio strip. It never intercepts the land button or the
## map beyond the strip. All decisions are checked by the flight ledger.
const Contact=preload("res://game/core/route_event.gd")
const UI=preload("res://game/ui/ui.gd")
const Breeze=preload("res://game/ui/breeze.gd")
const Light=preload("res://game/ui/chart_light.gd")
const RECT:=Rect2(403,12,615,68)
const TINT:=[Color("ffbd68"),Color("76e9e5"),Color("c8adff")]
const CREW:=["mole","pilot","robot"]
const KEYS:=[KEY_Q,KEY_E,KEY_X]
var ticket:Dictionary={}
var choices:Array[Button]=[]
var _line:Control
var _time:=0.0


func _ready()->void:
	_line=UI.layer(self,Rect2(0,0,187,68),true)
	for i in 2:
		var key:=Breeze.key(self,Rect2(187+i*188,5,187,58),_choose.bind(i),"",_pair.bind(i))
		choices.append(key)
	var skip:=Breeze.key(self,Rect2(563,4,50,60),_choose.bind(Contact.SKIP),"略过来讯    X",_skip)
	choices.append(skip)
	refresh()


func refresh()->void:
	ticket=Contact.pending(Game.s)
	visible=not ticket.is_empty()
	if not visible:return
	var radio:Dictionary=Contact.SIGNALS[ticket.kind]
	_line.size.x=187 if ticket.ready else RECT.size.x
	UI.tip(_line,radio.name+"  ·  "+radio.voice+"\n"+("降落或续航后关闭频道" if ticket.ready else "抵达轨道后可交换货物"))
	for i in choices.size():
		var b:=choices[i]
		b.visible=ticket.ready
		if i==Contact.SKIP or not ticket.ready:continue
		var q:=Contact.quote(ticket,i)
		b.disabled=not Game.has(q.cost)
		b.mouse_default_cursor_shape=Control.CURSOR_HELP if b.disabled else Control.CURSOR_POINTING_HAND
		var action:="缺少 "+Game.cost_text(q.cost,true) if b.disabled else "确认交易    "+("Q" if i==0 else "E")
		var detail:=Game.cost_text(q.cost)+"  换取  "+Game.cost_text(q.reward)+"\n"+action
		UI.tip(b,detail)
		b.accessibility_name=detail
		b.queue_redraw()
	queue_redraw()


func _choose(i:int)->void:
	if ticket.is_empty() or not ticket.ready:return
	if not Contact.respond(Game,ticket.code,i):
		Sound.fx("deny")
	elif i!=Contact.SKIP:
		Sound.fx("cash")
	refresh()


func on_key(event:InputEventKey)->bool:
	if not visible or ticket.is_empty() or not ticket.ready:return false
	var index:=KEYS.find(event.keycode)
	if index<0:return false
	_choose(index)
	return true


static func _seal(c:CanvasItem,origin:Vector2,who:int,t:float)->void:
	var tone:Color=TINT[who]
	Light.haze(c,origin,Vector2(41,36),Color(tone,.21))
	c.draw_circle(origin,27,Color("071420"))
	c.draw_arc(origin,27,.17,TAU-.17,48,Color(tone,.78),2,true)
	UI.Cast.guest(c,origin+Vector2(0,23),t,CREW[who],1,"idle",2.17)
	for j in 3:
		var h:=3.0+9.0*absf(sin(t*5.3+j*1.7))
		c.draw_rect(Rect2(origin+Vector2(23+j*5,5-h*.5),Vector2(3,h)),tone)


func _process(dt:float)->void:
	if not visible or not Game.settings.motion:return
	_time+=dt
	queue_redraw()


func _draw()->void:
	if ticket.is_empty():return
	var kind:int=ticket.kind
	var tone:Color=TINT[kind]
	Light.plate(self,Rect2(Vector2.ZERO,size))
	_seal(self,Vector2(36,34),kind,_time)
	var signal_row:Dictionary=Contact.SIGNALS[kind]
	Breeze.text(self,Vector2(85,42),signal_row.name,22,tone,100)
	if not ticket.ready:
		Breeze.text(self,Vector2(193,42),signal_row.voice,20,Light.WHITE,417)
		return
	for x in [185,374,562]:draw_line(Vector2(x,16),Vector2(x,52),Color(tone,.38),1.45,true)


func _skip(b:Button)->void:
	var tone:=Light.GOLD if b.is_hovered() else Light.FOG
	for y in [-1,1]:
		var delta:=Vector2(7,7*y)
		b.draw_line(b.size*.5-delta,b.size*.5+delta,tone,2.9,true)


func _pair(b:Button,i:int)->void:
	if ticket.is_empty() or not ticket.ready:return
	var q:=Contact.quote(ticket,i)
	var hot:=b.is_hovered() and not b.disabled
	var tone:Color=TINT[ticket.kind]
	var y:=29.0+(2 if b.button_pressed else (-1 if hot else 0))
	if hot:
		Light.haze(b,Vector2(94,y),Vector2(103,36),Color(tone,.24))
		b.draw_line(Vector2(12,53),Vector2(175,53),tone,2)
	UI.Cast.item(b,Vector2(24,y),q.give,2.65)
	UI.Cast.item(b,Vector2(118,y),q.gain,2.65)
	var pay:=Light.PINK if b.disabled else Light.WHITE
	var reward:=Light.FOG if b.disabled else tone
	Breeze.text(b,Vector2(44,y+7),"×%d"%q.units,19,pay,37)
	Breeze.text(b,Vector2(139,y+7),str(q.amount) if q.gain=="credits" else "×%d"%q.amount,19,reward,45)
	var arrow:=Vector2(84,y)
	b.draw_line(arrow-Vector2(8,0),arrow+Vector2(8,0),reward,2,true)
	b.draw_polyline(PackedVector2Array([arrow+Vector2(2,-6),arrow+Vector2(8,0),arrow+Vector2(2,6)]),reward,2,true)


static func preview(c:CanvasItem,s:Dictionary,destination:int)->void:
	var e:=Contact.preview(s,destination)
	if e.is_empty():return
	var tone:Color=TINT[e.kind]
	var pt:=RECT.get_center()
	Light.haze(c,pt,Vector2(292,58),Color("071425e8"))
	var title:String=Contact.SIGNALS[e.kind].name
	Breeze.text(c,pt+Vector2(-205,8),"航线来讯",19,Light.FOG,95)
	Breeze.text(c,pt+Vector2(-104,8),title,21,tone,100)
	for i in 2:
		var q:=Contact.quote(e,i)
		var p:=pt+Vector2(25+95*i,0)
		UI.Cast.item(c,p,q.give,2.4)
		var ink:=Light.WHITE if Game.has(q.cost) else Light.PINK
		Breeze.text(c,p+Vector2(19,7),"×%d"%q.units,19,ink,46)
