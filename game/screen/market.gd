extends Control
## Stylized merchant & vending machine console with strict per-round finite stock.
signal closed
signal changed
signal open_specials
const Ink=preload("res://game/ui/breeze.gd")
const UI=preload("res://game/ui/ui.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Cast=preload("res://game/art/cast.gd")
const Stand=preload("res://game/art/shop_art.gd")
const Sales=preload("res://game/world/bazaar.gd")
const Gem=preload("res://game/world/gems.gd")
var dive
var shop:Dictionary={}
var art:=Stand.new()
var stand_kind:=6
var on_surface:=false
var caption:=""
var heading:=""
var clock:=0.0
var reveal:=0.0
var last:=""
var index:=-1
var buttons:Array[Button]=[]
var quotes:Array[Dictionary]=[]

func setup(d,site:Dictionary)->void:
	dive=d
	shop=site
	on_surface=bool(shop.get("surface",false))
	var k:=int(shop.get("kind",6))
	stand_kind=(4 if k==10 else 6) if on_surface else clampi(k,0,Stand.PAINT.size()-1)
	heading=str(shop.get("name","商贩"))
	if on_surface:
		var sx:=roundi(float(shop.get("x",0)))
		caption=str(shop.get("zone","地表驿站"))+"  "+("%s %d m"%["西" if sx<0 else "东",absi(sx)] if sx!=0 else "着陆坡")
	else:
		caption="%s %d m  深 %d m"%["西" if int(shop.get("x",0))<0 else "东",absi(int(shop.get("x",0))),int(shop.get("y",0))]
	if dive:closed.connect(dive.show_card.bind(""))

func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var back:=Ink.link(self,Rect2(56,28,280,58),"","‹  "+("返回地表" if on_surface else "回到洞窟"),closed.emit,"返回  Esc",Ink.Fog,23)
	back.name="Back"
	if on_surface:
		var sp_btn:=Ink.link(self,Rect2(878,32,212,50),"dinner","私房菜与常客 ›",open_specials.emit,"查看常客留席与私房菜预约",Ink.Gold,18)
		sp_btn.name="OpenSpecials"
	Dial.key(self,"close",Rect2(1332,26,64,64),closed.emit,"关闭  Esc","","plain",1.25)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	UI.place(self,scroll,Rect2(666,204,704,492),Control.MOUSE_FILTER_PASS)
	var list:=VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",8)
	scroll.add_child(list)
	var order:=Sales.ids(shop)
	for j in order.size():
		var id:String=order[j]
		var b:=Button.new()
		b.flat=true
		b.focus_mode=Control.FOCUS_NONE
		b.custom_minimum_size=Vector2(688,72)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.name=("Ammo_" if id in Sales.Mag.ORDERS else "Supply_")+id
		b.pressed.connect(_buy.bind(j))
		b.draw.connect(_draw_row.bind(b,j))
		b.mouse_entered.connect(_focus.bind(j))
		b.mouse_exited.connect(_blur.bind(j))
		list.add_child(b)
		buttons.append(b)
		quotes.append({})
	_refresh()

func _refresh()->void:
	var order:=Sales.ids(shop)
	for i in order.size():
		var row:=Sales.quote(dive,shop,order[i])
		var b:=buttons[i]
		quotes[i]=row
		b.disabled=not row.reason.is_empty()
		b.accessibility_name=row.label
		b.mouse_default_cursor_shape=CURSOR_ARROW if b.disabled else CURSOR_POINTING_HAND
		var tip_text:String=row.tip
		if b.disabled:tip_text+="\n"+row.reason
		tip_text+="\n本回合限量供应，次日补货"
		UI.tip(b,tip_text)
		b.queue_redraw()
	queue_redraw()

func _buy(i:int)->void:
	if i<0 or i>=quotes.size():return
	var row:=quotes[i]
	if not Sales.buy(dive,shop,row.id):
		Sound.fx("deny")
		_refresh()
		return
	reveal=1.55
	last="购入  "+row.label+(" ×%d"%row.qty if row.qty>1 else "")
	if row.id in Sales.FAVOURS:
		last="回收铜矿  +24 星币" if row.id=="forge" else row.label+"  +%d"%row.qty
	_refresh()
	changed.emit()

func _focus(i:int)->void:
	index=i
	for b in buttons:b.queue_redraw()
	queue_redraw()

func _blur(i:int)->void:
	if i==index:_focus(-1)

func _unhandled_input(e:InputEvent)->void:
	if not e is InputEventKey or not e.pressed or e.echo:return
	match e.keycode:
		KEY_UP,KEY_W:
			if not buttons.is_empty():_focus(posmod(index-1 if index>=0 else -1,buttons.size()))
		KEY_DOWN,KEY_S:
			if not buttons.is_empty():_focus(posmod(index+1,buttons.size()))
		KEY_ENTER,KEY_SPACE:
			if index>=0:_buy(index)
		KEY_E:
			get_viewport().set_input_as_handled()
			closed.emit()
			return
		_:return
	get_viewport().set_input_as_handled()

func _process(dt:float)->void:
	if Game.settings.motion:
		clock+=dt
		queue_redraw()
	if reveal>0:
		reveal=maxf(0,reveal-dt)
		queue_redraw()

func _draw_row(b:Button,i:int)->void:
	if i>=quotes.size() or quotes[i].is_empty():return
	var r:=quotes[i]
	var w:=b.size.x
	var h:=b.size.y
	var active:=i==index or b.is_hovered()
	var sold_out:=int(r.get("left",0))<=0
	var bg:=Color("1b3048e8") if active and not b.disabled else (Color("121e2ec8") if not b.disabled else Color("0d1522aa"))
	b.draw_rect(Rect2(0,0,w,h),bg)
	var border:=Color("f0b75e99") if active and not b.disabled else (Color("5a849e66") if not b.disabled else Color("34465955"))
	b.draw_rect(Rect2(0,0,w,h),border,false,2.0 if active and not b.disabled else 1.2)
	if active and not b.disabled:
		b.draw_rect(Rect2(0,6,4,h-12),Ink.Gold)
	var pos:=Vector2(38,h*0.5)
	b.draw_rect(Rect2(12,10,52,52),Color("09131fd0"))
	b.draw_rect(Rect2(12,10,52,52),Color("4c749055"),false,1.2)
	if r.id in Gem.IDS:Gem.icon(b,pos,r.id,42)
	else:Cast.item(b,pos,r.icon,3.2)
	var label:String=r.label
	if r.qty>1 and r.id not in Sales.FAVOURS:label+=" ×%d"%r.qty
	var title_col:=Ink.White if not b.disabled else Ink.Fog
	Ink.text(b,Vector2(78,30),label,22,title_col,210,HORIZONTAL_ALIGNMENT_LEFT,false)
	# Stock quota pill
	var stamp:="余 %d 份"%r.left if r.left>0 else "本回合售罄"
	if r.id in Gem.IDS and r.left>0:
		stamp="需击败"+Game.bounty(Gem.DEEDS[r.id]).get_slice(" ",0) if not Gem.unlocked(Game.s,r.id) else "限购 1 颗"
	elif not r.reason.is_empty() and r.left>0:
		stamp=r.reason
	var pill_col:=Color("d96b6b") if sold_out else (Ink.Aqua if r.reason.is_empty() else Ink.Gold)
	Ink.pill(b,Rect2(78,39,132,24),stamp,pill_col,14)
	# Owned stock
	Ink.text(b,Vector2(292,44),r.stock,18,Ink.Fog,112,UI.CENTER,false)
	# Barter token + coin cost
	var price_col:=Ink.Gold if r.reason.is_empty() else Ink.Fog
	if r.fee>0:
		Cast.item(b,Vector2(422,h*0.5),r.token,2.0)
		Ink.text(b,Vector2(440,44),"×%d"%r.fee,19,price_col,52,HORIZONTAL_ALIGNMENT_LEFT,false)
	if r.cost>0:
		Cast.item(b,Vector2(512,h*0.5),"coin",2.1)
		Ink.text(b,Vector2(532,44),str(r.cost),22,price_col,72,HORIZONTAL_ALIGNMENT_LEFT,false)
	# Action badge
	if b.disabled:
		Ink.pill(b,Rect2(w-84,21,70,30),"已罄" if sold_out else "不可",Color("566b7d"),15)
	else:
		Ink.pill(b,Rect2(w-84,21,70,30),"购入",Ink.Gold if active else Ink.Aqua,16)

func _draw()->void:
	draw_rect(UI.RECT,Color("050e1de8"))
	# Subtle maritime diamond grid
	for i in range(0,1440,64):
		for j in range(96,790,64):
			var p:=Vector2(i+32*(j/64%2),j)
			draw_polyline(PackedVector2Array([p+Vector2(-28,0),p+Vector2(0,-28),p+Vector2(28,0),p+Vector2(0,28),p+Vector2(-28,0)]),Color("48719010"),1.5)
	# Header bar
	Ink.console_frame(self,Rect2(44,18,1352,78),0.92,Stand.PAINT[stand_kind])
	Cast.item(self,Vector2(1118,57),"coin",3.1)
	Ink.text(self,Vector2(1152,66),str(Game.s.credits),26,Ink.Gold,160)
	Ink.text(self,Vector2(420,56),heading,28,Ink.White,540,UI.CENTER)
	Ink.text(self,Vector2(420,82),caption,16,Ink.Aqua,540,UI.CENTER)
	# Left showcase console for Live2D caravan visitor (surface) or stall/vending art (cave)
	Ink.console_frame(self,Rect2(44,114,572,650),0.90,Stand.PAINT[stand_kind])
	var vid:String=str(shop.get("visitor_id",""))
	if on_surface and not vid.is_empty():
		var VisitorLive2D = preload("res://game/art/visitor_live2d.gd")
		var p_rect := Rect2(84, 148, 492, 444)
		var v_act := "greet" if reveal > 0.0 else "talk"
		VisitorLive2D.draw_portrait(self, vid, p_rect, v_act, clock)
		var v_name := str(shop.get("visitor_name", heading))
		Ink.text(self, Vector2(84, 632), v_name, 26, Ink.Gold, 492, UI.CENTER)
		Ink.text(self, Vector2(84, 662), "对话购物期间商队将停留等候", 16, Ink.Aqua, 492, UI.CENTER)
	else:
		for i in 8:draw_circle(Vector2(330,412),250-24*i,Color(Stand.PAINT[stand_kind],.022))
		var factor:=3.05 if stand_kind not in [0,2,5] else 3.15
		art.draw(self,Vector2(330,636),stand_kind,clock,factor)
	if reveal>0:
		Ink.pill(self,Rect2(130,686,400,44),last,Ink.Gold,20)
	elif dive:
		Cast.item(self,Vector2(170,704),"heart",2.1)
		Ink.text(self,Vector2(196,712),"%d / %d"%[ceili(dive.hp),dive.hp_max],19,Ink.White,124)
		Cast.item(self,Vector2(360,704),"air",2.1)
		Ink.text(self,Vector2(384,712),"%d s"%ceili(dive.oxygen),19,Ink.Aqua,124)
	else:
		Ink.text(self,Vector2(80,716),"限量特供  售完后本回合不再补货",17,Ink.Fog,500,UI.CENTER)
	# Right stock shelf console
	Ink.console_frame(self,Rect2(638,114,758,650),0.92,Ink.Gold)
	Ink.text(self,Vector2(670,156),"今日限量货架",24,Ink.Gold,260,HORIZONTAL_ALIGNMENT_LEFT,false)
	Ink.pill(self,Rect2(1206,134,158,30),"回合内不刷新",Ink.Aqua,15)
	draw_line(Vector2(666,174),Vector2(1366,174),Color("5f89a344"),1.5)
	Ink.text(self,Vector2(674,195),"物品与余量",16,Ink.Fog,220,HORIZONTAL_ALIGNMENT_LEFT,false)
	Ink.text(self,Vector2(958,195),"持有",16,Ink.Fog,110,UI.CENTER,false)
	Ink.text(self,Vector2(1134,195),"价格",16,Ink.Fog,120,UI.CENTER,false)
	draw_line(Vector2(666,706),Vector2(1366,706),Color("5f89a338"),1.5)
	var reason:String=quotes[index].reason if index>=0 and index<quotes.size() else ""
	var tail:String=reason if not reason.is_empty() else "本回合购完不再刷新，次日补货"
	Ink.text(self,Vector2(674,739),tail,17,Color("f0827a") if not reason.is_empty() else Ink.Fog,686,UI.RIGHT,false)
