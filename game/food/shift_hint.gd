extends Control
## A short first-service cue independent of the shift clock and its save.
## The last guests can still be walking to the shuttle after paying.
const Ink=preload("res://game/ui/breeze.gd")
const UI=preload("res://game/ui/ui.gd")
var text_line:=""
var shortcut:=""
var symbol:=""
var flash:=0.
var action:Button


func attach(layer:Control,board:bool,trigger:Callable)->void:
	name="ShiftHint"
	UI.place(layer,self,Rect2(506,115 if board else 15,428,51))
	action=UI.button(self,"",Rect2(Vector2.ZERO,size),trigger,"bare")
	action.name="GuidedAction"
	action.mouse_entered.connect(queue_redraw)
	action.mouse_exited.connect(queue_redraw)


func update(stage:String,shift,waiting:bool)->void:
	var tutorial:bool=Game.settings.hints and int(Game.s.stats.get("nights",0))==0
	if stage=="service" and waiting:
		if not tutorial and flash<=0.:
			hide()
		else:
			var flying:bool=shift.d.shuttle.phase!="away" and shift.all_seats_clear()
			_set_line("接驳艇离港后自动结账。" if flying else "客人离席后自动结账","shuttle" if flying else "coin")
	elif not tutorial:
		hide()
	elif stage=="prep":
		_set_line("选好招牌，敲铃开张","bell","Enter")
	elif stage=="report":
		_set_line("收摊，迎接新的一天","sun","Enter")
	elif shift.urgent()>=0 and shift.d.ticket<0:
		_set_line("点餐单，或优先接急单","dinner","空格")
	elif shift.active("chef")>=0 and shift.d.report.served==0:
		_set_line("接单后自动烹饪、上菜、收款。","stove")
	elif shift.d.report.served==0 and shift.d.index<=1:
		_set_line("等客人入座，再接单","dinner")
	else:
		hide()


func feedback()->void:
	flash=1.5
	queue_redraw()


func advance(seconds:float,stage:String,shift,waiting:bool)->void:
	if flash<=0.:return
	flash=maxf(0.,flash-seconds)
	if flash<=0.:update(stage,shift,waiting)
	else:queue_redraw()


func _set_line(line:String,icon:String,legend:="")->void:
	show()
	if text_line==line and shortcut==legend:return
	text_line=line
	symbol=icon
	shortcut=legend
	action.visible=not shortcut.is_empty()
	action.accessibility_name=line
	queue_redraw()


func _draw()->void:
	if text_line.is_empty():return
	var hot:=action.visible and action.is_hovered()
	var color:=Ink.Gold if flash>0. or shortcut=="Enter" or hot else Ink.Aqua
	var dip:=2 if Game.settings.motion and flash>1.24 else 0
	var width:=size.x
	var at:=Vector2(0,dip)
	var pts:=PackedVector2Array([Vector2(0,24),Vector2(15,2),Vector2(width-15,2),Vector2(width,24),Vector2(width-15,47),Vector2(15,47)])
	for j in pts.size():pts[j]+=at
	draw_colored_polygon(pts,Color("f3dfadfa") if hot else Color("faf1dcf6"))
	pts.append(pts[0])
	draw_polyline(pts,Color(color,.85 if flash>1. else .68),1.8,true)
	UI.Cast.item(self,at+Vector2(34,25),symbol,2.4)
	var key_w:=0 if shortcut.is_empty() else 76
	Ink.text(self,at+Vector2(55,32),text_line,21,Ink.White,width-78-key_w,UI.CENTER)
	if key_w>0:
		draw_style_box(UI.box(Color("eedcb6"),Color(color,.78),6,1),Rect2(at+Vector2(width-90,9),Vector2(66,31)))
		Ink.text(self,at+Vector2(width-90,31),shortcut,18,color,66,UI.CENTER)
