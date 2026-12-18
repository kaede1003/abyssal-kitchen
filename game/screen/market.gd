extends Control
## Shared shop counter, paid controls, warm map lighting and a paper tally.
signal closed
signal changed
const Ink=preload("res://game/ui/breeze.gd")
const UI=preload("res://game/ui/ui.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Cast=preload("res://game/art/cast.gd")
const Stand=preload("res://game/art/shop_art.gd")
const Sales=preload("res://game/world/bazaar.gd")
const Gem=preload("res://game/world/gems.gd")
const PAPER:=Color("f7dfad")
const INK:=Color("382531")
const ROSE:=Color("9f423b")
const SKIP:=Color("87604d")
const TEAL:=Color("176160")
const LINE:=Color("ac75544b")
var dive
var shop:Dictionary={}
var art:=Stand.new()
var kind:=6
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
	kind=shop.get("kind",6)
	heading=shop.get("name","随船补给站")
	caption=Game.s.ship_name if shop.is_empty() else "%s %d   ·   深 %d m"%["西" if shop.x<0 else "东",absi(shop.x),shop.y]
	if dive:closed.connect(dive.show_card.bind(""))

func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var back:=Ink.link(self,Rect2(64,32,300,60),"","‹    "+("随船仓库" if shop.is_empty() else "回到洞窟"),closed.emit,"返回    Esc",Ink.Fog,24)
	back.name="Back"
	Dial.key(self,"close",Rect2(1320,29,70,72),closed.emit,"关闭    Esc","","plain",1.35)
	var order:=Sales.ids(shop)
	for j in order.size():
		var id:String=order[j]
		var top:=194+j*80+32*(6-order.size())
		var b:=Ink.key(self,Rect2(700,top,605,78),_buy.bind(j),"",_draw_row.bind(j))
		b.name=("Ammo_" if id in Sales.Mag.ORDERS else "Supply_")+id
		b.mouse_entered.connect(_focus.bind(j))
		b.mouse_exited.connect(_blur.bind(j))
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
		UI.tip(b,row.tip+("\n"+row.reason if b.disabled else "")+("\n次日补货" if row.left>=0 and dive else ""))
		b.queue_redraw()
	queue_redraw()

func _buy(i:int)->void:
	var row:=quotes[i]
	if not Sales.buy(dive,shop,row.id):
		Sound.fx("deny")
		_refresh()
		return
	reveal=1.45
	last="获得  "+row.label+("  ×%d"%row.qty if row.qty>1 else "")
	if row.id in Sales.FAVOURS:
		last="回收铜矿    +24 星币" if row.id=="forge" else row.label+"    +%d"%row.qty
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
		KEY_UP,KEY_W:_focus(posmod(index-1 if index>=0 else -1,buttons.size()))
		KEY_DOWN,KEY_S:_focus(posmod(index+1,buttons.size()))
		KEY_ENTER,KEY_SPACE:
			if index>=0:_buy(index)
		KEY_E:
			if dive:get_viewport().set_input_as_handled()
			if dive:closed.emit()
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
	if quotes[i].is_empty():return
	var r:=quotes[i]
	var active:=i==index
	if active:
		b.draw_rect(Rect2(-10,4,624,70),Color("ce8c473d"))
		b.draw_rect(Rect2(-12,7,5,64),ROSE)
	var pos:=Vector2(29,38)
	if r.id in Gem.IDS:Gem.icon(b,pos,r.id,48)
	else:Cast.item(b,pos,r.icon,3.7)
	var price:=INK if r.reason.is_empty() else SKIP
	var label:String=r.label
	if r.qty>1 and r.id not in Sales.FAVOURS:label+=" ×%d"%r.qty
	var tag:bool=r.left>=0 and dive!=null
	Ink.text(b,Vector2(74,36 if tag else 47),label,24,INK,190,HORIZONTAL_ALIGNMENT_LEFT,false)
	if tag:
		var stamp:="余 %d 份"%r.left if r.left else "今日售罄"
		if r.id in Gem.IDS and r.left>0:
			stamp="需击败"+Game.BOUNTIES[Gem.DEEDS[r.id]].get_slice(" ",0) if not Gem.unlocked(Game.s,r.id) else "全星限购一颗"
		Ink.text(b,Vector2(74,61),stamp,17,ROSE if not r.left else SKIP,192,HORIZONTAL_ALIGNMENT_LEFT,false)
	Ink.text(b,Vector2(242,47),r.stock,19,TEAL,110,UI.CENTER,false)
	if r.fee>0:
		Cast.item(b,Vector2(391,38),r.token,2.15)
		Ink.text(b,Vector2(407,46),"×%d"%r.fee,21,price,49,HORIZONTAL_ALIGNMENT_LEFT,false)
	if r.cost>0:
		Cast.item(b,Vector2(483,37),"coin",2.25)
		Ink.text(b,Vector2(502,47),str(r.cost),24,price,60,HORIZONTAL_ALIGNMENT_LEFT,false)
	if b.disabled:
		Ink.text(b,Vector2(543,47),"—",22,SKIP,55,UI.RIGHT,false)
	else:
		var col:=ROSE if active else INK
		var x:=581+(4 if active else 0)
		for n in 5:b.draw_rect(Rect2(x+2*(2-absi(n-2)),31+n*3,6,3),col)
	for n in range(0,599,10):b.draw_rect(Rect2(n,77,6,2),LINE)

func _draw()->void:
	draw_rect(UI.RECT,Color("050f20e8"))
	# Stepped diamonds etched into the rear fabric.
	for i in range(0,1440,56):
		for j in range(100,765,56):
			var p:=Vector2(i+28*(j/56%2),j)
			draw_polyline(PackedVector2Array([p+Vector2(-27,0),p+Vector2(0,-27),p+Vector2(27,0),p+Vector2(0,27),p+Vector2(-27,0)]),Color("4871900f"),2)
	for i in 10:draw_circle(Vector2(365,400),376-27*i,Color(Stand.PAINT[kind],.019))
	Cast.item(self,Vector2(1100,62),"coin",3.3)
	Ink.text(self,Vector2(1137,73),str(Game.s.credits),27,Ink.Gold,173)
	draw_line(Vector2(54,108),Vector2(1390,108),Color("59748c73"),2)
	Ink.text(self,Vector2(60,169),heading,37,Ink.White,525,UI.CENTER)
	Ink.text(self,Vector2(60,208),caption,21,Ink.Aqua,525,UI.CENTER)
	var factor:=3.18 if kind not in [0,2,5] else 3.27
	art.draw(self,Vector2(330,661),kind,clock,factor)
	if reveal>0:
		Ink.text(self,Vector2(46,722),last,23,Ink.Gold,568,UI.CENTER)
	elif dive:
		Cast.item(self,Vector2(190,716),"heart",2.15)
		Ink.text(self,Vector2(215,724),"%d / %d"%[ceili(dive.hp),dive.hp_max],20,Ink.White,120)
		Cast.item(self,Vector2(369,716),"air",2.15)
		Ink.text(self,Vector2(391,724),"%d s"%ceili(dive.oxygen),20,Ink.Aqua,120)
	# A single perforated tally roll with a dark wood bar and brass fasteners.
	draw_rect(Rect2(655,153,707,594),Color("0008189a"))
	draw_rect(Rect2(663,129,678,603),Color("b5744a"))
	draw_rect(Rect2(667,132,670,604),PAPER)
	draw_rect(Rect2(668,132,5,598),Color("ffefcc"))
	draw_rect(Rect2(1326,134,9,593),Color("cd916055"))
	for j in 33:
		var nx:=667+j*20
		draw_rect(Rect2(nx,726,10,13),PAPER)
		draw_rect(Rect2(nx+10,734,10,5),Color("ab7349"))
		draw_rect(Rect2(nx+10,731,10,5),Color("e2bc84"))
	draw_rect(Rect2(639,121,722,24),INK)
	draw_rect(Rect2(644,126,712,12),Stand.WOOD)
	draw_rect(Rect2(644,125,712,4),Stand.TRIM)
	for x in [650,1327]:
		draw_rect(Rect2(x,117,20,32),INK)
		draw_rect(Rect2(x+3,120,14,25),Stand.TRIM)
		draw_rect(Rect2(x+6,121,5,22),Stand.CREAM)
	Ink.text(self,Vector2(703,180),"今日货架",22,ROSE,247,HORIZONTAL_ALIGNMENT_LEFT,false)
	Ink.text(self,Vector2(942,180),"随身",19,SKIP,110,UI.CENTER,false)
	Ink.text(self,Vector2(1120,180),"交换价" if dive else "单价",19,SKIP,120,UI.RIGHT,false)
	draw_rect(Rect2(700,190,605,2),Color("ac755483"))
	if reveal<=0 and not dive and Game.s.world.has("shops"):
		var leads:Array=Game.s.world.shops.sites
		if not leads.is_empty():
			var target:Dictionary=leads[posmod(Game.s.day-1,leads.size())]
			var id:String=Sales.GOODS[target.kind].back()
			Gem.icon(self,Vector2(157,719),id,32)
			var hint: String="%s   ·   %s %d，深 %d m"%[target.name,"西" if target.x<0 else "东",absi(target.x),target.y]
			Ink.text(self,Vector2(182,727),hint,20,Ink.Fog,400)
	var reason: String=quotes[index].reason if index>=0 else ""
	var tail: String=reason if not reason.is_empty() else "次日补货" if dive else "飞船仓库"
	Ink.text(self,Vector2(693,706),tail,19,ROSE if not reason.is_empty() else SKIP,605,UI.RIGHT,false)
