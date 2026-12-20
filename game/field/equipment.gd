extends Control
## A single refit instrument. Its screen reports the live campaign stats,
## including hull modifiers. The drill and weapons share the in-game wrist.
signal closed
signal navigate(section: String)

const Kit = preload("res://game/core/descent_kit.gd")
const Armory = preload("res://game/field/armory.gd")
const Gear = preload("res://game/world/arsenal.gd")
const UI = preload("res://game/ui/ui.gd")
const Dial = preload("res://game/ui/instruments.gd")
const Catalog = preload("res://game/core/catalog.gd")
const Cast = preload("res://game/art/cast.gd")
const Robot = preload("res://game/art/robot.gd")
const DEVICE: Texture2D = preload("res://game/field/images/refit.png")
const LOOKS: Texture2D = preload("res://game/art/robot/wardrobe.png")
const PLATE := Rect2(150,44,1107,738)
const PIVOT := Vector2(533,645)
const SOCKETS := [Vector2(380,255),Vector2(339,378),Vector2(357,482),
	Vector2(670,256),Vector2(725,369),Vector2(698,488)]
const JOINTS := [Vector2(491,377),Vector2(491,433),Vector2(491,491),
	Vector2(565,355),Vector2(565,433),Vector2(565,494)]
const IDS := ["drill","armor","weapon","rope","oxygen","pack"]
const ATTRS := ["drill","hp","weapon","rope","oxygen","weight"]
const TITLES := ["钻速","耐久","攻击","绳长","供氧","载重"]
const ORDER := [1,4,3,0,5,2]
const TABS := [
	["chef","cook","人物","C"],["pack","pack","背包","B"],
	["medals","achievement","成就","H"],["outfit","","造型",""],["gear","repair","升级",""]
]
const GOLD := Color("ffca66")
const MINT := Color("90ffea")
const PAPER := Color("fff1cf")
const INK := Color("120e20")
const CYAN := Color("c6e2f1")
const WEAPON := 2
const FACE := Rect2(401,331,268,316)
const LEVER := Rect2(943,550,244,70)
static var _glow: GradientTexture2D

var underground := false
var selected := WEAPON
var bench: Armory
var buttons := {}
var _time := 0.0
var _closing := false
var _tool_time := 0.0
var _aim := Vector2.ZERO
var _last := []


func setup(below: bool) -> void:
	underground = below


var _hero: Control

func _ready() -> void:
	size = UI.RECT.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_hero = UI.layer(self)
	_hero.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp := ShaderMaterial.new()
	crisp.shader = preload("res://game/art/pixel_crisp.gdshader")
	_hero.material = crisp
	_hero.draw.connect(_draw_hero)
	draw.connect(_hero.queue_redraw)
	_button("portrait",FACE,_portrait_pressed,"预览手持装备" if underground else "更改主厨造型")
	_button("lever",LEVER,_toggle_weapon,"")
	if Kit.available(Game.s):
		_button("kit",Rect2(467,185,126,62),_cycle_kit.bind(1),"")
		if not underground and Kit.can_change(Game.s):
			_button("kit_left",Rect2(424,186,43,60),_cycle_kit.bind(-1),"")
			_button("kit_right",Rect2(593,186,43,60),_cycle_kit.bind(1),"")
		else:buttons.kit.mouse_default_cursor_shape=Control.CURSOR_HELP
	for i in SOCKETS.size():
		_button(IDS[i],Rect2(SOCKETS[i]-Vector2(41,41),Vector2(82,88)),_choose.bind(i),"")
	_button("close",Rect2(1358,85,61,60),handle_back,"关闭    Esc")
	for i in (3 if underground else TABS.size()):
		var tab: Array = TABS[i]
		var caption: String = tab[2]
		var hint: String = ["人物装备    C","背包    B","成就    H","更改主厨造型","前往装备升级"][i]
		_button("go_"+tab[0],Rect2(1345,151+i*103,87,97),_jump.bind(tab[0]),hint)
		buttons["go_"+tab[0]].accessibility_name = caption
	_button("go_armory",Rect2(1345,151+(3 if underground else TABS.size())*103,87,97),
		_open_bench,"武器与战斗配件    X")
	refresh()


