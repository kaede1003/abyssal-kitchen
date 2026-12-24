extends Control
## Single-click orbital navigation. Choosing a planet starts a flight, only
## a separate land command trades the current restaurant and starts a new day.
const Breeze=preload("res://game/ui/breeze.gd")
const Light=preload("res://game/ui/chart_light.gd")
const Instruments=preload("res://game/ui/instruments.gd")
const UI = preload("res://game/ui/ui.gd")
const Laws=preload("res://game/world/planet_laws.gd")
const Nav = preload("res://game/core/navigation.gd")
const Receiver=preload("res://game/screen/route_signal.gd")
const Sector = preload("res://game/space/sector.gd")
const Vista = preload("res://game/art/vista.gd")
const ORIGIN:=Vector2(715,384)
var selected:=0
var hover:=-1
var sector
var ink
var overlay
var tank:Control
var fuel_plate:Panel
var header:Panel
var actions:Panel
var title_edge:float
var hud:Control
var click_start:=Vector2.ZERO
var down:=false
var dragged:=false
var confirm: Control
var action:Button
var gate:Button
var home:Button
var selected_ship
var radio: Receiver
var t:=0.0
var labels: Array[Rect2]=[]
var last_hover:=-1
var pointer:=Vector2(-1,-1)
var using_keys:=false

class Overlay extends Control:
	var chart
	var front:=false
	func _draw() -> void:
		# A same-frame landing can clear the flight before the last
		# queued chart redraw, while the curtain is still fading in.
		if Game.s.flight.is_empty():return
		if front:chart._instruments(self)
		else:chart.paint(self)

class GateView extends Control:
	var elapsed:=0.0
	func _process(dt:float)->void:
		if Game.settings.motion:
			elapsed+=dt
			queue_redraw()
	func _draw()->void:
		Light.haze(self,Vector2(720,241),Vector2(170,120),Color(Light.AQUA,.14))
		Light.portal(self,Vector2(720,241),elapsed,2.4,Light.AQUA)

class Ship extends Node2D:
	var clock:=0.0
	var flying:=false
	var face:=1
	var factor:=1.0
	func _draw() -> void:
		Vista.ship(self,Vector2.ZERO,clock,face,.98 if flying else .61,factor)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	Game.prepare_routes()
	sector=Sector.new()
	UI.place(self,sector,UI.RECT)
	Breeze.tint(self,Rect2(0,0,1440,147),Color("0e0c14c8")).z_index=4
	Breeze.tint(self,Rect2(0,647,1440,163),Color("0e0c14e0"),true).z_index=4
	ink=Overlay.new()
	ink.chart=self
	ink.z_index=6
	UI.place(self,ink,UI.RECT)
	selected_ship=Ship.new()
	selected_ship.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var ship_mat := ShaderMaterial.new()
	ship_mat.shader = preload("res://game/art/pixel_crisp.gdshader")
	selected_ship.material = ship_mat
	selected_ship.z_index=7
	add_child(selected_ship)
	selected_ship.visible=true
	overlay=Overlay.new()
	overlay.chart=self
	overlay.front=true
	overlay.z_index=9
	UI.place(self,overlay,UI.RECT)
	hud=UI.layer(self)
	hud.z_index=8
	radio=Receiver.new()
	radio.z_index=9
	UI.place(self,radio,Receiver.RECT,Control.MOUSE_FILTER_STOP)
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
	var name_txt:=String(s.solar.name).get_slice("  ",0)+"星系"
	var name_width:=ceilf(UI.FONT.get_string_size(name_txt,0,-1,28).x)
	header=Breeze.backplate(hud,Rect2(19,14,name_width+94,68))
	title_edge=name_width+104
	var top:=Breeze.label(hud,name_txt,Rect2(90,18,name_width+4,60),28,Light.WHITE)
	fuel_plate=Breeze.backplate(hud,Rect2(1037,14,381,65))
	Breeze.backplate(hud,Rect2(20,717,184,69))
	actions=Breeze.backplate(hud,Rect2(1198,712,222,78))
	UI.tip(top,"%s    ·    第 %d 站"%[s.solar.name,s.visited])
	tank=UI.layer(hud,Rect2(1046,17,290,57),true)
	Light.key(hud,"pause",Rect2(1354,17,59,59),_pause,"暂停    Esc")
	Light.key(hud,"minus",Rect2(26,725,51,53),_zoom.bind(.83),"缩小    滚轮向下")
	Light.key(hud,"focus",Rect2(85,725,51,53),_focus,"复位    空格   ·   拖动平移")
	Light.key(hud,"plus",Rect2(144,725,51,53),_zoom.bind(1.2),"放大    滚轮向上")
	home=Light.key(hud,"back",Rect2(title_edge+13,21,110,52),_back,"返回起点    Esc","返航")
	gate=UI.button(hud,"",Rect2(1202,716,203,70),_gate,"bare")
	gate.accessibility_name="星门"
	action=Light.landing(hud,Rect2(1214,714,190,71),"降落","ship",_land,"降落    L")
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
	fuel_plate.size.y=102 if s.prepaid>0 else 65
	gate.position.x=1001 if docked else 1202
	header.size.x=title_edge+109 if home.visible else title_edge-10
	actions.visible=not busy
	actions.position.x=993 if docked else 1195
	actions.size.x=1420-actions.position.x
	var cost:=Nav.charge(s,Nav.GATE)
	UI.tip(gate,"跃迁到下一星系    ·    燃料 %d"%cost)
	UI.tip(tank,"%s    ·    燃料 %d / %d"%[s.ship_name,s.fuel,s.max_fuel])
	sector.highlighted=f.target if busy else (selected if using_keys else -1)
	action.visible=docked
	if docked:
		UI.tip(action,"降落    L    ·    转让旧店 +%d 星币"%Game.sale_value())
	radio.refresh()
	last_hover=-2


