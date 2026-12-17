extends Control
## Single-click orbital navigation. Choosing a planet starts a flight, only
## a separate land command trades the current restaurant and starts a new day.
const Instruments=preload("res://game/ui/instruments.gd")
const UI = preload("res://game/ui/ui.gd")
const C = preload("res://game/core/catalog.gd")
const Nav = preload("res://game/core/navigation.gd")
const Sector = preload("res://game/space/sector.gd")
const Vista = preload("res://game/art/vista.gd")
const ORIGIN:=Vector2(715,384)
var selected:=0
var hover:=-1
var sector
var ink
var hud:Control
var click_start:=Vector2.ZERO
var down:=false
var dragged:=false
var confirm: Control
var action:Button
var gate:Button
var home:Button
var selected_ship
var t:=0.0
var labels: Array[Rect2]=[]
var last_hover:=-1
var pointer:=Vector2(-1,-1)
var using_keys:=false

class Overlay extends Control:
	var chart
	func _draw() -> void:
		chart.paint(self)

class Ship extends Node2D:
	var clock:=0.0
	var flying:=false
	var face:=1
	var factor:=1.0
	func _draw() -> void:
		Vista.ship(self,Vector2.ZERO,clock,face,.98 if flying else .61,factor)

func _ready() -> void:
	Game.prepare_routes()
	sector=Sector.new()
	UI.place(self,sector,UI.RECT)
	ink=Overlay.new()
	ink.chart=self
	ink.z_index=6
	UI.place(self,ink,UI.RECT)
	selected_ship=Ship.new()
	selected_ship.z_index=7
	add_child(selected_ship)
	selected_ship.visible=true
	hud=UI.layer(self)
	hud.z_index=8
	var f:Dictionary=Game.s.flight
	selected = f.target if Nav.busy(Game.s) and f.target!=Nav.GATE else (f.at if f.legs>0 else _nearest())
	_build()
	_tick(0.)

func _nearest() -> int:
	var at:int=Game.s.flight.at
	return at-1 if at>0 else 1

func _build() -> void:
	var s:=Game.s
	UI.clear(hud)
	var part:=Array(String(s.solar.name).split("  ",false))
	var name_txt:=str(part[0])
	var top:=Instruments.label(hud,name_txt+"星系",Rect2(84,22,300,57),36,UI.CREAM)
	UI.tip(top,"星系 "+str(s.solar.name)+"    ·    第 "+str(s.visited)+" 站")
	var fuel_area:=UI.layer(hud,Rect2(1075,20,256,52))
	UI.tip(fuel_area,"星际燃料    %d / 12" % s.fuel)
	Instruments.key(hud,"pause",Rect2(1354,17,59,59),_pause,"暂停    Esc","", "plain",1.18)
	Instruments.key(hud,"minus",Rect2(26,725,51,53),_zoom.bind(.83),"缩小    滚轮向下")
	Instruments.key(hud,"focus",Rect2(85,725,51,53),_focus,"复位    空格   ·   拖动平移")
	Instruments.key(hud,"plus",Rect2(144,725,51,53),_zoom.bind(1.2),"放大    滚轮向上")
	home=Instruments.key(hud,"back",Rect2(29,84,171,49),_back,"返回起点    Esc","返航")
	gate=UI.button(hud,"",Rect2(1265,595,150,103),_gate,"bare")
	UI.tip(gate,"跃迁到下一个恒星系    ·    航耗 5")
	action=Instruments.key(hud,"land",Rect2(1208,721,196,67),_land,"降落    L","降 落","main")
	_refresh()

func _zoom(k:float) -> void:
	sector.magnify(k,Sector.CENTER)

func _refresh() -> void:
	var s:=Game.s
	var f:Dictionary=s.flight
	var busy:=Nav.busy(s)
	var docked:bool=f.legs>0 and not busy
	home.visible=f.legs==0 and s.prepaid==0 and not busy
	gate.disabled=busy
	sector.highlighted=f.target if busy else (selected if using_keys else -1)
	action.visible=docked
	if docked:
		UI.tip(action,"降落  L   ·   转让旧店 +%d 星币" % Game.sale_value())
	last_hover=-2