func _button(key: String, box: Rect2, action: Callable, tip: String) -> void:
	var button := Button.new()
	button.name = key
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for mode in ["normal","hover","pressed","focus","disabled"]:
		button.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
	button.pressed.connect(action)
	button.mouse_entered.connect(_on_hover.bind(key))
	button.mouse_exited.connect(queue_redraw)
	UI.place(self,button,box,Control.MOUSE_FILTER_STOP)
	if not tip.is_empty():
		UI.tip(button,tip)
		button.accessibility_name = tip
	buttons[key] = button


func _on_hover(key: String) -> void:
	if key == "portrait" or key == "weapon" or key == "drill" or key == "lever":
		_aim = get_local_mouse_position()
	queue_redraw()


func _hover(key: String) -> bool:
	return buttons.has(key) and buttons[key].is_hovered()


func _gear(index: int) -> String:
	return Game.s.weapon if index==WEAPON else IDS[index]


func _attribute(index: int) -> String:
	return Game.s.weapon if index==WEAPON else ATTRS[index]


func _value(index: int) -> String:
	var value: float = Game.attr(_attribute(index))
	var number := str(roundi(value)) if is_equal_approx(value,roundf(value)) else String.num(value,2)
	match index:
		0: return "×"+number
		3: return number+" m"
		4: return number+" s"
		5: return number+" kg"
	return number


func _state() -> Array:
	var key := [Game.s.weapon,Game.s.get("hull",0),Game.s.get("look",0),Kit.current(Game.s)]
	for i in IDS.size():
		key.append(Game.s.gear[_gear(i)])
	return key


func refresh() -> void:
	_last = _state()
	_kit_hints()
	var other := Gear.spare(Game.s)
	var change := "切换至"+Game.item_name(other)+"    Q"
	buttons.lever.accessibility_name = change
	UI.tip(buttons.lever,change)
	for i in IDS.size():
		var id := _gear(i)
		var description: String = Gear.DESCRIPTIONS[id] if i==WEAPON else Catalog.GEAR[id][1]
		if i == 5:
			description = "容积 %d 格" % int(Game.attr("volume"))
		elif i == WEAPON:
			description += preload("res://game/world/reef_gun.gd").suffix(Game.s,id)+"\n"+change
		var head := "%s  ·  %d 级" % [Game.item_name(id),Game.s.gear[id]]
		var hint := "%s\n%s %s  ·  %s" % [head,TITLES[i],_value(i),description]
		buttons[IDS[i]].accessibility_name = head
		UI.tip(buttons[IDS[i]],hint)
	queue_redraw()


func _choose(index: int) -> void:
	if index == WEAPON:
		_toggle_weapon()
		return
	selected = index
	_tool_time = 1.25 if index == 0 else 0.0
	Sound.fx("select")
	queue_redraw()


func _toggle_weapon() -> void:
	if _closing: return
	Gear.swap(Game.s)
	if not underground:
		Game.save_game()
	selected = WEAPON
	_tool_time = 1.55
	if _aim == Vector2.ZERO:
		_aim = LEVER.get_center()
	Sound.fx("servo")
	refresh()


func _open_bench() -> void:
	if _closing or is_instance_valid(bench):return
	bench=Armory.new()
	bench.name="Armory"
	bench.setup(underground)
	bench.closed.connect(_close_bench)
	UI.place(self,bench,UI.RECT,Control.MOUSE_FILTER_STOP)
	Sound.fx("open")


func _close_bench() -> void:
	remove_child(bench)
	bench.queue_free()
	bench=null
	selected=WEAPON
	_tool_time=1.1
	_aim=LEVER.get_center()
	refresh()


func _portrait_pressed() -> void:
	if underground:
		_tool_time = 1.55
		Sound.fx("select")
	else:
		_jump("outfit")


func _jump(section: String) -> void:
	if not _closing and (not underground or section in ["chef","pack","medals","map"]):
		Sound.fx("click")
		navigate.emit(section)


func handle_back() -> bool:
	if is_instance_valid(bench):return bench.handle_back()
	if not _closing:
		_closing = true
		closed.emit()
	return true


