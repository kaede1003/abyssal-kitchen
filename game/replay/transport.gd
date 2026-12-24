extends Control
## The transport never advances the film itself. Visibility and hit testing
## agree, including during a paused movie or a fold into the little tab.
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const L=preload("res://game/ui/ledger.gd")
const Dial=preload("res://game/ui/instruments.gd")
const P=preload("res://game/replay/projector.gd")
const Shelf=preload("res://game/replay/shelf.gd")
const Cuts=preload("res://game/replay/chapters.gd")
const SPEEDS:=[.25,.5,1.,2.,4.,8.]
const FRAME:=Rect2(305,695,830,99)
const TAB:=Rect2(597,778,246,31)
const RECORD:=Rect2(970,96,146,38)
# Keep the folded player just above the labelled return button. During a
# replay the status line and the central guardian meter stay unobstructed.
const DIVE_TAB:=Rect2(90,688,224,31)
const DIVE_RAISE:=100.
var host
var bar:Control
var tab:Button
var record:Button
var keys:={}
var caption:Label
var reading:Label
var status:Label
var active:=false
var delay:=0.
var last_state:=[]
var last_time:=-1
var meter:Button
var cuts:Cuts
var chooser:Button


func setup(controller)->void:
	host=controller
	mouse_filter=MOUSE_FILTER_IGNORE
	bar=UI.layer(self,FRAME,true)
	bar.name="Player"
	Ink.backplate(bar,Rect2(Vector2.ZERO,FRAME.size),.95)
	meter=Ink.key(bar,Rect2(20,74,790,22),_seek,"点击进度条跳到所在段开头",_meter)
	meter.name="Seek"
	for spec in [["previous",13,55,"上一段    ←"],["play",72,62,"暂停或继续    空格"],
			["next",139,55,"下一段    →"],["replay",203,57,"从头重播    R"],
			["speed",567,92,"切换倍速    + 或 −"],["leave",676,137,"退出回放    Esc"]]:
		var id:String=spec[0]
		var b:=Ink.key(bar,Rect2(spec[1],6,spec[2],67),_command.bind(id),spec[3],_paint_key.bind(id))
		b.name=id.capitalize()
		keys[id]=b
	cuts=Cuts.new()
	UI.place(self,cuts,Rect2(426,244,577,443),MOUSE_FILTER_STOP)
	cuts.hide()
	chooser=Ink.key(bar,Rect2(265,7,291,64),cuts.toggle,"选择章节",_choose_draw)
	chooser.name="Chapters"
	caption=L.label(chooser,"",12,1,247,35,20,Ink.White)
	caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	reading=L.label(chooser,"",12,33,269,33,18,Ink.Aqua)
	tab=Ink.key(self,TAB,_expand,"回放控制台",_paint_tab)
	record=Ink.key(self,RECORD,Game.menu_requested.emit.bind("replays"),"打开录像舱    F8",_paint_record)
	tab.name="PlayerTab"
	record.name="Recording"
	bar.hide()
	tab.hide()
	record.hide()
	status=L.label(self,"",307,633,826,50,22,Ink.Pink,UI.CENTER)
	status.hide()
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART


func owns_pointer(viewport_position:Vector2)->bool:
	var p:=get_global_transform_with_canvas().affine_inverse()*viewport_position
	for node in [bar,tab,record,cuts]:
		if node.is_visible_in_tree() and node.get_rect().has_point(p):return true
	return false


func _expand()->void:
	delay=2.25
	_layout()


func _layout()->void:
	var full:bool=active and (host.finished or host.paused or delay>0. or cuts.visible)
	bar.visible=full
	tab.visible=active and not full
	status.visible=full and not status.text.is_empty()


func _process(dt:float)->void:
	if not is_visible_in_tree() or not active:return
	var point:=get_local_mouse_position()
	if bar.get_rect().grow(15.).has_point(point) and (bar.visible or tab.position==TAB.position):delay=1.1
	else:delay=maxf(0.,delay-dt)
	_layout()


func sync()->void:
	var was:=active
	active=host.playing
	record.visible=not active and (host.recording or host.armed) and not get_tree().paused
	if record.visible:record.queue_redraw()
	if not active:
		cuts.hide()
		bar.hide()
		tab.hide()
		status.hide()
		last_state=[]
		return
	if not was:cuts.reset(host)
	var flags:=[host.finished,host.paused,host.speed,host.index,host.error]
	if flags!=last_state or not was:
		last_state=flags
		last_time=-1
		status.text=host.error
		var segments:Array=host.info.get("parts",[])
		var i:int=host.index
		# The chapter can change while paused. Keep both the collapsed
		# tab and the expanded controls clear of the guardian meter.
		var diving:bool=i>=0 and i<segments.size() and segments[i].get("phase")=="dive"
		var lift:=DIVE_RAISE if diving else 0.
		bar.position.y=FRAME.position.y-lift
		cuts.position.y=bar.position.y-cuts.size.y-8.
		status.position.y=bar.position.y-62.
		var dock:=DIVE_TAB if diving else TAB
		tab.position=dock.position
		tab.size=dock.size
		if diving and not host.paused and not host.finished:
			delay=0.
			_layout()
		else:_expand()
		var headline:String=host.info.get("title","")
		if i>=0 and i<segments.size():headline=segments[i].get("title",headline)
		caption.text="放映结束" if host.finished else headline
		UI.tip(chooser,L10n.t("选择章节")+"\n"+headline)
		chooser.queue_redraw()
		if cuts.visible:cuts.queue_redraw()
		keys.previous.disabled=i<=0
		keys.next.disabled=i>=segments.size()-1
		UI.tip(keys.play,"从头重播    空格" if host.finished else ("继续    空格" if host.paused else "暂停    空格"))
		for b in keys.values():b.queue_redraw()
	if last_time!=int(host.position_ticks/60.):
		last_time=int(host.position_ticks/60.)
		reading.text=Shelf.duration(host.position_ticks)+"   ·   "+Shelf.duration(int(host.info.get("total",0)))
		tab.queue_redraw()
	meter.queue_redraw()


