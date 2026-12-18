extends Control
## Ship register and environmental testing apron. Browsing never writes into
## the active campaign. Ownership, purchases and fuel checks stay in Game.
signal closed
signal chosen(hull:int)
signal navigate(section:String)

const UI=preload("res://game/ui/ui.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Data=preload("res://game/field/records.gd")
const Art=preload("res://game/field/artwork.gd")
const Cast=preload("res://game/art/cast.gd")
const Weather=preload("res://game/food/service_weather.gd")
const Climate=preload("res://game/art/climate.gd")
const Hulls=preload("res://game/art/hulls.gd")
const Interior=preload("res://game/food/interior.gd")
const STAGE:=Rect2(30,96,944,531)
const PAPER:=Rect2(996,28,414,751)
const INK:=Color("091324")
const IVORY:=Color("ffedce")
const TEXT:=Color("39212b")
const BROWN:=Color("79452f")
const RUST:=Color("a83819")
const BRASS:=Color("c88d5a")
const FOREST:=Color("14685a")
const STEEL:=Color("546981")
const BASE:=Color("101b2d")
const GOLD:=Color("ffc56e")
const LEAF:=Color("7aead5")
const SHIP_SCALE:=1.36
const TITLES:=["客席","油箱","载重","钻速","油耗"]
const STAT_TIPS:=["餐厅原装客席，不计扩建","最多可携带的燃料","相对标准舱的背包负重上限","以胡椒号的钻速为基准","相同航程的燃料消耗，越低越省油"]

class Switch extends Button:
	var painter:Callable
	func _draw() -> void:
		painter.call(self)

var selected:=0
var climate:=0
var at_title:=false
var choose_origin:=false
var departure_seed:=0
var deployed:=true
var phase:=1.0
var preview:=-1
var _resolved:=false
var _manual_weather:=false
var _equipment_age:=2.0
var _clock:=1.0
var _ships:Array
var _skies:Array
var _crew:Interior
var _station:Control
var _buttons:Dictionary={}
var _labels:Dictionary={}


# Draw from the actual 36-seed climate cycle. Both tide and thunder
# can belong to more than one biome. No override is written into the map.
static func starting_seed(weather:int)->int:
	if weather not in range(8):return 0
	var start:=randi_range(10000,99999963)
	var options:Array[int]=[]
	for key in range(start,start+36):
		if Data.travel_climate(key,key%3)==weather:options.append(key)
	return options.pick_random() if not options.is_empty() else 0


func setup(first_departure:bool,allow_origin:=false) -> void:
	choose_origin=first_departure and allow_origin
	at_title=first_departure
	_ships=Data.db().ships
	_skies=Data.db().skies
	selected=0 if at_title else clampi(int(Game.s.get("hull",0)),0,4)
	climate=0 if at_title else clampi(int(Game.s.get("climate",0)),0,7)
	if is_node_ready():_refresh()


func _ready() -> void:
	if _ships.is_empty():setup(false)
	size=UI.RECT.size
	mouse_filter=Control.MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	Climate._load()
	var frame:=UI.layer(self,STAGE)
	frame.clip_contents=true
	_station=UI.layer(frame,Rect2(Vector2.ZERO,STAGE.size))
	_station.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp:=ShaderMaterial.new()
	crisp.shader=preload("res://game/art/pixel_crisp.gdshader")
	_station.material=crisp
	_station.draw.connect(_diorama)
	for i in 8:
		_switch("climate%d"%i,Rect2(369+i*76,16,70,66),_weather.bind(i))
	for i in 5:
		_switch("ship%d"%i,Rect2(30+i*189,646,188,136),_select.bind(i))
		_switch("stat%d"%i,Rect2(1018+i*74,196,74,75),Callable())
	_switch("back",Rect2(1346,41,47,47),handle_back)
	_switch("fold",Rect2(828,117,126,49),_fold)
	_switch("home",Rect2(49,117,232,49),_home)
	_switch("trial",Rect2(641,553,139,53),_test_cover)
	_switch("buy",Rect2(789,553,164,53),_install)
	_switch("book",Rect2(1280,573,94,42),_book)
	_switch("deploy",Rect2(1025,686,356,65),_accept)
	_label("fleet",Rect2(233,21,121,52),24,GOLD,UI.CENTER)
	_label("coins",Rect2(1174,42,151,45),24,BROWN,UI.RIGHT)
	_label("name",Rect2(1025,88,357,62),48,TEXT)
	_label("role",Rect2(1027,150,354,35),24,BROWN)
	_label("skill",Rect2(1063,284,314,39),24,RUST)
	_paragraph("power",Rect2(1027,324,354,82),TEXT)
	_paragraph("cost",Rect2(1027,406,354,65),BROWN)
	_label("device",Rect2(1091,487,284,32),21,TEXT)
	_label("native",Rect2(1091,520,284,28),18,BROWN)
	_label("permit",Rect2(1025,572,247,40),24,FOREST)
	_paragraph("unlock",Rect2(1026,608,352,69),TEXT)
	_label("weather",Rect2(110,536,504,42),24,IVORY,HORIZONTAL_ALIGNMENT_LEFT,4)
	_label("effect",Rect2(110,578,518,34),20,UI.CREAM,HORIZONTAL_ALIGNMENT_LEFT,3)
	_refresh()


func _label(key:String,rect:Rect2,sz:int,tint:Color,align:=HORIZONTAL_ALIGNMENT_LEFT,edge:=0) -> void:
	var l:=Dial.label(self,"",rect,sz,tint,align,edge)
	_labels[key]=l


func _paragraph(key:String,rect:Rect2,tint:Color) -> void:
	var l:=UI.paragraph(self,"",rect,20,tint)
	l.add_theme_constant_override("line_spacing",1)
	_labels[key]=l


func _switch(key:String,rect:Rect2,action:Callable) -> void:
	var b:=Switch.new()
	b.name="Dock_"+key
	b.painter=_button_art.bind(key)
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if action.is_valid() else Control.CURSOR_HELP
	for mode in ["normal","hover","pressed","disabled","focus"]:
		b.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
	if action.is_valid():b.pressed.connect(action)
	UI.place(self,b,rect,Control.MOUSE_FILTER_STOP)
	_buttons[key]=b


func _hint(key:String,text:String,enabled:=true) -> void:
	var b:Button=_buttons[key]
	b.accessibility_name=text
	UI.tip(b,text)
	b.disabled=not enabled
	b.mouse_default_cursor_shape=Control.CURSOR_HELP if not enabled or key.begins_with("stat") else Control.CURSOR_POINTING_HAND
	b.queue_redraw()


func _local() -> bool:
	return not at_title and climate==int(Game.s.get("climate",0))


func _assigned() -> bool:
	return not at_title and selected==int(Game.s.get("hull",0))


func _fitted(index:int=climate) -> bool:
	if index==0:return true
	if _assigned() and index==Game.s.climate:return bool(Game.s.get("protected_sky",true))
	if int(_ships[selected].guard)==index:return true
	return not at_title and Game.s.get("guards",{}).has(str(index))


func _safe() -> bool:
	return _fitted() if preview<0 else preview==1


func _fuel_blocked() -> bool:
	return not at_title and int(Game.s.fuel)>int(_ships[selected].fuel)


func _current() -> String:
	if not Game.owned(selected):return "尚未解锁"
	if _assigned():return "返回地表"
	if _fuel_blocked():return "燃料超过油箱容量"
	return "选用"+str(_ships[selected].name) if at_title else "换乘"+str(_ships[selected].name)


func _refresh() -> void:
	var spec:Dictionary=_ships[selected]
	var sky:Dictionary=_skies[climate]
	var permit:=Game.owned(selected)
	_crew=Interior.new(selected,int(spec.seats),1)
	var owned:=0
	for j in 5:
		if Game.owned(j):owned+=1
		var record:Dictionary=_ships[j]
		_hint("ship%d"%j,"%s  ·  %s\n%s"%[record.name,record.title,"查看舰型    ← / →" if Game.owned(j) else record.unlock])
		_hint("stat%d"%j,STAT_TIPS[j])
	for j in 8:
		var item:Dictionary=_skies[j]
		_hint("climate%d"%j,("首站大气   ·   Q / E\n" if choose_origin else "")+"%s  ·  %s\n%s    %s"%[item.name,item.planet,item.preview,Weather.caption(j,_fitted(j),Game.s.get("world",{}).has("continent"))])
	_labels.fleet.text="可用 %d / 5"%owned
	_labels.coins.text="" if at_title else "%d 星币"%int(Game.s.credits)
	if choose_origin:
		_labels.coins.text="随机首站" if departure_seed==0 else Game.Catalog.BIOMES[departure_seed%3]
	_labels.name.text=spec.name
	_labels.role.text=spec.title
	_labels.skill.text=spec.skill
	_labels.power.text=spec.ability
	_labels.cost.text=spec.limit
	var integral:Dictionary=_skies[int(spec.guard)]
	_labels.device.text=integral.module
	_labels.native.text="原装  ·  "+str(integral.name)
	_labels.permit.text=("正在出勤" if _assigned() else "已解锁") if permit else "解锁条件"
	_labels.permit.add_theme_color_override("font_color",FOREST if permit else RUST)
	_labels.unlock.text=spec.unlock
	if _fuel_blocked() and permit:
		_labels.permit.text="燃料超限"
		_labels.permit.add_theme_color_override("font_color",RUST)
		_labels.unlock.text="现有 %d 份燃料，目标油箱最多容纳 %d 份。"%[Game.s.fuel,int(spec.fuel)]
	_hint("deploy",_current()+"    Enter" if permit and not _fuel_blocked() else _labels.unlock.text,permit and not _fuel_blocked())
	_hint("back","返回    Esc")
	_hint("book","打开图鉴查看收集进度")
	_buttons.book.visible=not at_title and not permit
	_hint("fold",("收起餐厅" if deployed else "展开餐厅")+"    空格")
	_hint("home",("选择上方大气可指定首站" if departure_seed==0 else "恢复随机首站   ·   R") if choose_origin else ("当前行星" if _local() else "回到本地气候"))
	_buttons.home.mouse_default_cursor_shape=Control.CURSOR_ARROW if _local() else Control.CURSOR_POINTING_HAND
	_buttons.trial.visible=climate>0
	var buy_here:=_assigned() and _local() and not _fitted()
	_buttons.buy.visible=buy_here
	_buttons.trial.position.x=641.0 if buy_here else 813.0
	_hint("trial","模拟关闭防护" if _safe() else "仅预览防护效果，不消耗星币")
	var price:=int(sky.cost)
	var payable:=int(Game.s.credits)>=price
	var sale:="为当前行星加装"+str(sky.module) if payable else "还缺 %d 星币"%(price-int(Game.s.credits))
	_hint("buy",sale,payable and buy_here)
	_refresh_climate()
	_station.queue_redraw()
	queue_redraw()


func _refresh_climate() -> void:
	var sky:Dictionary=_skies[climate]
	var status:="原装" if int(_ships[selected].guard)==climate or climate==0 else "已加装"
	if not _fitted():status="未加装"
	if preview>=0 and _safe()!=_fitted():status="模拟通电" if _safe() else "模拟关闭"
	_labels.weather.text="%s  ·  %s"%[sky.module,status]
	_labels.weather.add_theme_color_override("font_color",LEAF if _safe() else Color("ffb474"))
	_labels.effect.text=Weather.caption(climate,_safe(),Game.s.get("world",{}).has("continent"))
	if climate==0:
		_labels.weather.text="全天平稳  ·  原装舱封"
	_hint("trial","模拟关闭防护" if _safe() else "仅预览防护效果，不消耗星币")


func _select(which:int) -> void:
	if selected==which:return
	selected=which
	if at_title and not _manual_weather:
		climate=int(_ships[selected].guard)
	preview=-1
	_refresh()
	Sound.fx("select")


func _weather(which:int) -> void:
	_manual_weather=true
	if choose_origin:departure_seed=starting_seed(which)
	climate=which
	preview=-1
	_clock=1.20
	_refresh()
	Sound.fx("select")


func _home() -> void:
	_manual_weather=false
	_weather(int(_ships[selected].guard) if at_title else int(Game.s.get("climate",0)))
	_manual_weather=false
	if choose_origin:
		departure_seed=0
		_refresh()


func _fold() -> void:
	deployed=not deployed
	if not Game.settings.motion:phase=1.0 if deployed else 0.0
	_hint("fold",("收起餐厅" if deployed else "展开餐厅")+"    空格")
	_station.queue_redraw()
	Sound.fx("servo")


func _test_cover() -> void:
	if climate==0:return
	preview=0 if _safe() else 1
	if _safe()==_fitted():preview=-1
	_equipment_age=0.0
	if not deployed:_fold()
	_refresh_climate()
	_station.queue_redraw()
	Sound.fx("select")


func _install() -> void:
	if not _assigned() or not _local() or _fitted() or not Game.owned(selected):return
	if not Game.install_guard():return
	preview=-1
	_equipment_age=0.0
	if not deployed:_fold()
	_refresh()


func _accept() -> void:
	if _resolved or not Game.owned(selected):return
	if at_title:
		_resolved=true
		Sound.fx("click")
		chosen.emit(selected)
		return
	if _assigned():
		handle_back()
		return
	if _fuel_blocked() or not Game.switch_ship(selected):return
	preview=-1
	climate=int(Game.s.climate)
	_manual_weather=false
	_refresh()


func _book() -> void:
	if at_title or _resolved:return
	navigate.emit("book")


func handle_back() -> bool:
	if not _resolved:
		_resolved=true
		closed.emit()
	return true


func _input(event:InputEvent) -> void:
	if _resolved or is_queued_for_deletion() or not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:return
	match event.keycode:
		KEY_LEFT,KEY_A:_select(posmod(selected-1,5))
		KEY_RIGHT,KEY_D:_select(posmod(selected+1,5))
		KEY_R:
			if not choose_origin:return
			_home()
		KEY_Q:_weather(posmod(climate-1,8))
		KEY_E:_weather(posmod(climate+1,8))
		KEY_SPACE:_fold()
		KEY_ENTER,KEY_KP_ENTER:_accept()
		KEY_ESCAPE,KEY_BACKSPACE:handle_back()
		_:return
	get_viewport().set_input_as_handled()


func _process(dt:float) -> void:
	if not Game.settings.motion:
		if phase!=(1.0 if deployed else 0.0) or _equipment_age<1.0:
			phase=1.0 if deployed else 0.0
			_equipment_age=1.0
			_station.queue_redraw()
		return
	_clock+=dt
	_equipment_age+=dt
	phase=move_toward(phase,1.0 if deployed else 0.0,dt/1.26)
	_station.queue_redraw()


func _diorama() -> void:
	var c:=_station
	var t:=_clock if Game.settings.motion else 0.0
	var f:=STAGE.size.x/480.0
	c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*f)
	Climate.landscape(c,t,climate,0.0,.06,42,true)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	var open:=smoothstep(0,1,phase)
	var airborne:=1.0-smoothstep(.02,.43,open)
	var foot:=roundf(206*f)
	var pos:=Vector2(544+roundf(airborne*12),foot-roundf(airborne*(43.0+2.5*sin(t*2.4))))
	for i in range(4):
		var w:=290.0+i*30
		c.draw_rect(Rect2(pos.x-w*.5,foot-2+i,w,6-i),Color("120d2d2c"))
	Hulls.new(c,pos,t,1,SHIP_SCALE,selected).draw(2,1,open,.85*airborne,false,Callable(),_crew.amount)
	if open>.965:
		var room:Vector2=pos-_crew.pivot*SHIP_SCALE

		var guests:=["jelly","mole","pilot","slug"]
		var dishes:=["soup","grill","rice","skewer"]
		for i in range(_crew.amount):
			var seat:=Vector2(_crew.seat(i),_crew.floor_y)
			Cast.guest(c,room+seat*SHIP_SCALE,t+i,guests[(i+selected)%4],-1 if i%2 else 1,"sit" if i%2 else "eat",_crew.guest_size*SHIP_SCALE)
		Cast.chef(c,room+Vector2(_crew.chef_x,_crew.floor_y)*SHIP_SCALE,t,_crew.direction,"cook","none",1.62*SHIP_SCALE)
		var area:=Rect2(room,_crew.area.size*SHIP_SCALE)
		Hulls.counter(c,selected,area)
		Interior.settings(c,area,selected,_crew.amount,1)
		for i in range(_crew.amount):
			Cast.item(c,room+Vector2(_crew.seat(i),_crew.deck+1)*SHIP_SCALE,dishes[(i+selected)%4],1.03*SHIP_SCALE)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if climate>0 and open>.65:
		var show:=1.0 if not Game.settings.motion else smoothstep(0,.42,_equipment_age)
		var actual:=minf(open,.65+.35*show)
		Climate.Guard.new().paint(c,pos,t,SHIP_SCALE,actual,climate,_safe(),Climate._sheets[3],selected)
	# The dark floor belongs to the hangar. No instruction covers the sky.
	for j in range(14):
		c.draw_rect(Rect2(0,418+j*8.1,STAGE.size.x,8.5),Color(.025,.047,.096,.46+.034*j))
	c.draw_texture_rect(Art.texture(_skies[climate].moduleId),Rect2(14,443,55,55),false)