func _unhandled_key_input(event: InputEvent) -> void:
	if _closing or is_instance_valid(bench) or not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode in [KEY_LEFT,KEY_RIGHT] and not underground and Kit.can_change(Game.s):
		get_viewport().set_input_as_handled()
		_cycle_kit(1 if event.keycode==KEY_RIGHT else -1)
		return
	if event.keycode not in [KEY_X,KEY_Q,KEY_C,KEY_ESCAPE,KEY_B,KEY_TAB,KEY_H]:
		return
	get_viewport().set_input_as_handled()
	match event.keycode:
		KEY_X: _open_bench()
		KEY_Q: _toggle_weapon()
		KEY_ESCAPE, KEY_C: handle_back()
		KEY_B: _jump("pack")
		KEY_TAB: _jump("map" if underground else "pack")
		KEY_H: _jump("medals")


func _input(event: InputEvent) -> void:
	if is_instance_valid(bench) or not event is InputEventMouseMotion or _closing or not is_visible_in_tree():
		return
	_aim = get_global_transform_with_canvas().affine_inverse()*event.position
	queue_redraw()


func _process(delta: float) -> void:
	if is_instance_valid(bench):return
	if _state() != _last:
		refresh()
	if _tool_time>0:
		_tool_time = maxf(0.0,_tool_time-delta)
		queue_redraw()
	if Game.settings.motion:
		_time += delta
		queue_redraw()


func _halo(center: Vector2, radius: Vector2, color: Color) -> void:
	if _glow==null:
		_glow = GradientTexture2D.new()
		_glow.width = 128
		_glow.height = 128
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(.5,.5)
		_glow.fill_to = Vector2(1,.5)
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0,.41,1])
		gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.63),Color(1,1,1,0)])
		_glow.gradient = gradient
	draw_texture_rect(_glow,Rect2(center-radius,radius*2),false,color)


func _diamond(p: Vector2, r: int, fill: Color) -> void:
	var points := PackedVector2Array([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)])
	draw_colored_polygon(Transform2D(0,Vector2(0,3))*points,INK)
	draw_colored_polygon(points,fill)


func _wire(i: int) -> void:
	var p: Vector2 = SOCKETS[i]
	var elbow := p+Vector2(85 if i<3 else -85,0)
	var active := i==selected
	var color := Color("ffc15f") if active else Color("7edace70")
	var edges:=[[p,elbow],[elbow,JOINTS[i]]]
	if Kit.available(Game.s) and i in [0,3]:
		# Route the upper two leads around the kit lettering.
		var side:=1 if i==0 else -1
		var bend:=p+Vector2(44*side,0)
		var below:=bend+Vector2(0,61)
		edges=[[p,bend],[bend,below],[below,JOINTS[i]]]
	for edge in edges:
		var a: Vector2 = edge[0]
		var length: float = a.distance_to(edge[1])
		var axis := a.direction_to(edge[1])
		var tick := 6 if active else 7
		for j in range(0,roundi(length),tick):
			var point := (a+axis*j).round()
			draw_rect(Rect2(point-Vector2.ONE,Vector2.ONE*(3 if active else 2)),color)


func _socket(i: int) -> void:
	var p: Vector2 = SOCKETS[i]
	var chosen := i==selected
	var hot := _hover(IDS[i])
	var r := 39 if chosen else (37 if hot else 34)
	draw_circle(p+Vector2(0,5),r+4,Color("160d20b3"))
	if chosen or hot:
		_halo(p,Vector2.ONE*(65 if chosen else 60),Color("ffab35ba"))
	draw_circle(p,r+4,GOLD if chosen else INK,true,-1,true)
	draw_circle(p,r+2,INK,true,-1,true)
	draw_circle(p,r,Color("a75124"),true,-1,true)
	# Directional highlights on the bronze bezel.
	draw_arc(p,r-2,PI*.955,PI*1.73,37,Color("ffcb68"),4,true)
	draw_arc(p,r-2,PI*1.24,PI*1.63,24,Color("fff4ba"),4,true)
	draw_arc(p,r-2,PI*.025,PI*.57,34,Color("ffae4c"),4,true)
	draw_arc(p,r-2,PI*.37,PI*.64,21,Color("ffe581"),4,true)
	draw_circle(p,r-4,Color("241827"),true,-1,true)
	draw_circle(p,r-6,Color("6a3425") if chosen else Color("142337"),true,-1,true)
	_halo(p+Vector2(0,8),Vector2.ONE*(r-8),Color("ec904722") if chosen else Color("7ac7cd33"))
	var scale_px := 4.35 if chosen else 4.0
	Cast.item(self,p,_gear(i),scale_px)
	var level := int(Game.s.gear[_gear(i)])
	for j in level:
		var at := p+Vector2((j-(level-1)*.5)*16,r+6)
		_diamond(at,7,Color("ffda70"))


