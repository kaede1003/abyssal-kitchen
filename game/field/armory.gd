extends Control
## The same refit console as the crew page. Both the cabin and the dive
## open it, but fabrication always consumes the actual surface stock.
signal closed
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Gear=preload("res://game/world/arsenal.gd")
const Cast=preload("res://game/art/cast.gd")
const Robot=preload("res://game/art/robot.gd")
const Gems=Gear.Gems
const Jewel=preload("res://game/field/jewel_dial.gd")
var dial: Control
const DEVICE=preload("res://game/field/images/refit.png")
const PLATE:=Rect2(150,44,1107,738)
const IDS:=Gear.WEAPONS+Gear.PARTS
const SPOTS:=[Vector2(368,274),Vector2(442,216),Vector2(533,194),Vector2(624,216),
	Vector2(698,274),Vector2(340,390),Vector2(724,390),Vector2(365,499),Vector2(699,499)]
const GOLD:=Color("ffcf76")
const PAPER:=Color("ffefd1")
const MINT:=Color("85ffdb")
const BLUE:=Color("a6d2e5")
const SHADE:=Color("12223b")
const RED:=Color("ff8773")
const SUMMARY:={
	"blade":["近身横扫，能同时击中多敌。","迎着守卫蓄力的最后一刻格挡。"],
	"pulse":["单发速射，适合远距离迎战。","命中蓄力中的守卫可打出三倍伤害。"],
	"scatter":["扇形齐射，弹丸可集中命中。","贴近目标，再扣下扳机。"],
	"lance":["瞄准一排敌人，一击贯穿。","射程远，两次射击间隔较长。"],
	"arc":["电流会跳向附近的其他目标。","每次跳转，伤害降低三成。"],
	"overdrive":["缩短攻击间隔，连续出击。","主手与副手同时生效。"],
	"focus":["延长武器射程和刀刃的扫幅。","霰星铳的弹道也会收拢。"],
	"siphon":["击伤敌人时，修复机体耐久。","每 1.35 秒最多触发一次。"],
	"ward":["抵消部分伤害，保护机体。","缺氧时仍需及时补给。"]
}
var underground:=false
var selected:=""
var buttons:Dictionary={}
var _clock:=0.0
var _flare:=0.0
var _trial:=0.0
var _feedback:=""
var _message_time:=0.0
var _dismissed:=false
var _stats:Dictionary={}
var _cost:Dictionary={}
var _level:=0
var _armed:=false


func setup(below:bool) -> void:
	underground=below
	selected=Game.s.weapon


func _ready() -> void:
	size=UI.RECT.size
	mouse_filter=Control.MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	if selected.is_empty():setup(false)
	_button("Close",Rect2(1353,48,68,68),handle_back,"收起武装台    Esc")
	_button("Jewels",Rect2(409,332,247,64),_jewels,"镶嵌宝石    R")
	_button("Try",Rect2(414,401,235,221),_fire,"试用武器    空格")
	for i in IDS.size():
		_button(IDS[i],Rect2(SPOTS[i]-Vector2(43,43),Vector2(86,87)),_select.bind(IDS[i]))
	_button("Use",Rect2(904,465,141,59),_install.bind(false))
	_button("Spare",Rect2(1054,465,144,59),_install.bind(true))
	_button("Bench",Rect2(946,545,245,80),_build)
	_button("Stock",Rect2(901,410,296,55),Callable())
	_refresh()


func _button(id:String,box:Rect2,action:Callable,help:="") -> void:
	var b:=Button.new()
	b.name=id
	b.focus_mode=Control.FOCUS_NONE
	for skin in ["normal","hover","pressed","focus","disabled"]:
		b.add_theme_stylebox_override(skin,StyleBoxEmpty.new())
	if action.is_valid():
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.pressed.connect(action)
	b.mouse_entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	UI.place(self,b,box,Control.MOUSE_FILTER_STOP)
	buttons[id]=b
	_hint(id,help)