func _instruments(c:CanvasItem) -> void:
	var s:=Game.s
	var f:Dictionary=s.flight
	var clock:=t if Game.settings.motion else 0.0
	Light.system_mark(c,Vector2(56,49),clock)
	if home.visible:c.draw_line(Vector2(title_edge,30),Vector2(title_edge,66),Color("7d583066"),1.2,true)
	if action.visible:c.draw_line(Vector2(1202,730),Vector2(1202,772),Color("7d583066"),1.2,true)
	c.draw_line(Vector2(1347,30),Vector2(1347,66),Color("7d583066"),1.2,true)
	Instruments.fuel(c,Vector2(1057,31),s.fuel)
	if s.prepaid>0:
		Breeze.text(c,Vector2(1074,96),"已预付 %d 格"%s.prepaid,20,Light.AQUA,250,UI.RIGHT)
	if Nav.busy(s):
		Light.transit(c,s)
		return
	var hot:=gate.is_hovered()
	var cost:=Nav.charge(s,Nav.GATE)
	var g:=gate.position+Vector2(42,35+int(gate.button_pressed))
	var tone:=Light.GOLD if hot else Light.AQUA
	Light.portal(c,g,clock,1.15 if hot else 1.03,tone)
	Breeze.text(c,g+Vector2(36,8),"星门",24,Light.GOLD if hot else Light.WHITE,58)
	UI.Cast.item(c,g+Vector2(107,0),"fuel",2.0)
	Breeze.text(c,g+Vector2(125,9),str(cost),24,Light.PINK if cost>s.fuel else Light.FOG,28)
	var over:bool=hover>=0 and hover<labels.size() and labels[hover].has_area() and Game.settings.hints
	if over or using_keys:
		Light.destination(c,s,hover if over else selected,over)
		_forecast(c,s,hover if over else selected)
		if not radio.visible:Receiver.preview(c,s,hover if over else selected)
	elif f.legs>0:
		Light.arrival(c,s)
		_forecast(c,s,f.at)
	# Ornate v2.3 Brass Viewport Frame & Top-Left Compass Rose Medallion (15_starmap_navigation.jpg)
	var br := Color("d9a452")
	var hi := Color("fff0b2")
	c.draw_rect(Rect2(4, 4, 1432, 802), Color(br, 0.55), false, 3.0)
	c.draw_rect(Rect2(9, 9, 1422, 792), Color(hi, 0.25), false, 1.0)
	for pt in [Vector2(14, 14), Vector2(1426, 14), Vector2(14, 796), Vector2(1426, 796)]:
		c.draw_circle(pt, 5.0, Color("3b2210"))
		c.draw_circle(pt, 3.2, br)
		c.draw_circle(pt - Vector2(1, 1), 1.2, hi)
	var compass_tex: Texture2D = preload("res://game/art/v23/ui/compass_rose.png")
	c.draw_texture_rect(compass_tex, Rect2(20, 86, 68, 68), false)