func _stand() -> void:
	_halo(Vector2(529,414),Vector2(211,218),Color("25878f5d"))
	var shadow := Vector2(531,644)
	for i in range(-8,9):
		var width := 84-absi(i)*4
		draw_rect(Rect2(shadow+Vector2(-width,i),Vector2(width*2,1)),Color("240f2d63"))


func _draw_hero() -> void:
	var look := Robot.current_look(self)
	var preview := _hover("portrait") or _hover("weapon") or _hover("drill") or _hover("lever") or _tool_time>0
	if preview:
		var offset := _aim-(PIVOT-Vector2(0,116))
		var facing := 1 if offset.x>=0 else -1
		var pitch := clampf(atan2(offset.y,absf(offset.x)),-1.25,.65)
		var drill := _hover("drill") or (selected==0 and not _hover("weapon") and not _hover("lever"))
		var feet := PIVOT-Vector2(19*facing,0)
		Robot.draw(_hero,feet,_time,facing,"aim","drill" if drill else Game.s.weapon,11.84,pitch,look)
		return
	var src := Rect2(128*(look%16),112*(look/16),128,112)
	var point := PIVOT-Vector2(61,101)*3.11
	var y := roundf(1.6*sin(_time*3.3))
	_hero.draw_texture_rect_region(LOOKS,Rect2(point.round()+Vector2(0,y),Vector2(398,348)),src)


func _cycle_kit(step:int)->void:
	if underground or _closing or is_instance_valid(bench) or not Kit.can_change(Game.s):return
	var index:int=Kit.IDS.find(Kit.current(Game.s))
	if not Game.choose_kit(Kit.IDS[posmod(index+step,Kit.IDS.size())]):return
	Sound.fx("servo")
	refresh()


func _kit_hints()->void:
	if not buttons.has("kit"):return
	var current:=Kit.current(Game.s)
	var idx:=Kit.IDS.find(current)
	for key:String in ["kit","kit_left","kit_right"]:
		if not buttons.has(key):continue
		var step:=0 if key=="kit" else -1 if key=="kit_left" else 1
		var id:String=Kit.IDS[posmod(idx+step,Kit.IDS.size())]
		var heading:String=Kit.LABEL[id]+"  ·  "+Kit.TOOL[id]
		var detail:String=Kit.BONUS[id]
		if not Kit.COST[id].is_empty():detail+="\n"+Kit.COST[id]
		var action:="左右切换    ← / →" if Kit.can_change(Game.s) else "地表白天可更换"
		buttons[key].accessibility_name=heading
		var note:String=Kit.NOTE[id]
		if id=="light":note=note%Game.Forage.PICKER
		if id=="heavy":note=note%Game.Forage.CASE
		UI.tip(buttons[key],heading+"\n"+detail+"\n"+note+"\n"+action)


func _kit_display()->void:
	var id:=Kit.current(Game.s)
	var accent:Color={"light":MINT,"standard":PAPER,"heavy":GOLD}[id]
	var center:=Vector2(530,214)
	_halo(center,Vector2(126,55),Color(accent,.10))
	# The choice sits under the inspection lamp in the empty upper arc.
	Dial.print_at(self,center+Vector2(-68,10),Kit.LABEL[id],27,accent,136,UI.CENTER,4)
	for side in [-1,1]:
		var key:="kit_left" if side<0 else "kit_right"
		var p:=center+Vector2(side*82,0)
		if buttons.has(key):
			var hot:=_hover(key)
			if hot:_halo(p,Vector2(30,30),Color("ffaf4f72"))
			Dial.mark(self,"left" if side<0 else "right",p,GOLD if hot else accent,.72)
		else:_diamond(p,5,accent)
	Dial.print_at(self,Vector2(400,255),Kit.TOOL[id],21,PAPER,260,UI.CENTER,3)
	if id=="standard":
		for x in [477,530,583]:
			_diamond(Vector2(x,280),5,GOLD if x==477 else Color("456869"))
		return
	Dial.print_at(self,Vector2(395,282),Kit.BONUS[id],19,MINT,270,UI.CENTER,3)
	Dial.print_at(self,Vector2(395,307),Kit.COST[id],19,Color("ffb59a"),270,UI.CENTER,3)


