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
const FRAME:=Rect2(305,686,830,108)
const TAB:=Rect2(597,778,246,31)
const RECORD:=Rect2(970,96,146,38)
# Keep the folded player just above the labelled return button. During a
# replay the status line and the central guardian meter stay unobstructed.
const DIVE_TAB:=Rect2(90,688,224,31)
const DIVE_RAISE:=100.
const BOSS_FILL:=Color("ff5a52")
const BOSS_RIM:=Color("ffe08c")
const ELITE_FILL:=Color("ffb84d")
const ELITE_RIM:=Color("fff0c8")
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
var marker_chip:Button
var _selected_marker:Dictionary={}
var _marker_banner_timer:=0.


func setup(controller)->void:
	host=controller
	mouse_filter=MOUSE_FILTER_IGNORE
	bar=UI.layer(self,FRAME,true)
	bar.name="Player"
	Ink.backplate(bar,Rect2(Vector2.ZERO,FRAME.size),.95)
	meter=Ink.key(bar,Rect2(20,72,790,32),_seek,"点击进度条跳到所在段或首领标记",_meter)
	meter.name="Seek"
	for spec in [["previous",13,55,"上一段    ←"],["play",72,62,"暂停或继续    空格"],
			["next",139,55,"下一段    →"],["replay",203,57,"从头重播    R"],
			["speed",567,92,"切换倍速    + 或 −"],["leave",676,137,"退出回放    Esc"]]:
		var id:String=spec[0]
		var b:=Ink.key(bar,Rect2(spec[1],6,spec[2],64),_command.bind(id),spec[3],_paint_key.bind(id))
		b.name=id.capitalize()
		keys[id]=b
	cuts=Cuts.new()
	UI.place(self,cuts,Rect2(426,236,577,443),MOUSE_FILTER_STOP)
	cuts.hide()
	chooser=Ink.key(bar,Rect2(265,6,291,64),cuts.toggle,"选择章节",_choose_draw)
	chooser.name="Chapters"
	caption=L.label(chooser,"",12,1,247,34,20,Ink.White)
	caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	reading=L.label(chooser,"",12,32,269,32,18,Ink.Aqua)
	marker_chip=Ink.key(self,Rect2(520,FRAME.position.y-38,400,32),jump_next_marker,"跳转到首领 / 精英战    M",_paint_marker_chip)
	marker_chip.name="MarkerChip"
	marker_chip.hide()
	tab=Ink.key(self,TAB,_expand,"回放控制台",_paint_tab)
	record=Ink.key(self,RECORD,Game.menu_requested.emit.bind("replays"),"打开录像舱    F8",_paint_record)
	tab.name="PlayerTab"
	record.name="Recording"
	bar.hide()
	tab.hide()
	record.hide()
	status=L.label(self,"",307,620,826,50,22,Ink.Pink,UI.CENTER)
	status.hide()
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART


func owns_pointer(viewport_position:Vector2)->bool:
	var p:=get_global_transform_with_canvas().affine_inverse()*viewport_position
	for node in [bar,tab,record,cuts,marker_chip]:
		if node.is_visible_in_tree() and node.get_rect().has_point(p):return true
	return false


func _expand()->void:
	delay=2.25
	_layout()


func _layout()->void:
	var full:bool=active and (host.finished or host.paused or delay>0. or cuts.visible)
	bar.visible=full
	tab.visible=active and not full
	var show_chip:bool=full and not cuts.visible and is_instance_valid(cuts) and not cuts.markers.is_empty()
	if is_instance_valid(marker_chip):
		marker_chip.visible=show_chip
	status.visible=full and not status.text.is_empty()


func _process(dt:float)->void:
	if not is_visible_in_tree() or not active:return
	if _marker_banner_timer>0.:
		_marker_banner_timer=maxf(0.,_marker_banner_timer-dt)
		if _marker_banner_timer<=0.:_selected_marker={}
		if is_instance_valid(marker_chip):marker_chip.queue_redraw()
	var point:=get_local_mouse_position()
	var hover_zone:=bar.get_rect().grow(15.)
	if is_instance_valid(marker_chip) and marker_chip.visible:
		hover_zone=hover_zone.merge(marker_chip.get_rect().grow(6.))
	if hover_zone.has_point(point) and (bar.visible or tab.position==TAB.position):delay=1.1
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
		if is_instance_valid(marker_chip):marker_chip.hide()
		_selected_marker={}
		_marker_banner_timer=0.
		last_state=[]
		return
	if not was:
		cuts.reset(host)
		_selected_marker={}
		_marker_banner_timer=0.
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
		if is_instance_valid(marker_chip):
			marker_chip.position.y=bar.position.y-38.
		status.position.y=bar.position.y-(92. if not cuts.markers.is_empty() else 62.)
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
	if is_instance_valid(marker_chip) and marker_chip.visible:
		marker_chip.queue_redraw()
	meter.queue_redraw()


func _jump_marker(m:Dictionary)->void:
	if m.is_empty() or not active:return
	delay=2.5
	cuts.hide()
	_selected_marker=m
	_marker_banner_timer=4.0
	if host.has_method("jump_to_tick"):
		host.jump_to_tick(int(m.part),int(m.tick))
	else:
		host.jump(int(m.part))
	if is_instance_valid(marker_chip):marker_chip.queue_redraw()
	meter.queue_redraw()