func _command(id:String)->void:
	if not active:return
	delay=2.25
	cuts.hide()
	match id:
		"previous":host.jump(host.index-1)
		"next":host.jump(host.index+1)
		"play":
			if host.finished:host.jump(0)
			else:host.toggle_pause()
		"replay":host.jump(0)
		"speed":host.set_speed(SPEEDS[(SPEEDS.find(float(host.speed))+1)%SPEEDS.size()])
		"leave":host.stop_playback()


func _choose_draw(b:Button)->void:
	var p:=Vector2(270,19)
	var dy:float=-5. if cuts.visible else 5.
	var tint:=Ink.Gold if b.is_hovered() else Ink.Aqua
	b.draw_colored_polygon(PackedVector2Array([p+Vector2(-7,-dy),p+Vector2(7,-dy),p+Vector2(0,dy)]),tint)
	if b.is_hovered():b.draw_line(Vector2(14,34),Vector2(253,34),Color(tint,.5),1.)


func _seek()->void:
	cuts.hide()
	var i:=cuts.pick((meter.get_local_mouse_position().x-3.)/(meter.size.x-6.))
	if i>=0:host.jump(i)


func _meter(c:Control)->void:
	var total:int=maxi(1,host.info.get("total",1))
	var width:=c.size.x-6
	var filled:=width*clampf(host.position_ticks/float(total),0.,1.)
	c.draw_rect(Rect2(3,8,width,3),Color("d4bc92"))
	if filled>0.:c.draw_rect(Rect2(3,8,filled,3),Ink.Aqua)
	for fraction in cuts.ticks:
		var x:=3.+width*fraction
		c.draw_rect(Rect2(x,6,1.5,7),L.BLUE)
	if meter.is_hovered():
		var i:=cuts.pick((meter.get_local_mouse_position().x-3.)/width)
		if i>=0:L._diamond(c,Vector2(3+width*cuts.offsets[i]/total,9.5),6.,Ink.White)
	L._diamond(c,Vector2(3+filled,9.5),5.,Ink.Gold)


func _paint_record(b:Button)->void:
	if not b.visible:return
	b.draw_style_box(UI.box(Color("faf1dcf2"),Color("7d5830"),10,2),Rect2(Vector2.ZERO,b.size))
	P.glyph(b,"record",Vector2(20,19),Ink.Pink if host.recording else Ink.Gold,.76)
	var word:String=Shelf.duration(host.record_ticks) if host.recording else "录制待命"
	Ink.text(b,Vector2(35,26),word,18,Ink.White,104,UI.CENTER)


func _paint_tab(b:Button)->void:
	if not active:return
	b.draw_style_box(UI.box(Color("faf1dcf4"),Color("7d5830"),10,2),Rect2(Vector2.ZERO,b.size))
	P.glyph(b,"play",Vector2(20,15),Ink.Aqua,.63)
	Ink.text(b,Vector2(39,22),"回放   "+Shelf.duration(host.position_ticks),17,Ink.White,141)
	Ink.text(b,Vector2(b.size.x-73,22),L.number(host.speed)+"×",17,Ink.Gold,62,UI.RIGHT)


func _paint_key(b:Button,id:String)->void:
	var color:=Ink.Gold if b.is_hovered() else Ink.White
	if b.disabled:color=Color("a38a6b")
	var p:=b.size*.5+Vector2(0,int(b.button_pressed))
	if id=="leave":
		P.glyph(b,id,p+Vector2(-43,0),color,.75)
		Ink.text(b,Vector2(47,p.y+7),"退出",21,color,80)
	elif id=="speed":
		Ink.text(b,Vector2(0,p.y+8),L.number(host.speed)+"×",23,Ink.Gold if b.is_hovered() else Ink.Aqua,b.size.x,UI.CENTER)
	elif id=="play":
		b.draw_circle(p,26,Color("f0bc62") if b.is_hovered() else Color("e3a545"),true,-1,true)
		b.draw_arc(p,26,0,TAU,32,Color("6e4e2d"),1.8,true)
		P.glyph(b,"replay" if host.finished else ("play" if host.paused else "pause"),p,P.DARK)
	else:P.glyph(b,id,p,color)