func _instruments(c: CanvasItem) -> void:
	var s:=Game.s
	var f:Dictionary=s.flight
	var r:=Vector2(52,50)
	for a in range(4):
		c.draw_arc(r,20,.17+PI*a*.5,PI*(a+1)*.5-.17,8,Color("abdbdb"),1.6,true)
	Instruments.mark(c,"star",r,UI.GOLD,1.25)
	Instruments.fuel(c,Vector2(1086,33),s.fuel)
	var g:=Vector2(1343,632)
	var tone:=Color("6cc6de") if not gate.is_hovered() else UI.GOLD
	if gate.disabled: tone=Color("687d95")
	for i in 6:
		var a:=t*.22+i*TAU/6.0
		c.draw_arc(g,28,a,a+.76,12,tone,2,true)
		c.draw_arc(g,22,-a,-a+.96,11,Color(tone,.56),1.4,true)
		var point:=g+Vector2.from_angle(a+.36)*31
		c.draw_rect(Rect2(point.round()-Vector2(2,2),Vector2(4,4)),tone)
	for i in 7:
		c.draw_circle(g,20-i*2,Color(tone,.09))
		var a:=t+i*1.6
		var p:=g+Vector2.from_angle(a)*i*2
		c.draw_rect(Rect2(p,Vector2(2,2)),Color(tone,.9-i*.09))
	Instruments.print_at(c,g+Vector2(-62,61),"星门",24,tone,124,UI.CENTER,4)
	if Nav.busy(s):
		var pct:float=clampf(f.elapsed/f.duration,0.,1.)
		var name_txt: String="星门跃迁" if f.target==Nav.GATE else s.routes[f.target].planet
		Instruments.print_at(c,Vector2(535,741),name_txt,24,UI.SKY,370,UI.CENTER)
		var x:=601
		c.draw_rect(Rect2(x,760,238,3),Color("47566d"))
		c.draw_rect(Rect2(x,760,238*pct,3),UI.MINT)
		c.draw_rect(Rect2(x+238*pct-3,758,7,7),Color("ffffd6"))
	elif f.legs>0:
		var here:Dictionary=s.routes[f.at]
		Instruments.print_at(c,Vector2(805,751),here.planet,24,UI.CREAM,378,UI.RIGHT)
		_print(c,Vector2(805,777),C.BIOMES[here.biome],17,UI.DIM,378,UI.RIGHT)
	elif s.prepaid:
		_print(c,Vector2(1092,94),"已预付 3 格",17,UI.MINT,241,UI.RIGHT)

func _process(dt: float) -> void:
	if is_instance_valid(confirm):
		return
	_tick(dt)

func _tick(dt: float) -> void:
	t+=dt
	var s:=Game.s
	var f:Dictionary=s.flight
	var was_jump:bool=f.target==Nav.GATE
	if Game.advance_flight(dt):
		selected=f.at
		hover=-1
		if was_jump:
			sector.reset_camera()
			_build()
		_refresh()
	sector.tick()
	if not using_keys and not Nav.busy(s) and not down:
		_hover(pointer)
	_update_ship()
	ink.queue_redraw()

func _update_ship() -> void:
	var s:=Game.s
	var f:Dictionary=s.flight
	var pos:=_trajectory()
	var forward:=(_trajectory(.04)-pos).normalized()
	if not Nav.busy(s): forward=Vector2.RIGHT
	selected_ship.position=sector.project(pos)
	selected_ship.face=1 if forward.x>=0 else -1
	selected_ship.rotation=clampf(atan2(forward.y,absf(forward.x)),-1.27,1.27)
	selected_ship.clock=s.solar.time
	selected_ship.flying=Nav.busy(s)
	selected_ship.factor=clampf(1.27*sector.zoom,1.,2.2)
	selected_ship.queue_redraw()

func _ship_orbit(i: int, dt: float) -> Vector2:
	var p:=Nav.position(Game.s,i,dt)
	var a:float=(Game.s.solar.time+dt)*.52+.25+i*1.79
	return p+Vector2(cos(a),.78*sin(a))*(Nav.RADII[i]+49.)

