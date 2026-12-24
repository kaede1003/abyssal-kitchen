extends Control
## Bounded list of cuts. A choice loads the recorded state at the start of
## that segment. We never pretend the snapshot supports seeking within it.
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const L=preload("res://game/ui/ledger.gd")
const P=preload("res://game/replay/projector.gd")
const Shelf=preload("res://game/replay/shelf.gd")
const COUNT:=7
var host
var offsets:=PackedInt32Array()
var page:=0
var ticks:=PackedFloat32Array()


func reset(controller)->void:
	host=controller
	offsets.clear()
	ticks.clear()
	var mark:=0
	for part in host.info.get("parts",[]):
		offsets.append(mark)
		mark+=int(part.ticks)
	# The rail has room for around a hundred marks regardless of tape size.
	for start in offsets:
		var fraction:=start/float(maxi(mark,1))
		if ticks.is_empty() or fraction-ticks[-1]>=.009:ticks.append(fraction)
	hide()


func pick(fraction:float)->int:
	if offsets.is_empty():return -1
	var tick:=floori(clampf(fraction,0.,1.)*int(host.info.total))
	return clampi(offsets.bsearch(tick,false)-1,0,offsets.size()-1)


func toggle()->void:
	if visible:
		hide()
	elif not offsets.is_empty():
		page=maxi(host.index,0)/COUNT
		_render()
		show()


func _jump(i:int)->void:
	hide()
	host.jump(i)


func _turn(dir:int)->void:
	var last:=maxi(0,offsets.size()-1)/COUNT
	page=clampi(page+dir,0,last)
	_render()


func _gui_input(e:InputEvent)->void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP:_turn(-1)
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN:_turn(1)
		else:return
		accept_event()


func _render()->void:
	UI.clear(self)
	Ink.backplate(self,Rect2(Vector2.ZERO,size),.98)
	L.label(self,"选择章节",30,10,218,49,23,Ink.White)
	if offsets.size()>COUNT:
		for dir:int in [-1,1]:
			var b:=Ink.key(self,Rect2(308 if dir<0 else 497,7,58,54),_turn.bind(dir),
				"上一页    ←" if dir<0 else "下一页    →",_pager.bind(dir))
			b.name="Earlier" if dir<0 else "Later"
			b.disabled=page==0 if dir<0 else (page+1)*COUNT>=offsets.size()
		L.label(self,"第 %d 页"%(page+1),369,8,125,52,19,Ink.Aqua,UI.CENTER)
	L.rule(self,25,63,size.x-50)
	for i in range(COUNT*page,mini(COUNT*(page+1),offsets.size())):
		var title:String=host.info.parts[i].title
		var b:=Ink.key(self,Rect2(13,72+51*(i%COUNT),size.x-26,49),_jump.bind(i),title,_line.bind(i))
		b.name="Chapter"+str(i)
		var text:=L.label(b,title,83,2,336,45,19,Ink.White)
		text.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS


func _line(b:Button,i:int)->void:
	var chosen:bool=host.index==i
	if chosen or b.is_hovered():
		P.Dial.badge(b,Rect2(Vector2.ZERO,b.size),Color("eed9aa") if chosen else Color("f6e7c4"))
	if chosen:L._diamond(b,Vector2(8,24),4,Ink.Gold)
	Ink.text(b,Vector2(17,31),"%02d"%(i+1),18,Ink.Gold if chosen else L.BLUE,63,UI.CENTER)
	Ink.text(b,Vector2(426,31),Shelf.duration(offsets[i]),18,Ink.Aqua,101,UI.RIGHT)


func _pager(b:Button,dir:int)->void:
	P.glyph(b,"previous" if dir<0 else "next",b.size*.5,Color("a38a6b") if b.disabled else (Ink.Gold if b.is_hovered() else Ink.White),.74)
