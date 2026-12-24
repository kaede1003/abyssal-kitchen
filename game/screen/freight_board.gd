extends Control
## A single ticket overlays the ship log. The two routes stay put while
## acceptance, packing, arrival and the signed receipt change the stub.
signal closed
signal changed
const Freight=preload("res://game/core/freight.gd")
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const Pen=preload("res://game/field/note_ink.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Planet=preload("res://game/space/pixel_planet.gd")
const Cosmos=preload("res://game/space/cosmos.gd")
const PAPER:=Color("f8e5bb")
const NAVY:=Color("10243b")
const FONT:=Color("413032")
const RUST:=Color("a54731")
const TEAL:=Color("116460")
const DULL:=Color("896550")
const SKY:=Rect2(162,112,707,586)
const ORIGIN:=Vector2(315,336)
const DEST:=Vector2(703,336)
var index:=0
var lane:=0
var order:=0
var routes:Array[int]=[]
var plan:=""
var caption:=""
var status:=""
var note:=""
var clock:=0.0
var check_ticket:=""
var receipt:=-1
var first:=false
var plates:Dictionary={}
var stamps:Array[Button]=[]
var arrows:Array[Button]=[]
var start:Planet
var finish:Planet
var confirm:Button
var back:Button
var active_card:=-1
var lock:=0.0
var graphite:=ShaderMaterial.new()

func _ready()->void:
	# Unknown recipe cards show only the cutout of the eventual reward.
	graphite.shader=Shader.new()
	graphite.shader.code="""
shader_type canvas_item;
void fragment() {
	if (TEXTURE_PIXEL_SIZE.x<0.04) {
		COLOR=vec4(vec3(.47,.54,.62),smoothstep(.05,.48,COLOR.a));
	}
}
"""
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter=Control.MOUSE_FILTER_STOP
	Dial.key(self,"close",Rect2(1286,64,65,65),closed.emit,"返回航行日志    Esc","","plain",1.25).name="CloseFreight"
	for side:int in [-1,1]:
		var b:=Ink.key(self,Rect2(680+side*103,308,46,60),_cycle.bind(side),"切换目的地    ← / →",_arrow.bind(side))
		b.name="West" if side<0 else "East"
		arrows.append(b)
	for i in Freight.LANES.size():
		var button:=Ink.key(self,Rect2(200+i*106,540,93,97),_focus.bind(i),"",_badge.bind(i))
		button.name="Card"+str(i)
		button.mouse_entered.connect(_focus.bind(i))
		button.mouse_exited.connect(_focus.bind(-1))
		stamps.append(button)
	confirm=Ink.key(self,Rect2(909,537,310,68),_submit,"",_button)
	confirm.name="Confirm"
	back=Ink.key(self,Rect2(950,612,228,51),_cancel,"",_back)
	back.name="Withdraw"
	_refresh()

func _focus(which:int)->void:
	active_card=which
	for b in stamps:b.queue_redraw()
	queue_redraw()

func _cycle(offset:int)->void:
	if routes.size()<2 or receipt>=0:return
	index=posmod(index+offset,routes.size())
	_refresh()

func _refresh()->void:
	var s:=Game.s
	routes=Freight.offers(s)
	plates=Freight.cards(s)
	var job:=Freight.active(s)
	var browsing:=receipt<0 and job.is_empty() and not routes.is_empty()
	if receipt>=0:lane=receipt
	elif not routes.is_empty():
		index=clampi(index,0,routes.size()-1)
		lane=routes[index]
	elif not plates.is_empty():lane=int(plates.keys()[0])
	order=int(job.get("id",0))
	for b in arrows:b.visible=browsing and routes.size()>1
	for p in [start,finish]:
		if is_instance_valid(p):
			remove_child(p)
			p.queue_free()
	start=Planet.new(Freight.origin(lane),job.get("seed",s.seed_id),61)
	finish=Planet.new(Freight.target(lane),450+lane*17,60,Freight.target(lane)==2)
	add_child(start)
	add_child(finish)
	start.point(ORIGIN,clock)
	finish.point(DEST,clock)
	var hint:=""
	back.visible=false
	var port:=Freight.origin(lane)
	var raw:=Freight.cargo(lane)
	var source:String=preload("res://game/world/habitats.gd").NAMES[Game.Records.row(raw).zone]
	var mark:String=preload("res://game/field/planet_sites.gd").NAMES[port]
	var packing:="当日上岸  %d 份"%Game.local_food_count(raw)
	var where:="可在%s采收，或解开%s后开箱取得。"%[source,mark]
	if receipt>=0:
		plan="next"
		status="已签收"
		caption="查看本港货单"
		note="食谱已收录" if first else "运费已入账"
		hint="查看新的出发地与订单"
	elif check_ticket=="cancel":
		plan="withdraw"
		status="待撤回"
		caption="确认撤回"
		note="拆封退回普通库存" if job.sealed else "未封装，不扣材料"
		back.visible=true
		hint="撤回这张货单，退回的食材不恢复鲜度。"
	elif check_ticket=="hand":
		plan="deliver"
		status="待签收"
		caption="确认交付"
		note="签收港    "+s.planet
		hint="将封箱的食材交给本港餐厅，领取运费。"
		back.visible=true
	elif not job.is_empty():
		back.visible=true
		if Freight.ready(s):
			plan="check"
			status="已到港"
			note="签收港    "+s.planet
			caption="核对货单"
			hint="核对封箱货物和目的地"
		elif job.sealed:
			plan=""
			status="运输中"
			note="货箱随船保留"
			caption="运往"+Freight.port(Freight.target(lane))
			hint="前往任意"+Freight.port(Freight.target(lane))+"星球，着陆后回到这里交付。"
		else:
			plan="pack" if Freight.can_pack(Game) else ""
			status="待封装"
			note=packing if s.biome==port else "取货港不同"
			caption="封装一份" if plan=="pack" else "等待当日鲜货"
			if s.biome!=port:caption="前往"+Freight.port(port)
			hint=where+"\n开店前封装一份，装箱的食材当晚不能烹饪。"
	elif browsing:
		plan="accept"
		status="可接单"
		caption="接下货单"
		note=packing
		hint=where+"\n接单后仍可撤回，封装时消耗当日鲜货。"
	else:
		plan=""
		status="收藏"
		caption="本港暂无货单"
		note="航线食谱"
		hint="前往新航线领取当地订单"
	confirm.disabled=plan.is_empty()
	confirm.mouse_default_cursor_shape=CURSOR_ARROW if confirm.disabled else CURSOR_POINTING_HAND
	confirm.accessibility_name=caption
	UI.tip(confirm,hint)
	back.accessibility_name="撤回货单" if check_ticket.is_empty() else "返回"
	UI.tip(back,back.accessibility_name)
	for i in stamps.size():
		var label:=_card_name(i)
		stamps[i].material=null if plates.has(str(i)) else graphite
		stamps[i].accessibility_name=label
		UI.tip(stamps[i],label)
		stamps[i].queue_redraw()
	confirm.queue_redraw()
	back.queue_redraw()
	queue_redraw()

func _card_name(i:int)->String:
	var p:Dictionary=plates.get(str(i),{})
	if p.is_empty():return Freight.port(Freight.origin(i))+"  至  "+Freight.port(Freight.target(i))+"    ？？？"
	return Game.item_name(Freight.gift(i))+"    "+p.shipper+"  至  "+p.client+"    已交付 %d 次"%p.count

func _submit()->void:
	if lock>0 or plan.is_empty():return
	lock=.22
	var ok:=true
	match plan:
		"accept":ok=Freight.accept(Game,lane)
		"pack":ok=Freight.pack(Game,order)
		"check":check_ticket="hand"
		"deliver":
			first=not plates.has(str(lane))
			ok=Freight.deliver(Game,order)
			if ok:receipt=lane
			check_ticket=""
		"withdraw":
			ok=Freight.withdraw(Game,order)
			check_ticket=""
		"next":
			receipt=-1
			index=0
	Sound.fx(("cash" if plan=="deliver" else "open") if ok else "deny")
	_refresh()
	if ok:changed.emit()

func _cancel()->void:
	if lock>0 or not back.visible:return
	check_ticket="cancel" if check_ticket.is_empty() else ""
	_refresh()

func _unhandled_input(e:InputEvent)->void:
	if not e is InputEventKey or not e.pressed or e.echo:return
	match e.keycode:
		KEY_LEFT,KEY_A:_cycle(-1)
		KEY_RIGHT,KEY_D:_cycle(1)
		KEY_ENTER,KEY_SPACE:_submit()
		KEY_BACKSPACE:_cancel()
		_:return
	get_viewport().set_input_as_handled()

func _process(dt:float)->void:
	lock=maxf(0,lock-dt)
	if not Game.settings.motion:return
	clock+=dt
	start.point(ORIGIN,clock)
	finish.point(DEST,clock)
	queue_redraw()

func _arrow(b:Button,side:int)->void:
	var p:=b.size*.5
	var v:=Vector2(8*side,0)
	b.draw_polyline(PackedVector2Array([p-v+Vector2.UP*10,p+v,p-v+Vector2.DOWN*10]),Color("ffda80") if b.is_hovered() else Color("7fe6d8"),3.4,true)

func _badge(b:Button,i:int)->void:
	var p:=b.size*.5+Vector2.UP*(3 if i==active_card else 0)
	var unlocked:=plates.has(str(i))
	var tint:=Color("ffda80") if unlocked else Color("8fa0b6")
	if i==lane:tint=Color("7fe6d8")
	b.draw_circle(p,37,NAVY)
	Pen.arc(b,p,Vector2(36,36),tint,2.0 if i==lane else 1.0)
	Pen.icon(b,Freight.gift(i),p,Vector2(58,58) if unlocked else Vector2(48,48))
	if i==lane:
		b.draw_line(p+Vector2(-11,43),p+Vector2(11,43),Color("7fe6d8"),3)

func _button(b:Button)->void:
	var tint:=TEAL if plan!="withdraw" else RUST
	if b.disabled:tint=Color("b69d73")
	elif b.is_hovered():tint=tint.lightened(.13)
	var top:=3 if b.button_pressed else 0
	Pen.brush(b,Rect2(1,top+4,306,62),tint.darkened(.29))
	Pen.brush(b,Rect2(1,top,306,62),tint)
	Pen.text(b,Vector2(12,41+top),caption,284,25,Color("fff3ce") if not b.disabled else FONT,UI.CENTER)

func _back(b:Button)->void:
	Pen.text(b,Vector2(0,29),b.accessibility_name,b.size.x,19,RUST if b.is_hovered() else DULL,UI.CENTER)

func _draw()->void:
	draw_rect(UI.RECT,Color("160e07cc"))
	draw_rect(Rect2(160,119,1120,584),Color("1a1109c4"))
	draw_texture_rect(Cosmos.nebula(),SKY,false,Color("aac6ed"))
	for i in 260:
		var p:=Vector2(171+fposmod(i*183.71+sin(i)*67,680),119+fposmod(i*34.12+cos(i)*17,562)).round()
		var w:=1+i%2
		draw_rect(Rect2(p,Vector2(w,w)),Color("cdefff78"))
	draw_rect(SKY,Color("8d6d48"),false,2)
	for i in 54:
		draw_rect(Rect2(168+13*i,119,7,4),Color("e9ca82" if i%2 else "5fb9ad"))
	var paper:=Rect2(861,111,419,587)
	draw_rect(paper,Color("cf9b64"))
	draw_rect(paper.grow(-5),PAPER)
	for i in 41:
		var y:=125+i*14
		draw_rect(Rect2(856,y,15,9),PAPER)
		draw_rect(Rect2(1275,y,7,9),Color("a17955"))
		draw_rect(Rect2(872,y+2,2,6),Color("c8a575"))
	for y in [257,411]:
		draw_dashed_line(Vector2(911,y),Vector2(1233,y),Color("bd8c60"),1.35,8)
	UI.Cast.item(self,Vector2(228,182),"ship",3.65)
	Pen.text(self,Vector2(267,197),"星港货单",330,36,PAPER)
	Pen.text(self,Vector2(600,194),Game.s.planet,209,22,Color("7fe6d8"),UI.RIGHT)
	var route:=PackedVector2Array()
	for i in 51:
		var u:=i/50.0
		var pt:=ORIGIN.lerp(DEST,u)+Vector2.UP*(62*sin(PI*u))
		if i%2==0:draw_circle(pt,2.3,Color("ffda80"))
		route.append(pt)
	var ship:=route[roundi(13+24*fposmod(.19*clock+.41,1.0))]
	UI.Cast.item(self,ship,"ship",2.5)
	for side in 2:
		var x:=ORIGIN.x if side==0 else DEST.x
		var kind:=Freight.origin(lane) if side==0 else Freight.target(lane)
		Pen.text(self,Vector2(x-117,447),Freight.port(kind),234,25,Ink.Ivory,UI.CENTER)
		Pen.text(self,Vector2(x-117,475),"取货" if side==0 else "交付",234,17,Color("7fe6d8"),UI.CENTER)
	Pen.line(self,Vector2(207,493),Vector2(807,493),Color("c5d5cc66"))
	Pen.text(self,Vector2(211,533),"航线食谱",260,24,PAPER)
	Pen.text(self,Vector2(548,531),"六道集齐" if plates.size()==6 else "已收集 %d 道"%plates.size(),254,19,Color("ffda80"),UI.RIGHT)
	var selected:=active_card if active_card>=0 else lane
	var tag:=Game.item_name(Freight.gift(selected)) if plates.has(str(selected)) else "首次签收后收录"
	Pen.text(self,Vector2(202,668),tag,601,19,Color("dfd0b8"),UI.CENTER)
	Pen.text(self,Vector2(911,171),"随船冷藏",194,20,DULL)
	Pen.text(self,Vector2(909,227),"鲜货托运",297,34,FONT)
	Pen.stamp(self,Vector2(1180,188),status,status in ["已签收","已到港","待签收"])
	Pen.icon(self,Freight.cargo(lane),Vector2(965,331),Vector2(95,95))
	Pen.text(self,Vector2(1028,322),Game.item_name(Freight.cargo(lane))+"  ×1",208,26,FONT)
	Pen.text(self,Vector2(1028,365),note,208,20,TEAL)
	Pen.text(self,Vector2(911,458),"运费",144,23,DULL)
	UI.Cast.item(self,Vector2(1134,449),"coin",2.32)
	Pen.text(self,Vector2(1158,460),"+%d"%Freight.reward(lane),79,27,RUST)
	var bonus:="首交赠一道菜" if not plates.has(str(lane)) else "本航线食谱已收录"
	if receipt>=0 and first:bonus="获赠  "+Game.item_name(Freight.gift(lane))
	Pen.text(self,Vector2(911,507),bonus,317,21,TEAL)