func _trajectory(dt: float=0.0) -> Vector2:
	var f:Dictionary=Game.s.flight
	if f.target<0:
		return _ship_orbit(f.at,dt)
	var start:=_ship_orbit(f.at,-float(f.elapsed))
	var u:=clampf((f.elapsed+dt)/f.duration,0.,1.)
	if f.target==Nav.GATE:
		return start.lerp(Vector2(1110,-390),u*u*1.65)
	var stop:=_ship_orbit(f.target,float(f.duration-f.elapsed))
	var mid:=start.lerp(stop,.5)
	var curve:=start.direction_to(stop).orthogonal()
	if curve.dot(mid)<0: curve=-curve
	var arch:=curve*minf(165.,start.distance_to(stop)*.33)
	var pace:=.22*u+.78*smoothstep(0,1,u)
	return start.bezier_interpolate(start.lerp(stop,.32)+arch,start.lerp(stop,.68)+arch,stop,pace)

func _print(c: CanvasItem, p: Vector2, line: String, font_size: int, color: Color, w: float, align: int=UI.CENTER) -> void:
	c.draw_string_outline(UI.FONT,p.round(),line,align,w,font_size,5,Color("081223"))
	c.draw_string(UI.FONT,p.round(),line,align,w,font_size,color)

func _callout(i: int, old: Array[Rect2]) -> Rect2:
	var center:Vector2=sector.planet(i)
	var r:float=Nav.RADII[i]*sector.zoom
	var text_width:float=clampf(Game.s.routes[i].planet.length()*16.0+80,175,219)
	var h:=32
	var choices:=[Vector2(0,1),Vector2(0,-1),Vector2(1,.5),Vector2(-1,.5),Vector2(1,-.45),Vector2(-1,-.45)]
	if center.y>545:
		choices[0]=Vector2.UP
		choices[1]=Vector2.DOWN
	var candidate:=Rect2()
	var best:=INF
	for k in range(choices.size()):
		var v:Vector2=choices[k]
		var p:=center+v*Vector2(text_width*.5+r+18,r+34)-Vector2(text_width*.5,h*.5)
		var rect:=Rect2(p.round(),Vector2(text_width,h))
		var penalty:=float(k)
		if not Rect2(9,81,1422,589).encloses(rect): penalty+=1000.
		if rect.intersects(Rect2(1140,620,300,57)): penalty+=30.
		if rect.intersects(Rect2(14,91,166,57)) and home.visible: penalty+=45.
		if rect.intersects(Rect2(selected_ship.position-Vector2(44,23),Vector2(88,46))): penalty+=37.
		if rect.grow(58*sector.zoom).has_point(sector.project(Vector2.ZERO)): penalty+=29.
		for j in Nav.ORBITS:
			if i!=j and rect.grow(Nav.RADII[j]*sector.zoom+9).has_point(sector.planet(j)):
				penalty+=36.
		for f in old:
			if rect.grow(4).intersects(f): penalty+=94.
		if penalty<best:
			best=penalty
			candidate=rect
	return candidate

