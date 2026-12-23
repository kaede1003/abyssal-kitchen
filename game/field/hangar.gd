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
const SkyClock=preload("res://game/core/planet_sky.gd")
# Six-pose Hi-Bit wing beat: raised, half raised, level, down, rising, level.
# Neutral greys so each biome tints the flock like its own distant swifts.
const BIRDS:=[preload("res://game/art/v23/vfx/hangar_bird_0.png"),preload("res://game/art/v23/vfx/hangar_bird_1.png"),
	preload("res://game/art/v23/vfx/hangar_bird_2.png"),preload("res://game/art/v23/vfx/hangar_bird_3.png"),
	preload("res://game/art/v23/vfx/hangar_bird_4.png"),preload("res://game/art/v23/vfx/hangar_bird_5.png")]
const BIRD_BODY:=Vector2(7.5,9.5)
const STAGE:=Rect2(30,96,944,531)
const PAPER:=Rect2(996,28,414,751)
const INK:=Color("091324")
const IVORY:=Color("f4efe6")
const TEXT:=Color("eef5fa")
const BROWN:=Color("9db6cd")
const RUST:=Color("ff9e72")
const BRASS:=Color("4a6882")
const FOREST:=Color("6deed7")
const STEEL:=Color("546981")
const BASE:=Color("0d192b")
const GOLD:=Color("ffc56e")
const LEAF:=Color("7aead5")
const SHIP_SCALE:=1.34
const TITLES:=["客席","油箱","载重","钻速","油耗"]
const STAT_ICONS:=["seats","fuel","pack","drill","core"]
const STAT_TIPS:=["餐厅原装客席，不计扩建","最多可携带的燃料","相对标准舱的背包负重上限","以胡椒号的钻速为基准","相同航程的燃料消耗，越低越省油"]
const SILHOUETTE_CODE:="shader_type canvas_item;\nvoid fragment(){COLOR=vec4(0.30,0.34,0.40,COLOR.a);}\n"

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
# Seconds the apron has been open. The campaign sky is paused under every
# overlay; this only animates the hangar's own view and is never saved.
var _sky_age:=0.0
var _ships:Array
var _skies:Array
var _crew:Interior
var _station:Control
var _hull_layer:Control
var _floor_bar:Control
var _crisp_mat:ShaderMaterial
var _sil_mat:ShaderMaterial
var _status_badge:=""
var _status_tint:=LEAF
var _buttons:Dictionary={}
var _labels:Dictionary={}
var _ship_arts:Array[TextureRect]=[]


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
	if not _buttons.is_empty():_refresh()