func _hint(id:String,value:String) -> void:
	UI.tip(buttons[id],value)
	buttons[id].accessibility_name=value.get_slice("\n",0)


func _hot(id:String) -> bool:
	return buttons[id].visible and buttons[id].is_hovered()


func _refresh() -> void:
	_level=Gear.level(Game.s,selected)
	_stats=Gear.profile(Game.s,selected if selected in Gear.WEAPONS else Game.s.weapon)
	_cost=Game.upgrade_cost(selected)
	_armed=selected in Game.s.modules
	var part:=selected in Gear.PARTS
	buttons.Jewels.visible=not part and _level>0
	for id in IDS:
		var level:=Gear.level(Game.s,id)
		var caption:="图纸" if level==0 else "%d 级"%level
		var ammo:=Gear.Magazines.tip(Game.s,id)
		_hint(id,"%s    ·    %s\n%s"%[Gear.LABELS[id],caption,Gear.DESCRIPTIONS[id]+preload("res://game/world/reef_gun.gd").suffix(Game.s,id)]+("\n"+ammo if not ammo.is_empty() else ""))
	buttons.Use.visible=_level>0
	buttons.Spare.visible=_level>0 and not part
	buttons.Use.size.x=294 if part else 141
	_hint("Use",("卸下配件" if _armed else "装上配件") if part else "设为主手    回车")
	_hint("Spare","设为副手    Shift + 回车")
	var available:=not underground and not _cost.is_empty()
	buttons.Bench.visible=available
	buttons.Stock.visible=available
	if available:
		var hint:String=("制造" if _level==0 else "强化")+"    "+Gear.LABELS[selected]+"    F"
		if _level>0 and selected in Gear.WEAPONS:
			hint+="\n攻击   %d → %d"%[_stats.power,Gear.POWER[selected][_level]]
		if _cost.has("carapace"):hint+="\n首领甲核与钻头和修船共用，次日可再战。"
		var missing:=Game.cost_text(_cost,true)
		hint+="\n"+("材料齐备" if missing.is_empty() else "还缺  "+missing)
		_hint("Bench",hint)
		var materials:=PackedStringArray()
		for id in _cost:
			materials.append("%s  需 %d，已备 %d" % [Game.item_name(id),_cost[id],Game.count(id)])
		_hint("Stock","所需材料\n"+"\n".join(materials))
	queue_redraw()


func _jewels()->void:
	if is_instance_valid(dial) or not buttons.Jewels.visible:return
	dial=Jewel.new()
	dial.gun=selected
	dial.closed.connect(_close_dial)
	UI.place(self,dial,UI.RECT,Control.MOUSE_FILTER_STOP)
	Sound.fx("open")

func _close_dial()->void:
	remove_child(dial)
	dial.queue_free()
	dial=null
	_refresh()
	Sound.fx("back")

func handle_back() -> bool:
	if is_instance_valid(dial):
		_close_dial()
		return true
	if not _dismissed:
		_dismissed=true
		Sound.fx("back")
		closed.emit()
	return true


func _message(text:String) -> void:
	_feedback=text
	_message_time=1.6
	queue_redraw()


func _select(id:String) -> void:
	selected=id
	_message_time=0
	_trial=0
	Sound.fx("select")
	_refresh()


func _fire() -> void:
	if _trial>.12:return
	_trial=.43
	var id:String=selected if selected in Gear.WEAPONS else Game.s.weapon
	Sound.fx({"blade":"swing","pulse":"shoot","scatter":"blast","lance":"charge","arc":"seal"}[id])
	queue_redraw()


func _install(secondary:bool) -> void:
	if _level<=0:return
	if selected in Gear.PARTS:
		if not Gear.toggle(Game.s,selected):
			_message("两个槽位已满，先卸下一件")
			Sound.fx("deny")
			return
	elif not Gear.equip(Game.s,selected,secondary):
		return
	_message_time=0
	_flare=.30
	_refresh()
	Game.save_game()
	Sound.fx("servo")


