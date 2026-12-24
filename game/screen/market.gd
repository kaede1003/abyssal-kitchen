extends Control
## Stylized merchant & vending machine console with strict per-round finite stock.
signal closed
signal changed
const Ink=preload("res://game/ui/breeze.gd")
const UI=preload("res://game/ui/ui.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Cast=preload("res://game/art/cast.gd")
const Stand=preload("res://game/art/shop_art.gd")
const Sales=preload("res://game/world/bazaar.gd")
const Gem=preload("res://game/world/gems.gd")
const Outfit=preload("res://game/core/outfit.gd")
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


static func apply_expedition_stock(site:Dictionary)->void:
	if site.is_empty() or not bool(site.get("surface",false)):return
	if int(site.get("kind",-1))!=10:return
	var bit_lv:=Outfit.level(Game.s,"bit")
	var extra:=3 if bit_lv>=5 else (2 if bit_lv>=3 else 0)
	if extra<=0:return
	var cur_day:=int(site.get("day",Game.s.day))
	var prev_day:=int(site.get("supply_boost_day",-1))
	var prev_extra:=int(site.get("supply_boost_extra",0)) if prev_day==cur_day else 0
	var delta:=extra-prev_extra
	if delta<=0:return
	var sold_map:Dictionary=site.get("sold",{})
	for id in ["med","air"]:
		sold_map[id]=int(sold_map.get(id,0))-delta
	site["sold"]=sold_map
	site["supply_boost_day"]=cur_day
	site["supply_boost_extra"]=extra


func setup(d,site:Dictionary)->void:
	dive=d
	shop=site
	on_surface=bool(shop.get("surface",false))
	if on_surface:
		apply_expedition_stock(shop)
	var k:=int(shop.get("kind",6))
	stand_kind=(4 if k==10 else 6) if on_surface else clampi(k,0,Stand.PAINT.size()-1)
	heading=str(shop.get("name","商贩"))
	if on_surface:
		var sx:=roundi(float(shop.get("x",0)))
		caption=str(shop.get("zone","地表驿站"))+"  "+("%s %d m"%["西" if sx<0 else "东",absi(sx)] if sx!=0 else "着陆坡")
	else:
		caption="%s %d m  深 %d m"%["西" if int(shop.get("x",0))<0 else "东",absi(int(shop.get("x",0))),Game.depth_meters(int(shop.get("y",0)))]
	if dive:closed.connect(dive.show_card.bind(""))

func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	Dial.key(self,"close",Rect2(1332,26,64,64),closed.emit,"关闭  Esc","","plain",1.25)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	UI.place(self,scroll,Rect2(666,204,704,524),Control.MOUSE_FILTER_PASS)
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
	var bg:=Color("fff6e3fa") if active and not b.disabled else (Color("f5e9cff0") if not b.disabled else Color("e6d7b8cc"))
	var border:=Ink.Gold if active and not b.disabled else Color("8b694055")
	b.draw_style_box(UI.box(bg,border,9,2 if active and not b.disabled else 1),Rect2(0,0,w,h))
	if active and not b.disabled:
		b.draw_rect(Rect2(2,10,3,h-20),Ink.Gold)
	var pos:=Vector2(38,h*0.5)
	b.draw_style_box(UI.box(Color("faf1dc"),Color("8b694066"),7,1),Rect2(12,10,52,52))
	if r.id in Gem.IDS:Gem.icon(b,pos,r.id,42)
	else:Cast.item(b,pos,r.icon,3.2)
	var label:String=r.label
	if r.qty>1 and r.id not in Sales.FAVOURS:label+=" ×%d"%r.qty
	var title_col:=Ink.White if not b.disabled else Ink.Fog
	Ink.text(b,Vector2(78,30),label,22,title_col,210,HORIZONTAL_ALIGNMENT_LEFT,false)
	var stamp:="余 %d"%r.left if r.left>0 else "售罄"
	if r.id in Gem.IDS and r.left>0:
		stamp="需击败"+Game.bounty(Gem.DEEDS[r.id]).get_slice(" ",0) if not Gem.unlocked(Game.s,r.id) else "限购 1"
	elif not r.reason.is_empty() and r.left>0:
		stamp=r.reason
	var pill_col:=Ink.Pink if sold_out else (Ink.Aqua if r.reason.is_empty() else Ink.Gold)
	Ink.pill(b,Rect2(78,39,116,24),stamp,pill_col,14)
	Ink.text(b,Vector2(292,44),r.stock,18,Ink.Fog,112,UI.CENTER,false)
	var price_col:=Ink.Gold if r.reason.is_empty() else Ink.Fog
	if r.fee>0:
		Cast.item(b,Vector2(422,h*0.5),r.token,2.0)
		Ink.text(b,Vector2(440,44),"×%d"%r.fee,19,price_col,52,HORIZONTAL_ALIGNMENT_LEFT,false)
	if r.cost>0:
		Cast.item(b,Vector2(512,h*0.5),"coin",2.1)
		Ink.text(b,Vector2(532,44),str(r.cost),22,price_col,72,HORIZONTAL_ALIGNMENT_LEFT,false)
	if b.disabled:
		Ink.pill(b,Rect2(w-84,21,70,30),"已罄" if sold_out else "不可",Color("7d684f"),15)
	else:
		Ink.pill(b,Rect2(w-84,21,70,30),"购入",Ink.Gold if active else Ink.Aqua,16)

func _draw()->void:
	draw_rect(UI.RECT,Color("160e07dc"))
	Ink.console_frame(self,Rect2(44,18,1352,78),0.96,Stand.PAINT[stand_kind])
	Cast.item(self,Vector2(1118,57),"coin",3.1)
	Ink.text(self,Vector2(1152,66),str(Game.s.credits),26,Ink.Gold,160)
	Ink.text(self,Vector2(420,56),heading,28,Ink.White,540,UI.CENTER)
	Ink.text(self,Vector2(420,82),caption,16,Ink.Aqua,540,UI.CENTER)
	Ink.console_frame(self,Rect2(44,114,572,650),0.95,Stand.PAINT[stand_kind])
	var vid:String=str(shop.get("visitor_id",""))
	if on_surface and not vid.is_empty():
		var VisitorLive2D = preload("res://game/art/visitor_live2d.gd")
		var p_rect := Rect2(84, 148, 492, 434)
		var v_act := "greet" if reveal > 0.0 else "talk"
		VisitorLive2D.draw_portrait(self, vid, p_rect, v_act, clock)
		var v_name := str(shop.get("visitor_name", heading))
		var banter := "谢啦主厨，常来光顾！" if reveal > 0.0 else ("看看「%s」？品质包你满意！" % str(quotes[index].label) if index >= 0 and index < quotes.size() and not quotes[index].is_empty() else "今天刚到的货，随便挑！")
		draw_style_box(UI.box(Color("faf1dcfa"), Color("7d583088"), 10, 1), Rect2(84, 600, 492, 134))
		Ink.text(self, Vector2(104, 634), v_name, 19, Ink.Gold, 452, HORIZONTAL_ALIGNMENT_LEFT, false)
		draw_multiline_string(UI.FONT, Vector2(104, 668), L10n.t(banter), HORIZONTAL_ALIGNMENT_LEFT, 452.0, 18, 3, Ink.White)
	else:
		for i in 8:draw_circle(Vector2(330,412),250-24*i,Color(Stand.PAINT[stand_kind],.022))
		var factor:=3.05 if stand_kind not in [0,2,5] else 3.15
		art.draw(self,Vector2(330,636),stand_kind,clock,factor)
	if reveal>0:
		Ink.pill(self,Rect2(130,544,400,40),last,Ink.Gold,19)
	elif dive:
		Cast.item(self,Vector2(170,704),"heart",2.1)
		Ink.text(self,Vector2(196,712),"%d / %d"%[ceili(dive.hp),dive.hp_max],19,Ink.White,124)
		Cast.item(self,Vector2(360,704),"air",2.1)
		Ink.text(self,Vector2(384,712),"%d s"%ceili(dive.oxygen),19,Ink.Aqua,124)
	Ink.console_frame(self,Rect2(638,114,758,650),0.96,Ink.Gold)
	Ink.text(self,Vector2(670,156),"今日货架",24,Ink.Gold,260,HORIZONTAL_ALIGNMENT_LEFT,false)
	draw_line(Vector2(666,174),Vector2(1366,174),Color("7d583055"),1.2)
	Ink.text(self,Vector2(674,195),"物品",16,Ink.Fog,220,HORIZONTAL_ALIGNMENT_LEFT,false)
	Ink.text(self,Vector2(958,195),"持有",16,Ink.Fog,110,UI.CENTER,false)
	Ink.text(self,Vector2(1134,195),"价格",16,Ink.Fog,120,UI.CENTER,false)
	var reason:String=quotes[index].reason if index>=0 and index<quotes.size() else ""
	if not reason.is_empty():
		Ink.text(self,Vector2(674,748),reason,16,Ink.Pink,686,UI.RIGHT,false)