func _ready() -> void:
	if _ships.is_empty():setup(false)
	size=UI.RECT.size
	mouse_filter=Control.MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	Climate._load()
	_crisp_mat=ShaderMaterial.new()
	_crisp_mat.shader=preload("res://game/art/pixel_crisp.gdshader")
	var sil_shader:=Shader.new()
	sil_shader.code=SILHOUETTE_CODE
	_sil_mat=ShaderMaterial.new()
	_sil_mat.shader=sil_shader
	var frame:=UI.layer(self,STAGE)
	frame.clip_contents=true
	_station=UI.layer(frame,Rect2(Vector2.ZERO,STAGE.size))
	_station.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_station.material=_crisp_mat
	_station.draw.connect(_backdrop)
	_hull_layer=UI.layer(frame,Rect2(Vector2.ZERO,STAGE.size))
	_hull_layer.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_hull_layer.material=_crisp_mat
	_hull_layer.draw.connect(_diorama_hull)
	_floor_bar=UI.layer(frame,Rect2(Vector2.ZERO,STAGE.size))
	_floor_bar.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_floor_bar.draw.connect(_draw_floor_bar)
	for i in 8:
		_switch("climate%d"%i,Rect2(369+i*76,16,70,66),_weather.bind(i))
	for i in 5:
		_switch("ship%d"%i,Rect2(30+i*189,646,188,136),_select.bind(i))
		var art:=TextureRect.new()
		art.texture=Hulls.V23_SHIPS[i]
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		UI.place(_buttons["ship%d"%i],art,Rect2(10,12,168,78))
		_ship_arts.append(art)
		_switch("stat%d"%i,Rect2(1025,193+i*22,356,21),Callable())
	_switch("back",Rect2(1346,41,47,47),handle_back)
	_switch("fold",Rect2(828,117,126,49),_fold)
	_switch("home",Rect2(49,117,232,49),_home)
	_switch("trial",Rect2(641,553,139,53),_test_cover)
	_switch("buy",Rect2(789,553,164,53),_install)
	_switch("book",Rect2(1280,565,94,40),_book)
	_switch("deploy",Rect2(1025,686,356,65),_accept)
	_label("fleet",Rect2(233,21,121,52),24,GOLD,UI.CENTER)
	_label("coins",Rect2(1174,42,151,45),24,GOLD,UI.RIGHT)
	_label("name",Rect2(1025,86,357,58),42,TEXT)
	_label("role",Rect2(1027,145,354,32),20,BROWN)
	_label("skill",Rect2(1063,310,314,34),21,GOLD)
	_paragraph("power",Rect2(1027,344,354,66),TEXT,17)
	_paragraph("cost",Rect2(1027,412,354,60),BROWN,17)
	_label("device",Rect2(1090,485,286,30),21,TEXT)
	_label("native",Rect2(1148,518,228,26),18,BROWN)
	_label("permit",Rect2(1025,566,247,36),22,FOREST)
	_paragraph("unlock",Rect2(1026,604,352,72),BROWN,18)
	_label("weather",Rect2(110,536,504,42),24,IVORY,HORIZONTAL_ALIGNMENT_LEFT,4)
	_label("effect",Rect2(110,578,518,34),20,UI.CREAM,HORIZONTAL_ALIGNMENT_LEFT,3)
	_refresh()


func _label(key:String,rect:Rect2,sz:int,tint:Color,align:=HORIZONTAL_ALIGNMENT_LEFT,edge:=0) -> void:
	var l:=Dial.label(self,"",rect,sz,tint,align,edge)
	_labels[key]=l


func _paragraph(key:String,rect:Rect2,tint:Color,sz:=20) -> void:
	var l:=UI.paragraph(self,"",rect,sz,tint)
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
	if Game.owned(selected) and int(_ships[selected].guard)==index:return true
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
		var has_ship:=Game.owned(j)
		if has_ship:owned+=1
		if j<_ship_arts.size():
			_ship_arts[j].material=null if has_ship else _sil_mat
		var record:Dictionary=_ships[j]
		_hint("ship%d"%j,"%s  %s"%[record.name,record.title] if has_ship else "？？？ · 尚未解锁",has_ship)
		_hint("stat%d"%j,STAT_TIPS[j])
		_buttons["stat%d"%j].visible=permit
	_hull_layer.material=_crisp_mat if permit else _sil_mat
	for j in 8:
		var item:Dictionary=_skies[j]
		_hint("climate%d"%j,("首站大气  Q / E\n" if choose_origin else "")+"%s  %s\n%s\n%s"%[item.name,item.planet,item.preview,Weather.caption(j,_fitted(j),Game.s.get("world",{}).has("continent"))])
	_labels.fleet.text=""
	_labels.fleet.visible=false
	_labels.coins.text="" if at_title else "%d 星币"%int(Game.s.credits)
	if choose_origin:
		_labels.coins.text="随机首站" if departure_seed==0 else Game.Catalog.BIOMES[departure_seed%3]
	if permit:
		_labels.name.text=spec.name
		_labels.role.text=spec.title
		_labels.skill.text=spec.skill
		_labels.power.text=spec.ability
		_labels.cost.text=spec.limit
		var integral:Dictionary=_skies[int(spec.guard)]
		_labels.device.text=integral.module
		_labels.native.text=str(integral.name)
		_labels.permit.text="正在出勤" if _assigned() else "已解锁"
		_labels.permit.add_theme_color_override("font_color",FOREST)
		_labels.unlock.text=spec.unlock
		if _fuel_blocked():
			_labels.permit.text="燃料超限"
			_labels.permit.add_theme_color_override("font_color",RUST)
			_labels.unlock.text="现有 %d 份燃料，目标油箱最多容纳 %d 份。"%[Game.s.fuel,int(spec.fuel)]
	else:
		_labels.name.text="？？？"
		for key in ["role","skill","power","cost","device","native","permit","unlock"]:
			_labels[key].text=""
	_hint("deploy",_current()+"    Enter" if permit and not _fuel_blocked() else "尚未解锁",permit and not _fuel_blocked())
	_hint("back","返回    Esc")
	_hint("book","图鉴")
	_buttons.book.visible=not at_title and not permit
	_buttons.fold.visible=permit
	_hint("fold",("起飞测试" if deployed else "降落展开")+"    空格",permit)
	_hint("home",("选择上方大气可指定首站" if departure_seed==0 else "恢复随机首站  R") if choose_origin else ("当前行星" if _local() else "回到本地气候"))
	_buttons.home.mouse_default_cursor_shape=Control.CURSOR_ARROW if _local() else Control.CURSOR_POINTING_HAND
	_buttons.trial.visible=climate>0 and permit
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
	_hull_layer.queue_redraw()
	_floor_bar.queue_redraw()
	queue_redraw()