func jump_next_marker()->void:
	if not active or not is_instance_valid(cuts) or cuts.markers.is_empty():return
	var m:=cuts.next_marker(int(host.position_ticks))
	_jump_marker(m)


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
	var frac:=(meter.get_local_mouse_position().x-3.)/(meter.size.x-6.)
	var hit:=cuts.marker_near(frac)
	if not hit.is_empty():
		_jump_marker(hit)
		return
	var i:=cuts.pick(frac)
	if i>=0:host.jump(i)


func _meter(c:Control)->void:
	var total:int=maxi(1,host.info.get("total",1))
	var width:=c.size.x-6
	var rail_y:=20.0
	var filled:=width*clampf(host.position_ticks/float(total),0.,1.)
	c.draw_rect(Rect2(3,rail_y-1.5,width,3),Color("d4bc92"))
	if filled>0.:c.draw_rect(Rect2(3,rail_y-1.5,filled,3),Ink.Aqua)
	for fraction in cuts.ticks:
		var x:=3.+width*fraction
		c.draw_rect(Rect2(x,rail_y-3.5,1.5,7),L.BLUE)
	# Boss & Elite timeline markers rising crisply above the scrub rail
	for m in cuts.markers:
		var mx:=3.+width*clampf(float(m.abs_tick)/float(total),0.,1.)
		if str(m.kind)=="boss":
			c.draw_line(Vector2(mx,10.5),Vector2(mx,rail_y),BOSS_RIM,1.8,true)
			var p:=Vector2(mx,10.0)
			L._diamond(c,p,7.2,BOSS_RIM)
			L._diamond(c,p,5.2,BOSS_FILL)
			# Mini 3-point gold crown crest above crimson boss diamond
			c.draw_polyline(PackedVector2Array([
				Vector2(mx-4.2,3.4),Vector2(mx-2.2,1.2),Vector2(mx,2.9),
				Vector2(mx+2.2,1.2),Vector2(mx+4.2,3.4)]),BOSS_RIM,1.5,true)
		else:
			c.draw_line(Vector2(mx,12.0),Vector2(mx,rail_y),ELITE_RIM,1.4,true)
			var p:=Vector2(mx,11.5)
			L._diamond(c,p,6.0,ELITE_RIM)
			L._diamond(c,p,4.4,ELITE_FILL)
			c.draw_circle(p,1.6,Color("8e48d6"))
	if meter.is_hovered():
		var frac:=(meter.get_local_mouse_position().x-3.)/width
		var hit:=cuts.marker_near(frac)
		if not hit.is_empty():
			var hx:=3.+width*clampf(float(hit.abs_tick)/float(total),0.,1.)
			c.draw_arc(Vector2(hx,10.5),8.5,0.,TAU,20,BOSS_RIM if str(hit.kind)=="boss" else ELITE_RIM,1.6,true)
		else:
			var i:=cuts.pick(frac)
			if i>=0:L._diamond(c,Vector2(3+width*cuts.offsets[i]/total,rail_y),6.,Ink.White)
	L._diamond(c,Vector2(3+filled,rail_y),5.,Ink.Gold)


func _paint_marker_chip(b:Button)->void:
	if not b.visible or not is_instance_valid(cuts) or cuts.markers.is_empty():return
	var shown:Dictionary=_selected_marker if (_marker_banner_timer>0. and not _selected_marker.is_empty()) else cuts.active_marker(int(host.position_ticks))
	var hot:=b.is_hovered()
	var is_boss:=not shown.is_empty() and str(shown.kind)=="boss"
	var accent:=BOSS_FILL if is_boss else (ELITE_FILL if not shown.is_empty() else Ink.Gold)
	var rim:=Color("b63a2e") if is_boss else (Color("b87314") if not shown.is_empty() else Color("7d5830"))
	var bg:=Color("fff6e3f8") if hot else Color("faf1dcf2")
	b.draw_style_box(UI.box(bg,rim,11,2 if (hot or not shown.is_empty()) else 1),Rect2(Vector2.ZERO,b.size))
	var text:=""
	if not shown.is_empty():
		var prefix:="⚔ " if is_boss else "★ "
		text=prefix+str(shown.label)+"  ·  "+Shelf.duration(int(shown.abs_tick))
	else:
		var boss_n:=0
		var elite_n:=0
		for m in cuts.markers:
			if str(m.kind)=="boss":boss_n+=1
			else:elite_n+=1
		var parts:Array[String]=[]
		if boss_n>0:parts.append("⚔ 首领 %d"%boss_n)
		if elite_n>0:parts.append("★ 精英 %d"%elite_n)
		text="  ".join(parts)+"   ▸ 跳转"
	var p:=Vector2(18.0,b.size.y*0.5)
	L._diamond(b,p,6.2,BOSS_RIM if is_boss else ELITE_RIM)
	L._diamond(b,p,4.4,accent)
	Ink.text(b,Vector2(32,22),text,16,Color("8f2018") if is_boss else Ink.White,b.size.x-44,UI.CENTER,false)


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