func _draw() -> void:
	draw_rect(UI.RECT,Color("0a1324"))
	for i in range(205):
		var x:=posmod(i*89+179,1440)
		var y:=posmod(i*157+i*i*13,810)
		draw_rect(Rect2(x,y,2 if i%4==0 else 1,1),Color("91bac765"))
	# A single brushed-steel cradle carries the whole fleet.
	draw_rect(Rect2(24,641,957,139),Color("111f32"))
	for i in range(4):
		draw_rect(Rect2(30,648+i*21,946,1),Color("7182a32b"))
	draw_rect(Rect2(28,727,949,3),Color("405169"))
	draw_rect(Rect2(28,730,949,2),INK)
	for i in range(5):
		var x:=58+189*i
		for end in [0,108]:
			draw_rect(Rect2(x+end,725,21,4),Color("67758b"))
			draw_rect(Rect2(x+end,724,14,2),Color("a3b0bd"))
	draw_rect(Rect2(26,780,953,4),Color("26374b"))
	draw_rect(STAGE.grow(7),Color("060b17"))
	draw_rect(STAGE.grow(4),Color("475b73"))
	draw_rect(STAGE.grow(2),Color("142235"))
	for x in [STAGE.position.x-4,STAGE.end.x-33]:
		for y in [STAGE.position.y-4,STAGE.end.y]:
			draw_rect(Rect2(x,y,37,4),GOLD)
	Cast.item(self,Vector2(57,49),"hangar",3.85)
	Dial.print_at(self,Vector2(87,61),"星港船坞",30,IVORY,135,UI.CENTER,0)
	draw_rect(Rect2(355,25,2,48),Color("425266"))
	# Perforated paper register, fastened into the starboard console.
	draw_rect(PAPER.grow(6),Color("0a0a18"))
	draw_rect(Rect2(PAPER.position+Vector2(0,6),PAPER.size),Color("7c402a"))
	draw_rect(PAPER,Color("dda065"))
	draw_rect(PAPER.grow(-3),IVORY)
	draw_rect(PAPER.grow(-7),BRASS,false,2)
	for y in range(42,761,5):draw_rect(Rect2(1006,y,394,1),Color("bc5b2708"))
	for x in [1012,1385]:
		for y in [43,754]:
			draw_rect(Rect2(x-1,y,8,7),Color("ab6e4e"))
			draw_rect(Rect2(x,y-1,6,6),Color("f1c38a"))
			draw_rect(Rect2(x+1,y+1,4,2),Color("6f4b3c"))
	var spec:Dictionary=_ships[selected]
	Dial.print_at(self,Vector2(1026,74),"船籍  "+str(spec.id),24,RUST,153,HORIZONTAL_ALIGNMENT_LEFT,0)
	if not at_title:Cast.item(self,Vector2(1207,64),"coin",2.4)
	for y in [193,274,471]:
		draw_rect(Rect2(1025,y,356,2),Color("d5a377"))
	for j in range(43):draw_rect(Rect2(1029+j*8,563,5,2),BRASS)
	Cast.item(self,Vector2(1040,304),"repair",2.44)
	draw_texture_rect(Art.texture(_skies[int(spec.guard)].moduleId),Rect2(1024,483,57,57),false)