func _refresh_climate() -> void:
	var sky:Dictionary=_skies[climate]
	var status:="原装" if (Game.owned(selected) and int(_ships[selected].guard)==climate) or climate==0 else "已加装"
	if not _fitted():status="未加装"
	if preview>=0 and _safe()!=_fitted():status="模拟通电" if _safe() else "模拟关闭"
	_status_badge="平稳" if climate==0 else status
	_status_tint=LEAF if _safe() else Color("ffb474")
	_labels.weather.text="原装舱封" if climate==0 else str(sky.module)
	_labels.weather.add_theme_color_override("font_color",_status_tint)
	_labels.effect.text=Weather.caption(climate,_safe(),Game.s.get("world",{}).has("continent"))
	_hint("trial","模拟关闭防护" if _safe() else "仅预览防护效果，不消耗星币")
	_floor_bar.queue_redraw()


func _select(which:int) -> void:
	if not Game.owned(which):
		Sound.fx("deny")
		return
	if selected==which:return
	selected=which
	if at_title and not _manual_weather and Game.owned(selected):
		climate=int(_ships[selected].guard)
	preview=-1
	_refresh()
	Sound.fx("select")


func _step_owned(delta:int) -> void:
	for step in range(1, 5):
		var cand := posmod(selected + delta * step, 5)
		if Game.owned(cand):
			_select(cand)
			return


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
	_weather((int(_ships[selected].guard) if Game.owned(selected) else 0) if at_title else int(Game.s.get("climate",0)))
	_manual_weather=false
	if choose_origin:
		departure_seed=0
		_refresh()


func _fold() -> void:
	if not Game.owned(selected):
		Sound.fx("deny")
		return
	deployed=not deployed
	if not Game.settings.motion:phase=1.0 if deployed else 0.0
	_hint("fold",("起飞测试" if deployed else "降落展开")+"    空格")
	_station.queue_redraw()
	_hull_layer.queue_redraw()
	Sound.fx("servo")