static func landing_rules(s:Dictionary,i:int)->Dictionary:
	if not s.world.has("continent") or i<0 or i>=s.routes.size():return {}
	var route:Dictionary=s.routes[i]
	if route.seen:
		var old:Dictionary=s.world if i==s.solar.home else s.solar.archive.get(str(i),{}).get("world",{})
		if not old.has("law_seed"):return {}
	return Laws.profile(route.seed_id)


func _forecast(c:CanvasItem,s:Dictionary,i:int)->void:
	var law:=landing_rules(s,i)
	if law.is_empty():return
	var start:=Vector2(226,721)
	Light.plate(c,Rect2(start.x-14,start.y-16,142,88),true)
	for j in 3:
		var pt:=start+Vector2(0,27*j)
		var k:int=[law["trait"],law.other,0][j]
		var col:Color=Light.FOG if j==2 else Laws.TINT[k]
		if col.get_luminance()>0.42:col=col.darkened(0.38)
		var text:String=Laws.ORBITS[law.current] if j==2 else Laws.NAMES[k]
		c.draw_circle(pt+Vector2(1,0),3.25,col)
		Breeze.text(c,pt+Vector2(13,7),text,20,col,107)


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
	overlay.queue_redraw()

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

func _callout(i:int,old:Array[Rect2]) -> Rect2:
	var center:Vector2=sector.planet(i)
	var r:float=Nav.RADII[i]*sector.zoom
	var w:float=UI.FONT.get_string_size(Game.s.routes[i].planet,0,-1,24).x
	var here:bool=Game.s.flight.at==i and not Nav.busy(Game.s)
	var text_width:=ceilf(w)+(40.0 if here else 29.0)
	if not here and i!=Game.s.solar.home and not Nav.busy(Game.s):
		text_width+=52.0
	const H:=38.0
	# Leave room for larger hulls and rings as two orbital tracks cross.
	var ship_extent:=Vector2(51,24)*float(selected_ship.factor)
	var ship_box:=Rect2(selected_ship.position-ship_extent,ship_extent*2)
	var choices:=[
		Vector2.DOWN, Vector2.UP, Vector2(1,.5), Vector2(-1,.5), Vector2(1,-.45), Vector2(-1,-.45),
		Vector2(.74,1.13), Vector2(-.74,1.13), Vector2(.74,-1.13), Vector2(-.74,-1.13),
		Vector2(1.2,1.35), Vector2(-1.2,1.35), Vector2(1.2,-1.35), Vector2(-1.2,-1.35),
		Vector2(0,1.73), Vector2(0,-1.73)
	]
	if center.y>545:
		choices[0]=Vector2.UP
		choices[1]=Vector2.DOWN
	var candidate:=Rect2()
	var best:=INF
	for k in range(choices.size()):
		if best<=float(k):break
		var v:Vector2=choices[k]
		var p:=center+v*Vector2(text_width*.5+r+25,r+35)-Vector2(text_width*.5,H*.5)
		var top:=p.clamp(Vector2(13,83),Vector2(1427-text_width,649))
		var rect:=Rect2(top.round(),Vector2(text_width,H))
		var penalty:=float(k)+top.distance_to(p)*.51
		if rect.intersects(Rect2(20,14,340,68)) and home.visible:penalty+=115.
		if rect.intersects(Rect2(1030,7,400,120)):penalty+=68.
		if rect.intersects(ship_box):penalty+=103.
		if rect.grow(7).has_point(selected_ship.position):penalty+=247.
		if rect.grow(64*sector.zoom).has_point(sector.project(Vector2.ZERO)):penalty+=84.
		for j in Nav.ORBITS:
			if rect.grow(Nav.RADII[j]*sector.zoom+7).has_point(sector.planet(j)):
				penalty+=170.
		for f in old:
			if f.has_area() and rect.grow(4).intersects(f):penalty+=380.
		if penalty<best:
			best=penalty
			candidate=rect
	return candidate


