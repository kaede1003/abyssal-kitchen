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
	elif s.site_x==0 and s.stats.get("dives",0)==1:
		cue._choose("compass","换个井口找新矿脉","A  D",host._drive.bind(1))
	elif s.get("protection",{}).get("bit",0)==0:
		cue._choose("armor","检查破层钻头","U",host.open_device.bind("protection"))
	else:
		cue.free()
		return
	cue.name="FirstShift"
	UI.place(host.hud,cue,Rect2(533,134,374,57))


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
	var light:=Ink.Gold if b.is_hovered() else Ink.Aqua
	var glow:=.5+.5*sin(elapsed*4.) if Game.settings.motion and elapsed<6. else .4
	var border:=PackedVector2Array([Vector2(1,28),Vector2(14,5),Vector2(358,5),Vector2(373,28),Vector2(358,51),Vector2(14,51)])
	b.draw_colored_polygon(border,Color("0e2235f2"))
	border.append(border[0])
	b.draw_polyline(border,Color(light,.38+glow*.25),1.6,true)
	UI.Cast.item(b,Vector2(32,28),symbol,2.4)
	Ink.text(b,Vector2(55,36),prompt,21,Ink.White,227,UI.CENTER)
	b.draw_style_box(UI.box(Color("1f3a4b"),Color(light,.7),6,1),Rect2(289,12,63,32))
	Ink.text(b,Vector2(289,35),shortcut,18,light,63,UI.CENTER)