func _test_cover() -> void:
	if climate==0 or not Game.owned(selected):return
	preview=0 if _safe() else 1
	if _safe()==_fitted():preview=-1
	_equipment_age=0.0
	if not deployed:_fold()
	_refresh_climate()
	_station.queue_redraw()
	_hull_layer.queue_redraw()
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
	var code:Key=event.keycode
	if code not in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D,KEY_R,KEY_Q,KEY_E,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_BACKSPACE]:
		return
	if code==KEY_R and not choose_origin:
		return
	# Consume the event BEFORE any handler detaches this node from the SceneTree.
	var vp:=get_viewport()
	if vp:vp.set_input_as_handled()
	match code:
		KEY_LEFT,KEY_A:_step_owned(-1)
		KEY_RIGHT,KEY_D:_step_owned(1)
		KEY_R:_home()
		KEY_Q:_weather(posmod(climate-1,8))
		KEY_E:_weather(posmod(climate+1,8))
		KEY_SPACE:_fold()
		KEY_ENTER,KEY_KP_ENTER:_accept()
		KEY_ESCAPE,KEY_BACKSPACE:handle_back()


func _process(dt:float) -> void:
	if not Game.settings.motion:
		if phase!=(1.0 if deployed else 0.0) or _equipment_age<1.0:
			phase=1.0 if deployed else 0.0
			_equipment_age=1.0
			_station.queue_redraw()
			_hull_layer.queue_redraw()
		return
	_clock+=dt
	_sky_age+=dt
	_equipment_age+=dt
	phase=move_toward(phase,1.0 if deployed else 0.0,dt/1.26)
	_station.queue_redraw()
	_hull_layer.queue_redraw()


func _backdrop() -> void:
	var c:=_station
	var t:=_clock if Game.settings.motion else 0.0
	var f:=STAGE.size.x/480.0
	c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*f)
	# The local planet is painted from the campaign's sidereal clock, which
	# main.gd stops while any overlay is open: swifts, rain and visitors
	# froze in mid-air. Lend the sky the apron's own running seconds for
	# this one paint call and restore the saved tick immediately after.
	var live:=_live_sky()
	var store:Dictionary={}
	var held:=false
	var saved:Variant=null
	if live and Game.settings.motion:
		var world:Dictionary=Game.s.get("world",{})
		store=world.get("atlas",world)
		held=store.has(SkyClock.KEY)
		saved=store.get(SkyClock.KEY)
		store[SkyClock.KEY]=SkyClock.ticks(Game.s)+int(_sky_age*SkyClock.HZ)
	var sky:Dictionary=SkyClock.sample(Game.s) if live else {}
	Climate.landscape(c,t,climate,0.0,.06,42,true)
	if live and Game.settings.motion:
		if held:store[SkyClock.KEY]=saved
		else:store.erase(SkyClock.KEY)
	_flock(c,float(sky.clock) if live else t,float(sky.force) if live else .7,f)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	var foot:=roundf(206*f)
	for i in range(4):
		var w:=290.0+i*30
		c.draw_rect(Rect2(544-w*.5,foot-2+i,w,6-i),Color("120d2d2c"))


# Mirrors Climate.landscape's "live" test: the current planet follows the
# campaign sky; a previewed biome runs on the apron clock alone.
func _live_sky()->bool:
	if Game.s.is_empty() or not (Game.playing or Game.test_mode):return false
	return Game.s.get("phase","") in SkyClock.SURFACES and int(Game.s.get("climate",0))==climate


# Climate._gliders paints seven tiny two-stroke swifts over the plateau (0)
# and the canopy (2). Ride each one with a six-pose sprite on the very same
# path so the flock reads as real wing beats: the pose follows the swift's
# own beat phase, the body lifts on every downstroke, and nearer birds are a
# touch larger. The covering sprite keeps the 2-px strokes from doubling.
func _flock(c:CanvasItem,t:float,force:float,f:float)->void:
	if climate!=0 and climate!=2:return
	if not Game.settings.motion:t=0.0
	var clock:=t*(.67 if climate==2 else 1.0)
	var clear:=1.0-smoothstep(.28,.93,force)*.84
	var ink:=Color("463154",.8*clear) if climate==0 else Color("0c424b",.68*clear)
	# Sprites store neutral greys (0.70 body, 1.0 rim, 0.48 belly).
	var tint:=Color(ink.r/.7,ink.g/.7,ink.b/.7,ink.a)
	for j in range(7):
		var x:=fposmod(180+clock*12.7+sin(j*4.1)*8-absf(j-3.0)*13,548)-21
		var y:=84.0+j*3.2+7.5*sin(clock*.31+j*.49)
		if x<-12 or x>492:continue
		var beat:=5*clock+j*.81
		var pose:=int(fposmod((beat-1.5*PI)/TAU+1.0/12.0,1.0)*6.0)%6
		var lift:=-.4*cos(beat)
		var depth:=1.0+.1*sin(j*2.3)
		var texel:=depth/f
		var body:=Vector2(x,y).round()+Vector2(.2,lift)
		var art:Texture2D=BIRDS[pose]
		c.draw_texture_rect(art,Rect2(body-BIRD_BODY*texel,art.get_size()*texel),false,tint)