func _display() -> void:
	Dial.print_at(self,Vector2(910,266),"主厨机体",31,MINT,220,0,0)
	_halo(Vector2(1144,252),Vector2.ONE*13,Color("4dd9ba91"))
	draw_circle(Vector2(1144,252),4,MINT)
	Dial.print_at(self,Vector2(1156,259),"在线",18,Color("81e7b6"),51,0,0)
	for row in ORDER.size():
		var index: int = ORDER[row]
		var y := 311+row*32.45
		var text := L10n.t(_value(index))
		var color := GOLD if index==selected else CYAN
		var w := UI.FONT.get_string_size(text,0,-1,21).x
		for x in range(966,roundi(1179-w),4):
			draw_rect(Rect2(x,roundf(y)-8,2,1),Color("6597ac65"))
		Dial.print_at(self,Vector2(911,y),TITLES[index],21,color,52,0,0)
		draw_string(UI.FONT,Vector2(1005,roundf(y)),text,UI.RIGHT,186,L10n.fit(UI.FONT,text,186,21),GOLD if index==selected else PAPER)
	Cast.item(self,Vector2(931,505),_gear(selected),2.84)
	Dial.print_at(self,Vector2(961,513),Game.item_name(_gear(selected)),23,GOLD,251,0,0)
	if _hover("lever"):
		_halo(Vector2(1065,586),Vector2(70,50),Color("ffdb7c9c"))
	Dial.print_at(self,Vector2(964,598),"换装",23,Color("642417"),92,0,0)


func _rail() -> void:
	var end := 593 if underground else 793
	for y in range(87,end):
		var strength := smoothstep(87,207,y)*(1.0-smoothstep(end-122,end,y))
		draw_rect(Rect2(1336,y,2,1),Color(.94,.72,.44,.69*strength))
	Dial.mark(self,"close",Vector2(1389,115),GOLD if _hover("close") else PAPER,1.02)
	for i in (3 if underground else TABS.size()):
		var tab: Array = TABS[i]
		var hot := _hover("go_"+tab[0])
		var p := Vector2(1389,195+i*103-(3 if hot else 0))
		if i==0:
			_diamond(p-Vector2(36,0),7,Color("ffb646"))
		if hot or i==0:
			_halo(p,Vector2.ONE*43,Color("ff9f3062"))
		if tab[0]=="outfit":
			var look := Robot.current_look(self)
			var crop := Rect2(128*(look%16)+28,112*(look/16)+5,66,55)
			draw_texture_rect_region(LOOKS,Rect2(p-Vector2(32,27),Vector2(64,53)),crop)
		else:
			var tint := Color.WHITE if i==0 or hot else Color("c6c0ad")
			Cast.item(self,p,tab[1],4.16,tint)
		Dial.print_at(self,p+Vector2(-43,52),tab[2],24,GOLD if hot or i==0 else PAPER,86,UI.CENTER,4)


	var anchor:=Vector2(1389,195+(3 if underground else TABS.size())*103)
	var active:=_hover("go_armory")
	if active:_halo(anchor,Vector2.ONE*42,Color("ff9f3062"))
	Cast.item(self,anchor,Game.s.weapon,4.2 if active else 3.93)
	Dial.print_at(self,anchor+Vector2(-43,52),"武装",24,GOLD if active else PAPER,86,UI.CENTER,4)


func _draw() -> void:
	draw_rect(UI.RECT,Color("050917cf"))
	draw_texture_rect(DEVICE,Rect2(PLATE.position+Vector2(4,13),PLATE.size),false,Color("04061666"))
	draw_texture_rect(DEVICE,PLATE,false)
	for i in SOCKETS.size():
		_wire(i)
	_stand()
	for i in SOCKETS.size():
		_socket(i)
	_display()
	if Kit.available(Game.s):_kit_display()
	_rail()