func paint(c:CanvasItem) -> void:
	var s:=Game.s
	var f:Dictionary=s.flight
	var busy:=Nav.busy(s)
	labels.clear()
	if busy:
		for j in range(54):
			var dt:float=f.duration*(j/52.0)-f.elapsed
			var p:Vector2=sector.project(_trajectory(dt))
			if dt>0 and p.distance_to(selected_ship.position)>45:
				c.draw_circle(p,1.9,Color(Light.GOLD,.78))
			elif dt<0 and dt>-.78:
				c.draw_circle(p,(1.+dt/.78)*3.,Color(Light.AQUA,.8))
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
		var color:=Light.GOLD if active else (Light.AQUA if here else Light.FOG)
		if busy and not active:color=Color("8c765a")
		if here or active:
			for k in range(4):
				var a:=k*PI*.5+.52
				var d:=Vector2.from_angle(a)
				var mark:=p+d*(r+11.)
				c.draw_line(mark,mark+d*(7 if active else 4),color,2.5,true)
		if here:
			var pts:=PackedVector2Array()
			for k in range(65):
				var a:=k*TAU/64.0
				pts.append(p+Vector2(cos(a),sin(a)*.78)*(r+49.*sector.zoom))
			c.draw_polyline(pts,Color(Light.AQUA,.32),1.1,true)
		var mid:=rect.get_center()
		var ray:=p.direction_to(mid)
		var start:=p+ray*(r+7.)
		var reach:=minf(rect.size.x*.5/maxf(absf(ray.x),.001),rect.size.y*.5/maxf(absf(ray.y),.001))
		var finish:=mid-ray*reach
		c.draw_line(start,finish,Color(color,.53),1.3,true)
		c.draw_circle(start,2.2,color)
		Light.plate(c,rect,true)
		var fare:=not here and not origin and not busy
		var width:=UI.FONT.get_string_size(row.planet,0,-1,24).x
		var x:=mid.x-width*.5+ (8.0 if here else (-22. if fare else 0.))
		Breeze.text(c,Vector2(x,mid.y+8),row.planet,24,color,width+5)
		if fare:
			var cost:=Nav.charge(s,i)
			UI.Cast.item(c,Vector2(x+width+20,mid.y),"fuel",1.8)
			Breeze.text(c,Vector2(x+width+33,mid.y+8),str(cost),24,Light.PINK if cost>s.fuel else color,31)
		if here:
			Light.glint(c,Vector2(x-15,mid.y),8,Light.AQUA)
	if f.target==Nav.GATE:
		var u:float=f.elapsed/f.duration
		for j in range(175):
			var n:=Vector2.from_angle(j*2.39996)
			var a:=fposmod(j*.023+u*1.6,1.0)
			var p:=ORIGIN+n*a*900.
			c.draw_line(p,p+n*153.*u,Color(.49,.84,1.,.54*a),1.+j%3)
		c.draw_rect(UI.RECT,Color(.25,.64,.85,smoothstep(.67,1.,u)))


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
	if is_instance_valid(confirm) or Nav.busy(Game.s):return
	_pointer_out()
	confirm=UI.layer(self,UI.RECT,true)
	confirm.z_index=10
	UI.swatch(confirm,UI.RECT,Color("160e07d8"))
	Breeze.backplate(confirm,Rect2(368,140,704,510),.96)
	var d:=GateView.new()
	UI.place(confirm,d,UI.RECT)
	Breeze.label(confirm,"跃迁到新星系",Rect2(355,313,730,64),34,Light.WHITE,UI.CENTER)
	Breeze.label(confirm,"这是单程航行，当前星系的矿区和委托会留在身后。",Rect2(396,385,648,47),21,Light.FOG,UI.CENTER)
	var cost:=Nav.charge(Game.s,Nav.GATE)
	var after:int=Game.s.fuel-cost
	UI.icon(confirm,"fuel",Vector2(600,469),2.9)
	Breeze.label(confirm,"消耗 %d"%cost,Rect2(630,442,109,55),24,Light.GOLD)
	Breeze.label(confirm,("剩余 %d"%after) if after>=0 else ("还差 %d"%(-after)),Rect2(758,442,132,55),24,Light.AQUA if after>=0 else Light.PINK)
	Light.key(confirm,"back",Rect2(485,538,190,66),handle_back,"返回星图    Esc","暂不离开")
	if after>=0:
		Light.landing(confirm,Rect2(724,530,235,73),"穿过星门","ship",_jump,"穿过星门")
	else:
		Breeze.label(confirm,"燃料不足",Rect2(724,538,235,66),24,Light.PINK,UI.CENTER)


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
		if radio.on_key(e):
			get_viewport().set_input_as_handled()
			return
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