func _diorama_hull() -> void:
	var c:=_hull_layer
	var permit:=Game.owned(selected)
	c.material=_crisp_mat if permit else _sil_mat
	var t:=_clock if Game.settings.motion else 0.0
	var f:=STAGE.size.x/480.0
	var open:=smoothstep(0,1,phase)
	var airborne:=1.0-smoothstep(.02,.43,open)
	var foot:=roundf(206*f)
	var pos:=Vector2(512+roundf(airborne*10),foot-roundf(airborne*(40.0+2.5*sin(t*2.4))))
	# Render the crisp redesigned Hi-Bit spaceship cleanly on the testing pad (NO broken legacy rooftop overlay!)
	Hulls.new(c,pos,t,1,SHIP_SCALE,selected).draw(2,1,open if permit else 0.0,.85*airborne,false,Callable(),_crew.amount if permit else 1)
	if not permit:
		return
	if climate>0 and open>.65:
		var show:=1.0 if not Game.settings.motion else smoothstep(0,.42,_equipment_age)
		var actual:=minf(open,.65+.35*show)
		Climate.Guard.new().paint(c,pos,t,SHIP_SCALE,actual,climate,_safe(),Climate._sheets[3],selected)


func _draw_floor_bar() -> void:
	var c:=_floor_bar
	# The dark floor belongs to the hangar. No instruction covers the sky.
	for j in range(14):
		c.draw_rect(Rect2(0,418+j*8.1,STAGE.size.x,8.5),Color(.025,.047,.096,.46+.034*j))
	c.draw_texture_rect(Art.texture(_skies[climate].moduleId),Rect2(14,443,55,55),false)
	if not _status_badge.is_empty():
		var wlabel:String=L10n.t(_labels.weather.text)
		var tx:float=80.0+Dial.TYPE.get_string_size(wlabel,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x+16.0
		var badge_txt:String=L10n.t(_status_badge)
		var bw:float=maxf(64.0,Dial.TYPE.get_string_size(badge_txt,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+22.0)
		var pill:=Rect2(clampf(tx,180.0,515.0),447,bw,25)
		c.draw_style_box(UI.box(Color(_status_tint,0.18),Color(_status_tint,0.75),12,1),pill)
		Dial.print_at(c,Vector2(pill.position.x,pill.position.y+18),badge_txt,16,_status_tint,pill.size.x,UI.CENTER,0)


func _draw() -> void:
	draw_rect(UI.RECT,Color("091222"))
	for i in range(160):
		var x:=posmod(i*89+179,1440)
		var y:=posmod(i*157+i*i*13,810)
		draw_rect(Rect2(x,y,2 if i%4==0 else 1,1),Color("91bac750"))
	# Sleek unified dark-slate fleet dock cradle
	draw_style_box(UI.box(Color("0d1a2ce8"),Color("3d5a74"),12,1),Rect2(24,640,956,142))
	draw_rect(Rect2(36,728,932,1),Color("2f4b66"))
	# Single-rim stage viewport frame
	draw_style_box(UI.box(Color("08111f"),Color("4d6d88"),10,2),STAGE.grow(3))
	Cast.item(self,Vector2(57,49),"hangar",3.85)
	Dial.print_at(self,Vector2(87,61),"星港船坞",30,IVORY,135,UI.CENTER,0)
	draw_rect(Rect2(355,25,2,48),Color("3b556e"))
	# Unified dark-slate single-rim starboard ship console (NO legacy beige parchment!)
	draw_style_box(UI.box(Color("0d192bf2"),Color("4d6d88"),14,1),PAPER)
	var spec:Dictionary=_ships[selected]
	var permit:=Game.owned(selected)
	Dial.print_at(self,Vector2(1026,74),"船籍  "+(str(spec.id) if permit else "？？？"),22,LEAF,153,HORIZONTAL_ALIGNMENT_LEFT,0)
	if not at_title:
		var coin_txt:String=L10n.t(_labels.coins.text)
		var coin_sz:int=L10n.fit(Dial.TYPE,coin_txt,148.0,24)
		var coin_w:float=Dial.TYPE.get_string_size(coin_txt,HORIZONTAL_ALIGNMENT_LEFT,-1,coin_sz).x
		var coin_x:float=clampf(1325.0-coin_w-16.0,1152.0,1268.0)
		Cast.item(self,Vector2(coin_x,64),"coin",2.35)
	if permit:
		for y in [184,307,476,556]:
			draw_rect(Rect2(1025,y,356,1),Color("2d4761"))
		Cast.item(self,Vector2(1040,327),"repair",2.2)
		draw_texture_rect(Art.texture(_skies[int(spec.guard)].moduleId),Rect2(1024,486,54,54),false)
		var pill:=Rect2(1090,521,50,20)
		draw_style_box(UI.box(Color("163048"),Color("52899e"),6,1),pill)
		Dial.print_at(self,Vector2(pill.position.x,pill.position.y+15),"原装",13,LEAF,pill.size.x,UI.CENTER,0)
	else:
		draw_rect(Rect2(1025,184,356,1),Color("2d4761"))
		var cx:=1203.0
		var cy:=386.0
		draw_circle(Vector2(cx,cy),56,Color("112238"))
		draw_arc(Vector2(cx,cy),56,0,TAU,48,Color("4b6a85"),2.0,true)
		draw_arc(Vector2(cx,cy-10),16,PI,TAU,20,Color("7e9bb5"),6,true)
		draw_rect(Rect2(cx-24,cy-8,48,38),Color("354c66"))
		draw_rect(Rect2(cx-21,cy-5,42,32),Color("54708c"))
		draw_circle(Vector2(cx,cy+8),5,INK)
		draw_rect(Rect2(cx-2.5,cy+10,5,11),INK)
		Dial.print_at(self,Vector2(1025,478),"？？？",28,BROWN,356,UI.CENTER,0)


static func _lock(b:Button,x:int,y:int) -> void:
	b.draw_rect(Rect2(x-6,y-13,12,9),INK)
	b.draw_rect(Rect2(x-4,y-11,8,8),GOLD)
	b.draw_rect(Rect2(x-2,y-9,4,5),INK)
	b.draw_rect(Rect2(x-10,y-6,20,15),INK)
	b.draw_rect(Rect2(x-8,y-5,16,12),Color("c6753a"))
	b.draw_rect(Rect2(x-7,y-5,14,9),Color("ffcb70"))
	b.draw_rect(Rect2(x-2,y-3,4,4),Color("3c2419"))
	b.draw_rect(Rect2(x-1,y,2,2),Color("3c2419"))


func _ship_mark(b:Button,index:int,hot:bool) -> void:
	var current:=index==selected
	var ready:=Game.owned(index)
	if index<_ship_arts.size():
		var art:=_ship_arts[index]
		art.material=null if ready else _sil_mat
		art.position.y=10-(3 if (hot or current) and ready and Game.settings.motion else 0)
		if ready:
			art.modulate=Color(1.08,1.06,1.02,1.0) if current else (Color.WHITE if hot else Color(0.76,0.80,0.88,0.94))
		else:
			art.modulate=Color(0.92,0.95,1.0,0.92) if (current or hot) else Color(0.74,0.78,0.84,0.88)
	if current:
		b.draw_style_box(UI.box(Color("1c3552"),GOLD,10,2),Rect2(4,2,180,128))
		b.draw_texture_rect(Hulls.SOFT_GLOW,Rect2(14,-6,160,114),false,Color("ffda88",0.44 if ready else 0.16))
		b.draw_rect(Rect2(14,4,160,2),Color("ffe4a0",0.55))
	elif hot:
		b.draw_style_box(UI.box(Color("142840"),Color("6da0c4"),10,1),Rect2(4,2,180,128))
		b.draw_texture_rect(Hulls.SOFT_GLOW,Rect2(24,2,140,98),false,Color("8ee8ff",0.18 if ready else 0.08))
	else:
		b.draw_style_box(UI.box(Color("0b1626c0"),Color("28405a"),10,1),Rect2(4,2,180,128))
	if not ready:
		_lock(b,162,22)
	elif not at_title and index==int(Game.s.get("hull",0)):
		b.draw_style_box(UI.box(Color("0d2b2e"),LEAF,5,1),Rect2(12,8,12,10))
		b.draw_rect(Rect2(15,11,6,4),LEAF)
	var label_txt:=str(_ships[index].name) if ready else "？？？"
	Dial.print_at(b,Vector2(0,117),label_txt,21,GOLD if current else (IVORY if ready else UI.DIM),188,UI.CENTER,0)


func _draw_stat_bar(b:Button,j:int,spec:Dictionary) -> void:
	var raw:float=[float(spec.seats),float(spec.fuel),float(spec.weight),float(spec.drill),float(spec.burn)][j]
	var ratios:=[raw/4.0,raw/16.0,raw/1.30,raw/1.30,raw/1.30]
	var value_txt:String=[str(int(spec.seats)),str(int(spec.fuel)),"%d%%"%roundi(spec.weight*100),"%d%%"%roundi(spec.drill*100),"%d%%"%roundi(spec.burn*100)][j]
	var bright:=roundi(raw*100.0)
	var score:=0 if j<2 else signi((bright-100)*(-1 if j==4 else 1))
	var fill_col:=Color("4de2c8") if score>0 else (Color("ff886b") if score<0 else Color("f0be6a"))
	if j<2:fill_col=Color("58dce8") if j==0 else Color("f0be6a")
	Cast.item(b,Vector2(11,10),STAT_ICONS[j],1.45)
	Dial.print_at(b,Vector2(26,16),TITLES[j],16,BROWN,58,HORIZONTAL_ALIGNMENT_LEFT,0)
	var track:=Rect2(88,5,196,11)
	b.draw_style_box(UI.box(Color("091424"),Color("324d66"),5,1),track)
	var frac:=clampf(float(ratios[j]),0.08,1.0)
	var bar_w:=roundf((track.size.x-2.0)*frac)
	b.draw_style_box(UI.box(fill_col,Color(0,0,0,0),4,0),Rect2(track.position.x+1,track.position.y+1,bar_w,track.size.y-2))
	if bar_w>8:
		b.draw_rect(Rect2(track.position.x+3,track.position.y+2,bar_w-4,2),fill_col.lightened(0.28))
	if j>=2:
		var tick_x:=roundf(track.position.x+track.size.x*(1.0/1.30))
		b.draw_rect(Rect2(tick_x,track.position.y-1,2,track.size.y+2),Color("86a4bf"))
	Dial.print_at(b,Vector2(290,16),value_txt,17,LEAF if score>0 else (RUST if score<0 else TEXT),64,UI.RIGHT,0)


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
			b.draw_style_box(UI.box(Color("1c354ee8") if hot else Color("14283ee0"),GOLD if chosen_weather else Color("5c819e"),9,2 if chosen_weather else 1),Rect2(4,1,62,58))
		b.draw_texture_rect(Art.texture(_skies[index].moduleId),Rect2(12,6+delta,46,46),false,Color.WHITE if chosen_weather or hot else Color("bed6f0"))
		if not at_title and index==int(Game.s.get("climate",0)):
			b.draw_rect(Rect2(54,7,8,8),INK)
			b.draw_rect(Rect2(55,8,6,6),LEAF)
		return
	if key.begins_with("stat"):
		if Game.owned(selected):
			_draw_stat_bar(b,key.right(1).to_int(),spec)
		return
	match key:
		"home":
			var text:=L10n.t(str(sky.name))
			if choose_origin and departure_seed!=0:text=L10n.t("首站")+" "+text
			if not at_title and not _local():text+="  "+L10n.t("预览")
			var font_px:=24
			while font_px>17 and Dial.TYPE.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x>184:
				font_px-=1
			var w:=minf(227.0,Dial.TYPE.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x+48)
			b.draw_style_box(UI.box(Color("1a324ae8") if hot else Color("0c1a2de0"),GOLD if hot else Color("4a6a84"),8,1),Rect2(0,delta,w,47))
			b.draw_rect(Rect2(12,19+delta,8,8),LEAF if _local() else GOLD)
			Dial.print_at(b,Vector2(30,32+delta),text,font_px,IVORY,191,HORIZONTAL_ALIGNMENT_LEFT,0)
		"fold","trial":
			b.draw_style_box(UI.box(Color("1c344ce8") if hot else Color("0c1a2de0"),GOLD if hot else Color("4a6a84"),8,1),rect)
			var text:=("起飞" if deployed else "降落") if key=="fold" else ("模拟关闭" if _safe() else "模拟通电")
			if key=="fold":
				Dial.mark(b,"land",Vector2(28,24+delta),GOLD,.88)
				Dial.print_at(b,Vector2(48,33+delta),text,22,IVORY,67,UI.CENTER,0)
			else:
				Dial.print_at(b,Vector2(0,34+delta),text,20,GOLD if hot else IVORY,b.size.x,UI.CENTER,0)
		"back":
			b.draw_style_box(UI.box(Color("263d55") if hot else Color("132438"),GOLD if hot else Color("4d6d88"),8,1),rect.grow(-2))
			Dial.mark(b,"close",Vector2(23,24+delta),GOLD if hot else IVORY,.86)
		"book":
			b.draw_style_box(UI.box(Color("1a324ae0") if hot else Color("102236c0"),GOLD if hot else Color("4a6a84"),8,1),Rect2(4,2+delta,b.size.x-8,b.size.y-4))
			Dial.print_at(b,Vector2(0,28+delta),"图鉴",19,GOLD if hot else LEAF,b.size.x,UI.CENTER,0)
		"buy","deploy":
			var main:=key=="deploy"
			var fill:=Color("c7582a" if main else "d9993c")
			var ink:=Color("fff8e8") if main else Color("121b2b")
			var rim:=GOLD if not b.disabled else Color("3b526a")
			if b.disabled:
				fill=Color("182638")
				ink=Color("69829c")
			elif hot:
				fill=fill.lightened(.12)
			b.draw_style_box(UI.box(fill,rim,10,2 if not b.disabled else 1),rect)
			if main:
				var text:=_current()
				if not Game.owned(selected):_lock(b,98,32+delta)
				Dial.print_at(b,Vector2(0,39+delta),text,23,ink,b.size.x,UI.CENTER,0)
			else:
				var price:=int(sky.cost)
				Cast.item(b,Vector2(74,25+delta),"coin",1.95)
				Dial.print_at(b,Vector2(12,32+delta),"加装",20,ink,54,UI.CENTER,0)
				Dial.print_at(b,Vector2(92,32+delta),str(price),23,ink,61,UI.CENTER,0)
