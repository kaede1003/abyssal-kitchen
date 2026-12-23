extends Control
## One actionable hint at a time. Derive the next step from the existing
## voyage state so a saved game resumes its lesson without another ledger.
const Ink=preload("res://game/ui/breeze.gd")
const UI=preload("res://game/ui/ui.gd")
var camp:Control
var prompt:String
var shortcut:String
var symbol:String
var action:Callable
var elapsed:=0.
var key:Button


static func offer(host:Control)->void:
	var s:=Game.s
	if not Game.playing or s.day>5 or int(s.get("total_days",0))>5:return
	var cue:=new()
	cue.camp=host
	if s.evening:
		cue._choose("dinner","把收获做成晚餐","Enter",host._primary)
	elif s.stats.get("dives",0)==0:
		cue._choose("drill","下井找第一餐的食材","Enter",host._primary)
	elif s.clues>=2 and s.shop.hangar<1:
		cue._choose("hangar","装机库，迎接星际食客","2",host.open_book.bind(1,"hangar"))
	elif s.gear.rope==1 and s.stats.get("dives",0)>=2:
		cue._choose("rope","加长绞绳，去更深处","1",host.open_book.bind(0,"rope"))
	elif s.get("protection",{}).get("bit",0)==0:
		cue._choose("armor","检查深层抗压罩","U",host.open_device.bind("protection"))
	else:
		cue.free()
		return
	cue.name="FirstShift"
	UI.place(host.hud,cue,Rect2(533,152,374,54))


func _choose(icon:String,caption:String,hotkey:String,go:Callable)->void:
	symbol=icon
	prompt=caption
	shortcut=hotkey
	action=go


func _ready()->void:
	key=Ink.key(self,Rect2(Vector2.ZERO,size),_activate,"",_ink)
	key.name="NextAction"
	key.accessibility_name=prompt
	visible=Game.settings.hints


func _activate()->void:
	if not is_instance_valid(camp.overlay) and action.is_valid():action.call()


func _process(dt:float)->void:
	visible=Game.settings.hints
	if not is_visible_in_tree() or not Game.settings.motion or elapsed>=6.:return
	elapsed+=dt
	key.queue_redraw()


func _ink(b:Button)->void:
	var light:=Ink.Gold if b.is_hovered() else Ink.Brass
	var glow:=.5+.5*sin(elapsed*4.) if Game.settings.motion and elapsed<6. else .4
	var border:=PackedVector2Array([Vector2(1,27),Vector2(14,4),Vector2(358,4),Vector2(373,27),Vector2(358,50),Vector2(14,50)])
	b.draw_colored_polygon(border,Color("0b182af2"))
	border.append(border[0])
	b.draw_polyline(border,Color(light,.58+glow*.28),1.8,true)
	UI.Cast.item(b,Vector2(32,27),symbol,2.35)
	Ink.text(b,Vector2(55,34),prompt,20,Ink.White,227,UI.CENTER)
	b.draw_style_box(UI.box(Color("192d42"),Color(light,.78),6,1),Rect2(289,11,63,31))
	Ink.text(b,Vector2(289,33),shortcut,17,Ink.Gold,63,UI.CENTER)