static func _lock(b:Button,x:int,y:int) -> void:
	b.draw_rect(Rect2(x-6,y-13,12,9),INK)
	b.draw_rect(Rect2(x-4,y-11,8,8),GOLD)
	b.draw_rect(Rect2(x-2,y-9,4,5),INK)
	b.draw_rect(Rect2(x-10,y-6,20,15),INK)
	b.draw_rect(Rect2(x-8,y-5,16,12),Color("c6753a"))
	b.draw_rect(Rect2(x-7,y-5,14,9),Color("ffcb70"))
	b.draw_rect(Rect2(x-2,y-3,4,4),BROWN)
	b.draw_rect(Rect2(x-1,y,2,2),BROWN)


func _ship_mark(b:Button,index:int,hot:bool) -> void:
	var current:=index==selected
	var ready:=Game.owned(index)
	if current:
		b.draw_rect(Rect2(1,1,185,131),Color("ffb76010"))
		for x in [6,163]:
			b.draw_rect(Rect2(x,1,19,3),GOLD)
			b.draw_rect(Rect2(x,125,19,3),GOLD)
		for x in [6,179]:
			b.draw_rect(Rect2(x,2,3,12),GOLD)
			b.draw_rect(Rect2(x,114,3,12),GOLD)
	if hot or current:
		b.draw_rect(Rect2(19,80,150,5),GOLD if current else STEEL)
		b.draw_rect(Rect2(32,81,122,2),IVORY if current else UI.DIM)
	var tint:=Color.WHITE if hot or current or ready else Color("a7b9d3")
	var r:=Rect2(4,2-(4 if hot and Game.settings.motion else 0),180,80)
	b.draw_texture_rect_region(Hulls.GALLERY[index],r,Rect2(0,0,576,256),tint)
	if not ready:_lock(b,159,66)
	elif not at_title and index==int(Game.s.get("hull",0)):
		b.draw_rect(Rect2(23,66,12,8),INK)
		b.draw_rect(Rect2(25,68,8,4),LEAF)
	Dial.print_at(b,Vector2(0,115),_ships[index].name,24,GOLD if current else (IVORY if ready or hot else UI.DIM),188,UI.CENTER,0)