func _build() -> void:
	if underground or _cost.is_empty() or _flare>0:return
	if not Game.upgrade(selected):
		_message("还缺  "+Game.cost_text(_cost,true))
		Sound.fx("deny")
		return
	_flare=.40
	_message_time=0
	_refresh()


func _input(e:InputEvent) -> void:
	if is_instance_valid(dial) or _dismissed or not is_visible_in_tree() or not e is InputEventKey or not e.pressed or e.echo:return
	var viewport:=get_viewport()
	match e.keycode:
		KEY_ESCAPE: handle_back()
		KEY_LEFT,KEY_A,KEY_UP:_select(IDS[posmod(IDS.find(selected)-1,IDS.size())])
		KEY_RIGHT,KEY_D,KEY_DOWN:_select(IDS[posmod(IDS.find(selected)+1,IDS.size())])
		KEY_ENTER,KEY_KP_ENTER: _install(e.shift_pressed)
		KEY_SPACE: _fire()
		KEY_R:_jewels()
		KEY_F: _build()
		KEY_Q:
			Gear.swap(Game.s)
			Game.save_game()
			_select(Game.s.weapon)
		KEY_X:handle_back()
		_:return
	viewport.set_input_as_handled()


func _process(dt:float) -> void:
	if _dismissed:return
	if Game.settings.motion:_clock+=dt
	elif _flare<=0 and _trial<=0 and _message_time<=0:return
	_flare=maxf(0,_flare-dt)
	_trial=maxf(0,_trial-dt)
	_message_time=maxf(0,_message_time-dt)
	queue_redraw()


