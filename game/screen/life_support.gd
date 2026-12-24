extends Control
## One shared socket. The projection previews a path independently of what
## the chef wears. Only the two explicit actions may change the save.
signal closed
signal protection
const Support=preload("res://game/core/life_support.gd")
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const L=preload("res://game/ui/ledger.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Cast=preload("res://game/art/cast.gd")
const COLORS:=[Color("16695e"),Color("9a520d"),Color("b43c26")]
const RANKS:=["未制作","一阶","二阶"]
const ROUTES:=["遗迹调律","深层料理","狩猎战利品"]
const STEEL:=Color("8d6d48")
const DEEP:=Color("3b2715")
var selected:=0
var clock:=0.
var flash:=0.
var station:Control
var details:Control
var buttons:Array[Button]=[]
var build_button:Button
var equip_button:Button
var from_bench:=false


func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	selected=maxi(0,Support.slot(Game.s))
	L.shade(self,885,925,.24)
	Ink.backplate(self,Rect2(38,34,1364,84),.94,false)
	L.label(self,"战备",102,43,170,66,36,Ink.Gold)
	UI.icon(self,"blade",Vector2(69,76),4.1)
	Dial.key(self,"close",Rect2(1328,44,57,59),handle_back,
		"返回防护台    Esc" if from_bench else "返回营地    Esc","","plain",1.22)
	station=UI.layer(self,Rect2(0,122,683,418))
	var skin:=ShaderMaterial.new()
	skin.shader=preload("res://game/art/pixel_crisp.gdshader")
	station.material=skin
	station.draw.connect(_display)
	Ink.backplate(self,Rect2(683,135,697,612),.95)
	details=UI.layer(self)
	for i in 3:
		var b:=Ink.key(self,Rect2(58+202*i,536,196,203),_select.bind(i),Support.NAMES[i],_module.bind(i))
		b.name="Module"+str(i)
		buttons.append(b)
	_refresh()


func _process(dt:float)->void:
	if not Game.settings.motion:return
	clock+=dt
	flash=maxf(0.,flash-dt)
	station.queue_redraw()


func handle_back()->bool:
	if from_bench:protection.emit()
	else:closed.emit()
	return true


func key_pressed(code:Key)->void:
	match code:
		KEY_LEFT,KEY_UP,KEY_Q:_select(posmod(selected-1,3))
		KEY_RIGHT,KEY_DOWN,KEY_E:_select((selected+1)%3)
		KEY_X:_toggle()
		KEY_ENTER,KEY_KP_ENTER:
			if not is_instance_valid(build_button):_toggle()
			elif not build_button.disabled:_build()
		KEY_6,KEY_BACKSPACE:handle_back()
		KEY_U:protection.emit()


func _select(i:int)->void:
	if i==selected:return
	selected=i
	_refresh()


func _build()->void:
	if not Support.build(Game,selected):
		Sound.fx("deny")
	else:flash=.5
	_refresh()


func _toggle()->void:
	if Support.rank(Game.s,selected)==0:return
	if not Support.equip(Game,-1 if Support.slot(Game.s)==selected else selected):
		Sound.fx("deny")
	else:flash=.34
	_refresh()


func _display()->void:
	var c:=station
	var t:=clock
	var active:=Support.slot(Game.s)
	var equipped:=active>=0
	var tint:Color=COLORS[active] if equipped else Color("8a6a44")
	var pad_tint:Color=COLORS[selected] if equipped else Color("8a6a44")
	var floor_at:=Vector2(323,331)
	var center:=Vector2(475,166)
	var sheen:=flash*2. if Game.settings.motion else 0.
	L._glow(c,Vector2(319,203),287,Color("1a1109",0.52))
	L._glow(c,Vector2(286,236),169,Color(pad_tint,.18 if equipped else .09))
	# Inspection lift and shared battle-kit socket circuit in antique brass & warm parchment
	c.draw_set_transform(floor_at,0.,Vector2(1,.24))
	for part in [[39.,Color("2c1d10")],[25.,Color("7a5832")],[17.,Color("b89660")],[0.,Color("efe0be")]]:
		c.draw_circle(Vector2(0,part[0]),201,part[1],true,-1,true)
	c.draw_arc(Vector2.ZERO,189,0.,TAU,96,pad_tint,4.,true)
	for j in 8:
		var a:=j*PI/4.+t*(.23 if equipped else .06)
		c.draw_arc(Vector2.ZERO,169,a,a+.34,14,Color(pad_tint,.55 if equipped else .28),6.,true)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	# Power cable: antique sepia brass line, energized with gliding beads when equipped
	var wire:=PackedVector2Array([Vector2(411,330),Vector2(446,330),Vector2(475,301),center])
	c.draw_polyline(wire,Color(DEEP,.84),7.)
	c.draw_polyline(wire,Color(tint,.78 if equipped else .36),2.2)
	if equipped:
		for k in 2:
			var a:=fposmod(t*.97+k*.5,1.)
			var bead:=Vector2(475,301-a*42.)
			L._diamond(c,bead,3.8,Color("f4ca72",sin(a*PI)))
	for k in 6:
		var p:=Vector2(180+52*k,358+floorf(15.*sin(k*PI/5.)))
		c.draw_rect(Rect2(p-Vector2(10,3),Vector2(20,6)),DEEP)
		c.draw_rect(Rect2(p-Vector2(8,2),Vector2(16,3)),Color(pad_tint,(.72+.25*sin(t*1.8-k)) if equipped else .32))
	L._glow(c,Vector2(260,336),97,Color(pad_tint,.16))
	c.draw_set_transform(Vector2(260,338),0.,Vector2(1,.19))
	c.draw_circle(Vector2.ZERO,62,Color("24160bb8"),true,-1,true)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	Cast.chef(c,Vector2(260,337),t,1,"idle","none",7.9)
	# Central Battle Kit Socket: strictly EMPTY when unequipped, illuminated with equipped module when active!
	if equipped:
		L._glow(c,center,176,Color(tint,.28+sheen*.24))
		c.draw_circle(center,94,Color("f7ecd3f4"),true,-1,true)
		c.draw_arc(center,92,0.,TAU,86,Color(tint,.85),2.6,true)
		for k in 3:
			var offset:=TAU*k/3.+t*.23
			c.draw_arc(center,103,offset,offset+1.31,26,tint,2.4,true)
			L._diamond(c,center+Vector2.from_angle(offset)*103,5,tint)
		for k in 10:
			var progress:=fposmod(t*.38+k*.71,1.)
			var pos:=Vector2(475+sin(k*2.4)*65.,317-progress*86)
			L._diamond(c,pos,2.+k%2,Color(tint,sin(PI*progress)*.82))
		if sheen>0.:
			c.draw_arc(center,109+(1.-sheen)*56.,0.,TAU,72,Color(tint,sheen*.7),3.,true)
		Cast.item(c,center+Vector2(0,roundf(sin(2.3*t)*4.)),Support.ICONS[active],10.7)
	else:
		c.draw_circle(center,94,Color("f2e4c6f2"),true,-1,true)
		c.draw_arc(center,92,0.,TAU,86,Color("7d5830"),2.2,true)
		for k in 12:
			var a0:=TAU*float(k)/12.0
			c.draw_arc(center,72,a0,a0+0.30,10,Color("8d6d48",0.72),1.8,true)
		c.draw_circle(center,36,Color("e5d3ae"),true,-1,true)
		c.draw_arc(center,36,0.,TAU,32,Color("7d5830",0.7),1.4,true)
		Ink.text(c,Vector2(center.x-68,center.y+8),"未装配",20,Ink.Fog,136,UI.CENTER)


func _module(b:Button,i:int)->void:
	var on:=i==selected
	var hot:=b.is_hovered()
	var rank:=Support.rank(Game.s,i)
	var active:=Support.slot(Game.s)==i
	var tone:Color=COLORS[i]
	var card:=Rect2(2,2,b.size.x-4,b.size.y-4)
	var bg:=Color("faf1dcfa") if on else (Color("f4e6c7f6") if hot else Color("eddcb9ee"))
	var rim:=tone if on else (Color("9a6f3d") if hot else Color("7d5830b8"))
	b.draw_style_box(UI.box(bg,rim,12,2 if on else 1),card)
	var p:=Vector2(98,55 if not hot else 52)
	if on or hot:L._glow(b,p,62,Color(tone,.20))
	b.draw_circle(p,44,Color("f9f0db"),true,-1,true)
	b.draw_arc(p,46,0.,TAU,44,tone if on else STEEL,2.2 if on else 1.2,true)
	if on:
		b.draw_arc(p,52,PI*1.15,PI*1.85,24,tone,2.,true)
		L._diamond(b,p-Vector2(0,52),5,tone)
	Cast.item(b,p,Support.ICONS[i],6.5 if on else 5.55)
	Ink.text(b,Vector2(10,138),Support.NAMES[i],23,tone if on or hot else Ink.White,176,UI.CENTER)
	Ink.text(b,Vector2(10,174),RANKS[rank]+("  使用中" if active else ""),19,
		Ink.Aqua if active else Ink.Fog,176,UI.CENTER)
	if on:
		b.draw_line(Vector2(35,193),Vector2(161,193),tone,2.2)
		L._diamond(b,Vector2(98,193),5,tone)


func _refresh()->void:
	UI.clear(details)
	equip_button=null
	build_button=null
	station.queue_redraw()
	var rank:=Support.rank(Game.s,selected)
	var active:=Support.slot(Game.s)
	var tone:Color=COLORS[selected]
	var word:String="战备槽空闲" if active<0 else "使用中  "+Support.NAMES[active]+" "+RANKS[Support.rank(Game.s,active)]
	var socket:=L.label(details,word,295,47,420,62,22,Ink.Aqua if active>=0 else Ink.Fog)
	socket.name="Socket"
	UI.tip(socket,"任一时刻只装一件。切换免费，保留所有已制作的战备。")
	UI.icon(details,"coin",Vector2(1100,76),3.3)
	L.label(details,str(Game.s.credits),1134,48,175,58,26 if Game.s.credits<100000000 else 20,Ink.Gold)
	for i in 3:
		var hint:String=Support.NAMES[i]+"    ← →\n"+Support.tip(i,maxi(1,Support.rank(Game.s,i)))
		UI.tip(buttons[i],hint)
		buttons[i].queue_redraw()
	UI.tip(station,Support.tip(selected,maxi(1,rank)))
	L.label(details,Support.NAMES[selected],730,158,300,61,34,tone)
	L.label(details,ROUTES[selected],1056,166,273,49,21,Ink.Fog,UI.RIGHT)
	L.rule(details,730,231,596)
	for tier in [1,2]:
		var y:int=241+69*(tier-1)
		var phase:String=RANKS[tier]
		var tint:Color=tone if rank==tier else (Ink.Gold if rank+1==tier else Ink.Fog)
		if rank==tier:phase="当前 "+phase
		elif tier==2:phase="改装二阶"
		elif rank==0:phase="制作一阶"
		var effect:=L.label(details,phase,730,y,128,60,21,tint)
		var summary:=L.para(details,Support.describe(selected,tier),Rect2(892,y,456,60),22,Ink.White if tier<=rank+1 else Ink.Fog)
		summary.name="Effect"+str(tier)
		UI.tip(effect,Support.tip(selected,tier))
		UI.tip(summary,Support.tip(selected,tier))
	L.rule(details,730,392,596)
	if rank<2:_recipe(rank,tone)
	else:
		UI.icon(details,"achievement",Vector2(1031,478),6.8)
		L.label(details,"改装完成",795,527,470,64,26,Ink.Gold,UI.CENTER)
	if rank:
		var on:=selected==active
		var hint:="卸下战备    X" if on else "免费装配    X\n替换当前战备，保留其他装备。"
		var label:="卸下" if on else "装配"
		if rank==2:
			hint+="\nEnter"
			equip_button=L.action(details,"Switch",Rect2(899,636,267,72),Support.ICONS[selected],label,_toggle,hint)
		else:
			equip_button=L.link(details,"Switch",Rect2(729,644,228,58),Support.ICONS[selected],label,_toggle,hint,tone,24)


func _recipe(rank:int,_tone:Color)->void:
	var need:=Support.need(Game.s,selected)
	var bill:=Support.cost(Game.s,selected)
	var ready:=need.is_empty() and Game.has(bill)
	var level:="制作" if rank==0 else "改装"
	var hint:=level+"并装配    Enter"
	var caption:=level+"并装配"
	if not need.is_empty():
		hint=need
		caption="未得图纸"
	elif not ready:
		hint="还缺 "+Game.cost_text(bill,true)
		caption="材料不足" if Game.s.credits>=bill.credits else "星币不足"
	var k:=0
	for item in bill:
		var x:=729+204*k
		var amount:int=bill[item]
		var missing:=maxi(0,amount-Game.count(item))
		var caption_item:String=str(amount)+" 星币" if item=="credits" else Game.item_name(item)+" ×"+str(amount)
		var icon:=UI.icon(details,item,Vector2(x+20,484),3.15)
		var title:=L.label(details,caption_item,x+51,438,147,57,22,Ink.White)
		var status:=L.label(details,"还缺 "+str(missing) if missing else "已备齐",x+51,486,148,33,19,Ink.Pink if missing else Ink.Aqua)
		var tooltip:=caption_item+"  持有 "+str(Game.count(item))
		if item!="credits":tooltip+="\n"+Game.item_tip(item)
		for node in [icon,title,status]:UI.tip(node,tooltip)
		k+=1
	if not need.is_empty():
		var req_line := L.para(details, L10n.t("解锁条件") + " · " + L10n.t(need), Rect2(729, 558, 600, 52), 18, Ink.Gold)
		req_line.name = "UnlockRequirement"
		UI.tip(req_line, need)
	build_button=L.action(details,"Build",Rect2(1057,637,277,75),"repair",caption,_build,hint,ready)