func _button_art(b:Button,key:String) -> void:
	var hot:=b.is_hovered() and not b.disabled
	var delta:=2 if b.button_pressed else 0
	var rect:=Rect2(0,delta,b.size.x,b.size.y)
	var spec:Dictionary=_ships[selected]
	var sky:Dictionary=_skies[climate]
	if key.begins_with("ship"):
		_ship_mark(b,key.right(1).to_int(),hot)
		return
	if key.begins_with("climate"):
		var index:=key.right(1).to_int()
		var chosen_weather:=index==climate
		if chosen_weather or hot:
			Dial.badge(b,Rect2(4,1,62,58),Color("233951" if hot else "182e45"),7)
			b.draw_rect(Rect2(11,59,48,4),GOLD if chosen_weather else STEEL)
		b.draw_texture_rect(Art.texture(_skies[index].moduleId),Rect2(12,6+delta,46,46),false,Color.WHITE if chosen_weather or hot else Color("bed6f0"))
		if not at_title and index==int(Game.s.get("climate",0)):
			b.draw_rect(Rect2(54,7,8,8),INK)
			b.draw_rect(Rect2(55,8,6,6),LEAF)
		return
	if key.begins_with("stat"):
		var j:=key.right(1).to_int()
		var metrics:=[str(int(spec.seats)),str(int(spec.fuel)),"%d%%"%roundi(spec.weight*100),"%d%%"%roundi(spec.drill*100),"%d%%"%roundi(spec.burn*100)]
		var bright:=int(metrics[j].trim_suffix("%"))
		var score:=0 if j<2 else signi((bright-100)*(-1 if j==4 else 1))
		if j>0:b.draw_rect(Rect2(0,14,2,48),Color("deb182"))
		Dial.print_at(b,Vector2(0,29),TITLES[j],19,BROWN,74,UI.CENTER,0)
		Dial.print_at(b,Vector2(0,59),metrics[j],23,FOREST if score>0 else (RUST if score<0 else TEXT),74,UI.CENTER,0)
		return
	match key:
		"home":
			var text:=str(sky.name)
			if choose_origin and departure_seed!=0:text="首站·"+text
			if not at_title and not _local():text+="  预览"
			var font_px:=24
			while font_px>18 and Dial.TYPE.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x>190:
				font_px-=1
			var w:=minf(227.0,Dial.TYPE.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x+48)
			Dial.badge(b,Rect2(0,delta,w,47),Color("0b162ccf" if not hot else "213958ee"),7)
			b.draw_rect(Rect2(12,19+delta,8,8),LEAF if _local() else GOLD)
			Dial.print_at(b,Vector2(30,32+delta),text,font_px,IVORY,191,HORIZONTAL_ALIGNMENT_LEFT,0)
		"fold","trial":
			Dial.badge(b,rect,Color("1d3145ed") if hot else Color("09192bd9"),7)
			var text:=("收舱" if deployed else "展开") if key=="fold" else ("模拟关闭" if _safe() else "模拟通电")
			if key=="fold":
				Dial.mark(b,"land",Vector2(28,24+delta),GOLD,.88)
				Dial.print_at(b,Vector2(48,33+delta),text,24,IVORY,67,UI.CENTER,0)
			else:
				b.draw_rect(Rect2(12,b.size.y-3,b.size.x-24,2),GOLD if hot else STEEL)
				Dial.print_at(b,Vector2(0,34+delta),text,21,GOLD if hot else IVORY,b.size.x,UI.CENTER,0)
		"back":
			Dial.badge(b,rect.grow(-4),RUST if hot else BROWN,6)
			Dial.mark(b,"close",Vector2(23,24+delta),IVORY,.86)
		"book":
			Dial.print_at(b,Vector2(0,30+delta),"图鉴",21,RUST if hot else BROWN,b.size.x-3,UI.RIGHT,0)
			b.draw_rect(Rect2(44,34+delta,44,2),RUST if hot else BRASS)
		"buy","deploy":
			var main:=key=="deploy"
			var fill:=Color("c7441e" if main else "ffbf5e")
			var ink:=IVORY if main else TEXT
			var shade:=Color("71281d" if main else "8d512b")
			if b.disabled:
				fill=Color("dec29a" if main else "3f4652")
				shade=Color("ae8157" if main else "182132")
				ink=BROWN if main else UI.DIM
			elif hot:fill=fill.lightened(.12)
			Dial.badge(b,rect,shade,7)
			Dial.badge(b,rect.grow(-3),fill,5)
			b.draw_rect(Rect2(8,4+delta,b.size.x-16,3),fill.lightened(.26))
			b.draw_rect(Rect2(5,b.size.y-9+delta,b.size.x-10,6),fill.darkened(.22))
			if main:
				var text:=_current()
				if not Game.owned(selected):_lock(b,98,32+delta)
				Dial.print_at(b,Vector2(0,39+delta),text,24,ink,b.size.x,UI.CENTER,0)
			else:
				var price:=int(sky.cost)
				Cast.item(b,Vector2(74,25+delta),"coin",1.95)
				Dial.print_at(b,Vector2(12,32+delta),"加装",21,ink,54,UI.CENTER,0)
				Dial.print_at(b,Vector2(92,32+delta),str(price),24,ink,61,UI.CENTER,0)