func _letter(p:Vector2, value:String, fs:int, color:Color, width:float, align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	value=L10n.t(value)
	while fs>15 and UI.FONT.get_string_size(value,0,-1,fs).x>width:fs-=1
	draw_string(UI.FONT,p.round(),value,align,width,fs,color)


func _socket(i:int) -> void:
	var at:Vector2=SPOTS[i]
	var id:String=IDS[i]
	var current:=id==selected
	var r:=38.0 if current else (35.0 if _hot(id) else 32.0)
	var rank:=Gear.level(Game.s,id)
	var weapon:=id in Gear.WEAPONS
	var used:bool=id==Game.s.weapon or id==Gear.spare(Game.s) or id in Game.s.modules
	var tone:Color=Gear.TINT[id]
	if current:
		draw_circle(at,r+10,Color(tone,.12+_flare))
		draw_circle(at,r+6,Color(tone,.37+_flare))
	draw_circle(at+Vector2(0,5),r+4,Color("150d2077"))
	draw_circle(at,r+4,Color("1e192b"),true,-1,true)
	draw_circle(at,r+2,GOLD if current else Color("9d603b"),true,-1,true)
	draw_circle(at,r,Color("13534e") if used else SHADE,true,-1,true)
	draw_arc(at,r+1,3.47,5.3,22,Color("fff1bd"),2.7,true)
	Cast.item(self,at,id,(4.62 if weapon else 4.0)*(1.08 if current else 1.0))
	if rank==0:
		var p:=at+Vector2(25,18)
		draw_circle(p,11,Color("152033"))
		draw_arc(p-Vector2(0,2),4.5,PI,TAU,16,GOLD,2.5,true)
		draw_rect(Rect2(p-Vector2(7,2),Vector2(14,10)),GOLD)
		draw_rect(Rect2(p+Vector2(-1,1),Vector2(3,4)),SHADE)
	else:
		for j in rank:
			var v:=at+Vector2(12*(j-(rank-1)*.5),r+3)
			draw_colored_polygon(PackedVector2Array([v+Vector2(-5,0),v+Vector2(0,-5),v+Vector2(5,0),v+Vector2(0,5)]),GOLD)
	if used:
		var pin:=at+Vector2(25,-25)
		draw_circle(pin,14,Color("142036"))
		draw_circle(pin,12,MINT if id!=Gear.spare(Game.s) else GOLD)
		if weapon:
			_letter(pin+Vector2(-12,6),"主" if id==Game.s.weapon else "副",17,SHADE,24,UI.CENTER)
		else:
			draw_polyline(PackedVector2Array([pin+Vector2(-6,0),pin+Vector2(-2,4),pin+Vector2(6,-4)]),SHADE,3,true)


func _portrait() -> void:
	var gun:String=selected if selected in Gear.WEAPONS else Game.s.weapon
	var progress:=1-_trial/.43
	var armed:=_trial>0.0
	var p:=Vector2(497,642)
	for i in range(6):
		draw_rect(Rect2(p+Vector2(-60-i*3,i),Vector2(122+i*6,1)),Color("14112588"))
	Robot.draw(self,p,_clock,1,"shoot" if armed else "aim",gun,9.65,-.25+sin(_clock*2)*.035,
		Robot.current_look(self),progress)
	if buttons.Jewels.visible:
		var pair:=Gems.installed(Game.s,selected)
		var hot:=_hot("Jewels")
		var at:=Vector2(532,363)
		draw_colored_polygon(PackedVector2Array([at+Vector2(-118,0),at+Vector2(-96,-24),at+Vector2(96,-24),at+Vector2(118,0),at+Vector2(96,24),at+Vector2(-96,24)]),Color("28525c") if hot else Color("102938"))
		for i in 2:
			var spot:=at+Vector2(-74+i*148,0)
			draw_circle(spot,20,SHADE)
			draw_arc(spot,20,0,TAU,32,GOLD if hot else Color("6697a6"),1.8)
			if pair.size()>i:Gems.icon(self,spot,pair[i],32)
			else:_letter(spot+Vector2(-12,6),"+",18,BLUE,24,UI.CENTER)
		_letter(at+Vector2(-51,7),"镶嵌宝石",21,GOLD if hot else PAPER,102,UI.CENTER)
	_letter(Vector2(392,314),["未装配件","可再装一件","配件已装满"][Game.s.modules.size()],22,MINT,280,UI.CENTER)
	for sign_x in [-1,1]:
		var v:=Vector2(532+sign_x*82,306)
		draw_line(v,v+Vector2(sign_x*29,0),Color("6ecfc97d"),2)
		draw_circle(v,2.5,MINT)


func _benefit(rank:int) -> String:
	var amount:float=Gear.BONUSES[selected][rank-1]
	if selected=="siphon":return "+%d"%int(amount)
	return "%s%d%%"%["+" if selected=="focus" else "−",roundi(amount*100)]


func _numbers() -> void:
	if selected in Gear.WEAPONS:
		var power:=str(_stats.power)
		if selected=="scatter":power+=" × %d"%_stats.count
		var kind:String={"blade":"横扫","pulse":"速射","scatter":"扇形","lance":"贯穿 3 体","arc":"连锁 3 体"}[selected]
		_letter(Vector2(910,303),"攻击",20,BLUE,57)
		_letter(Vector2(968,303),power,21,GOLD,99)
		_letter(Vector2(1061,303),kind,20,MINT,128,UI.RIGHT)
		_letter(Vector2(910,338),"射程 %.1f 米" % (_stats.reach/20.0),20,PAPER,139)
		_letter(Vector2(1043,338),"间隔 %.2f 秒"%_stats.cooldown,20,PAPER,146,UI.RIGHT)
	else:
		var caption:String={"overdrive":"攻击间隔","focus":"射程","siphon":"耐久修复","ward":"受到伤害"}[selected]
		_letter(Vector2(910,303),caption,21,BLUE,125)
		var val:=_benefit(maxi(1,_level))
		if _level>0 and _level<4:val+="  →  "+_benefit(_level+1)
		_letter(Vector2(1023,303),val,22,GOLD,166,UI.RIGHT)
		_letter(Vector2(910,338),"已装配" if _armed else "配件",19,MINT,130)
		_letter(Vector2(1052,338),["两处空槽","一处空槽","槽位已满"][Game.s.modules.size()],19,PAPER,137,UI.RIGHT)


func _stock() -> void:
	if not buttons.Stock.visible:
		var info:="返回地表后可制造与强化" if underground and _level<4 else "已达最高等级"
		_letter(Vector2(904,450),info,19,BLUE,290,UI.CENTER)
		return
	var count:=_cost.size()
	var width:=290.0/count
	for i in count:
		var id:String=_cost.keys()[i]
		var pos:=Vector2(905+i*width,439)
		var required:=int(_cost[id])
		var owned:=Game.count(id)
		var text:=str(required) if id=="credits" else "× %d"%required
		Cast.item(self,pos+Vector2(16,0),"coin" if id=="credits" else id,2.4)
		_letter(pos+Vector2(36,7),text,19,GOLD if owned>=required else RED,width-37)


func _actions() -> void:
	if _message_time>0.0:
		_letter(Vector2(903,503),_feedback,19,RED,294,UI.CENTER)
	elif _level<=0:
		var ready:=Game.has(_cost)
		var caption:="材料齐备" if ready else "还缺  "+Game.cost_text(_cost,true)
		if underground:caption="未制造"
		_letter(Vector2(903,503),caption,20,MINT if ready else RED,294,UI.CENTER)
	else:
		for id in ["Use","Spare"]:
			var button:Button=buttons[id]
			if not button.visible:continue
			var center:=button.position+button.size*.5
			var caption:String="设为主手" if id=="Use" else "设为副手"
			var used:bool=Game.s.weapon==selected if id=="Use" else Gear.spare(Game.s)==selected
			if selected in Gear.PARTS:
				used=_armed
				caption="卸下配件" if used else "装上配件"
			elif used:
				caption="当前主手" if id=="Use" else "当前副手"
			var color:=GOLD if _hot(id) else (MINT if used else PAPER)
			_letter(center+Vector2(-66,7),caption,21,color,132,UI.CENTER)
			draw_line(center+Vector2(-42,15),center+Vector2(42,15),Color(color,.82 if _hot(id) else .41),2.5)
	var knob:="制造" if _level==0 else "强化"
	if not buttons.Bench.visible:knob="满级" if _level==4 else "锁定"
	var bright:bool=_hot("Bench") or (buttons.Bench.visible and Game.has(_cost))
	if bright:
		var mid:=Vector2(1154,586)
		draw_circle(mid,34,Color("ffec8223"))
		draw_arc(mid,32,0,TAU,40,Color(GOLD,.84+.15*sin(_clock*4)),2.1,true)
		draw_line(Vector2(958,607),Vector2(1014,607),Color("ffd573"),2.0)
	if _hot("Bench"):draw_circle(Vector2(1064,587),24,Color("ffec8265"))
	_letter(Vector2(954,598),knob,24,Color("4c1a10") if bright else Color("793019"),66,UI.CENTER)


func _draw() -> void:
	draw_rect(UI.RECT,Color("070d1b"))
	draw_texture_rect(DEVICE,PLATE,false)
	Cast.item(self,Vector2(67,72),"repair",3.7)
	_letter(Vector2(101,83),"武装台",29,GOLD,196)
	Cast.item(self,Vector2(1184,74),"coin",2.7)
	_letter(Vector2(1210,82),str(Game.s.credits),23,GOLD,118)
	Dial.mark(self,"close",Vector2(1387,82),GOLD if _hot("Close") else PAPER,1.12)
	_portrait()
	for i in IDS.size():_socket(i)
	_letter(Vector2(909,266),Gear.LABELS[selected],27,MINT,193)
	_letter(Vector2(1089,265),"图纸" if _level==0 else "%d 级"%_level,20,GOLD,99,UI.RIGHT)
	_numbers()
	for i in 2:_letter(Vector2(910,374+i*26),SUMMARY[selected][i],19,PAPER,281)
	_stock()
	_actions()