func paint(c: CanvasItem) -> void:
	var s:=Game.s
	var f:Dictionary=s.flight
	var busy:=Nav.busy(s)
	labels.clear()
	if busy:
		for j in range(54):
			var dt:float=f.duration*(j/52.0)-f.elapsed
			var p:Vector2=sector.project(_trajectory(dt))
			if dt>0 and p.distance_to(selected_ship.position)>45:
				c.draw_circle(p,1.9,Color("ffd89bb3"))
			elif dt<0 and dt>-.78:
				c.draw_circle(p,(1.+dt/.78)*3.,Color("7be8fecc"))
	for i in Nav.ORBITS:
		var p:Vector2=sector.planet(i)
		var r:float=Nav.RADII[i]*sector.zoom
		if p.x<0 or p.y<53 or p.x>1440 or p.y>700:
			labels.append(Rect2())
			continue
		var rect:=_callout(i,labels)
		labels.append(rect)
		var here:bool=f.at==i and not busy
		var active:bool=f.target==i or (not busy and (i==hover or (using_keys and i==selected)))
		var origin:bool=i==s.solar.home
		var row:Dictionary=s.routes[i]
		var color:=UI.MINT if here else (UI.AMBER if active else UI.SKY)
		if here or active:
			for k in range(4):
				var a:=k*PI*.5+.5+sin(t*.9)*.16
				c.draw_arc(p,r+11.,a-.21,a+.21,14,color,2.4,true)
		if here:
			var pts:=PackedVector2Array()
			for k in range(65):
				var a:=k*TAU/64.0
				pts.append(p+Vector2(cos(a),sin(a)*.78)*(r+49.*sector.zoom))
			c.draw_polyline(pts,Color("6ee6c253"),1.2,true)
		var anchor:=rect.get_center()
		var reach:=p.direction_to(anchor)
		var start:=p+reach*(r+5.0)
		var finish:=anchor-reach*15.
		c.draw_line(start,finish,Color(color,.55),1.2,true)
		c.draw_circle(start,2.,color)
		var at:Vector2=rect.position
		var suffix:="出发地" if origin else "%d" % Nav.fare(s,i)
		var col:Color=UI.RED if not origin and not here and not busy and Nav.charge(s,i)>s.fuel else color
		if not active and not here: color=Color("cddfeb")
		var name_w:=Instruments.TYPE.get_string_size(row.planet,0,-1,24).x
		var tx:=anchor.x-name_w*.5
		if not here and not origin: tx-=21
		Instruments.print_at(c,Vector2(tx,at.y+24),row.planet,24,color,name_w+5)
		if not here and not origin:
			UI.Cast.item(c,Vector2(tx+name_w+19,at.y+16),"fuel",1.55)
			Instruments.print_at(c,Vector2(tx+name_w+33,at.y+24),suffix,24,col,38)
		if here:
			var tip:=Vector2(tx-17,at.y+16)
			c.draw_colored_polygon(PackedVector2Array([tip+Vector2(-4,-6),tip+Vector2(4,0),tip+Vector2(-4,6)]),UI.MINT)
	_instruments(c)
	if f.target==Nav.GATE:
		var u:float=f.elapsed/f.duration
		for j in range(175):
			var n:=Vector2.from_angle(j*2.39996)
			var a:=fposmod(j*.023+u*1.6,1.0)
			var p:=ORIGIN+n*a*900.
			c.draw_line(p,p+n*153.*u,Color(.49,.84,1.,.54*a),1.+j%3)
		c.draw_rect(UI.RECT,Color(.25,.64,.85,smoothstep(.67,1.,u)))
	elif Game.settings.hints and hover>=0 and labels[hover].has_area() and not busy and hover!=s.solar.home and hover!=f.at:
		var pt:=labels[hover].get_center()
		var r:Dictionary=s.routes[hover]
		var tip: String=C.BIOMES[r.biome]+"   ·   "+("重访" if r.seen else Game.item_name(r.gift)+" ×"+str(r.qty))
		tip+="   ·   单击飞往"
		var x:=clampf(pt.x,172,1268)
		var y:=pt.y+43 if pt.y<566 else pt.y-44
		c.draw_rect(Rect2(x-164,y-21,328,38),Color("081629ef"))
		_print(c,Vector2(x-160,y+5),tip,17,UI.CREAM,320)

func _hit(p: Vector2) -> int:
	if p.x<0 or p.x>1440 or p.y<55 or p.y>705:
		return -1
	for i in range(labels.size()):
		if labels[i].has_point(p): return i
	var found:=-1
	var dist:=INF
	for i in Nav.ORBITS:
		var center:Vector2=sector.planet(i)
		if center.x<0 or center.y<53 or center.x>1440 or center.y>700: continue
		var d:=p.distance_to(center)
		if d<maxf(34.,Nav.RADII[i]*sector.zoom+14.) and d<dist:
			found=i
			dist=d
	return found

func _hover(p: Vector2) -> void:
	hover=_hit(p) if not Nav.busy(Game.s) else -1
	if last_hover!=hover:
		last_hover=hover
		sector.highlighted=hover if hover>=0 else -1
		mouse_default_cursor_shape=CURSOR_POINTING_HAND if hover>=0 else CURSOR_ARROW

func _travel(i: int) -> void:
	if Nav.busy(Game.s): return
	if i==Game.s.flight.at:
		if Game.s.flight.legs>0:
			Game.notice("已入轨")
		else:
			Game.notice("出发地")
		return
	if i==Game.s.solar.home:
		Game.notice("暂离母港")
		return
	if Game.fly_to(i):
		hover=-1
		using_keys=false
		mouse_default_cursor_shape=CURSOR_ARROW
		if i!=Nav.GATE: selected=i
		sector.reset_camera()
		_refresh()
		_tick(0)
	else:
		Sound.fx("deny")
		Game.notice("燃料不足")

func _action() -> void:
	if Nav.busy(Game.s): return
	if Game.s.flight.legs>0 and (not using_keys or selected==Game.s.flight.at):
		_land()
	else:
		_travel(selected)

func _land() -> void:
	if Game.land(Game.s.flight.at):
		Sound.fx("whoosh")
	else:
		Game.notice("尚未入轨")

func _back() -> void:
	Game.return_to_surface()

func _focus() -> void:
	sector.reset_camera()
	sector.tick()

func _pause() -> void:
	Game.menu_requested.emit("pause")

func _gate() -> void:
	if is_instance_valid(confirm) or Nav.busy(Game.s): return
	_pointer_out()
	confirm=UI.layer(self,UI.RECT,true)
	confirm.z_index=10
	UI.swatch(confirm,UI.RECT,Color("050918bf"))
	var p:=UI.panel(confirm,Rect2(366,216,708,378))
	UI.label(p,"跃迁到新星系",Rect2(39,25,601,62),29)
	UI.paragraph(p,"单程跃迁。当前星系的矿区和委托会留在身后。",Rect2(40,99,618,105),21,UI.SKY)
	var cost:=Nav.charge(Game.s,Nav.GATE)
	UI.label(p,"燃料消耗    %d 格" % cost,Rect2(40,211,624,48),19,UI.AMBER)
	UI.button(p,"暂不离开",Rect2(40,280,296,60),handle_back)
	var btn:=UI.button(p,"穿过星门" if cost<=Game.s.fuel else "燃料不足",Rect2(361,280,305,60),_jump,"primary")
	btn.disabled=cost>Game.s.fuel

func _jump() -> void:
	handle_back()
	_travel(Nav.GATE)

func handle_back() -> bool:
	if is_instance_valid(confirm):
		confirm.queue_free()
		confirm=null
		return true
	if home.visible:
		_back()
		return true
	return false

func _pointer_out() -> void:
	down=false
	pointer=Vector2(-1,-1)
	if not using_keys and not Nav.busy(Game.s):
		_hover(pointer)

func _notification(what: int) -> void:
	if is_node_ready() and what in [NOTIFICATION_WM_MOUSE_EXIT,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_pointer_out()

func _input(e:InputEvent) -> void:
	# A button or the pause overlay can consume a mouse event before the chart.
	if e is InputEventMouseMotion:
		pointer=Vector2(-1,-1)

func _unhandled_input(e: InputEvent) -> void:
	if is_instance_valid(confirm): return
	if e is InputEventMouseMotion:
		using_keys=false
		pointer=e.position
		if down and (dragged or click_start.distance_to(e.position)>6):
			dragged=true
			sector.move(e.relative)
		_hover(e.position)
	elif e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP] and e.pressed:
			sector.magnify(1.12 if e.button_index==MOUSE_BUTTON_WHEEL_UP else .89,e.position)
		elif e.button_index==MOUSE_BUTTON_LEFT:
			var was_down:=down
			down=e.pressed
			if down:
				click_start=e.position
				dragged=false
			elif was_down and not dragged:
				var id:=_hit(e.position)
				if id>=0:_travel(id)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
				_travel(e.keycode-KEY_1)
			KEY_ENTER,KEY_KP_ENTER: _action()
			KEY_L: _land()
			KEY_SPACE,KEY_HOME: _focus()
			KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D:
				if not Nav.busy(Game.s):
					if not using_keys: selected=Game.s.flight.at
					using_keys=true
					hover=-1
					var step:=1 if e.keycode in [KEY_D,KEY_RIGHT] else -1
					selected=posmod(selected+step,Nav.ORBITS)
					if Game.s.solar.home==selected: selected=posmod(selected+step,Nav.ORBITS)
					if not UI.RECT.grow(-80).has_point(sector.planet(selected)): _focus()
					_refresh()
			_:return
		get_viewport().set_input_as_handled()
