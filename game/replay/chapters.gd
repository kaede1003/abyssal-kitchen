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
var markers:Array[Dictionary]=[]


func reset(controller)->void:
	host=controller
	offsets.clear()
	ticks.clear()
	markers.clear()
	var mark:=0
	var parts:Array=host.info.get("parts",[])
	for i in parts.size():
		var part:Dictionary=parts[i]
		offsets.append(mark)
		var plist:Variant=part.get("markers",[])
		if plist is Array:
			for raw in plist:
				if raw is Dictionary:
					var local_tick:=clampi(int(raw.get("tick",0)),0,int(part.ticks))
					markers.append({
						"part":i,
						"tick":local_tick,
						"abs_tick":mark+local_tick,
						"kind":str(raw.get("kind","elite")),
						"label":str(raw.get("label","")),
					})
		mark+=int(part.ticks)
	markers.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return int(a.abs_tick)<int(b.abs_tick))
	# The rail has room for around a hundred marks regardless of tape size.
	for start in offsets:
		var fraction:=start/float(maxi(mark,1))
		if ticks.is_empty() or fraction-ticks[-1]>=.009:ticks.append(fraction)
	hide()


func marker_near(fraction:float,tolerance:=0.018)->Dictionary:
	if markers.is_empty() or host==null:return {}
	var total:=float(maxi(1,int(host.info.get("total",1))))
	var target:=clampf(fraction,0.,1.)
	var best:Dictionary={}
	var best_dist:=tolerance
	for m in markers:
		var mf:=clampf(float(m.abs_tick)/total,0.,1.)
		var d:=absf(mf-target)
		if d<=best_dist:
			if best.is_empty() or d<best_dist-0.002 or (str(m.kind)=="boss" and str(best.kind)!="boss"):
				best=m
				best_dist=d
	return best


func active_marker(abs_tick:int)->Dictionary:
	if markers.is_empty():return {}
	var best:Dictionary={}
	var best_delta:=1000000
	for m in markers:
		var delta:=abs_tick-int(m.abs_tick)
		if delta>=-30 and delta<=240:
			if best.is_empty() or abs(delta)<best_delta or (str(m.kind)=="boss" and str(best.kind)!="boss"):
				best=m
				best_delta=abs(delta)
	return best


func next_marker(abs_tick:int)->Dictionary:
	if markers.is_empty():return {}
	for m in markers:
		if int(m.abs_tick)>abs_tick+30:
			return m
	return markers[0]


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
		var text:=L.label(b,title,83,2,300,45,19,Ink.White)
		text.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS


func _line(b:Button,i:int)->void:
	var chosen:bool=host.index==i
	if chosen or b.is_hovered():
		P.Dial.badge(b,Rect2(Vector2.ZERO,b.size),Color("eed9aa") if chosen else Color("f6e7c4"))
	if chosen:L._diamond(b,Vector2(8,24),4,Ink.Gold)
	Ink.text(b,Vector2(17,31),"%02d"%(i+1),18,Ink.Gold if chosen else L.BLUE,63,UI.CENTER)
	var plist:Variant=host.info.parts[i].get("markers",[])
	if plist is Array and not plist.is_empty():
		var has_boss:=false
		var has_elite:=false
		for raw in plist:
			if raw is Dictionary:
				if str(raw.get("kind",""))=="boss":has_boss=true
				else:has_elite=true
		var px:=416.0
		if has_boss:
			L._diamond(b,Vector2(px,24.5),6.0,Color("ffe08c"))
			L._diamond(b,Vector2(px,24.5),4.2,Color("ff5a52"))
			px-=16.0
		if has_elite:
			L._diamond(b,Vector2(px,24.5),5.4,Color("fff0c8"))
			L._diamond(b,Vector2(px,24.5),3.8,Color("ffb84d"))
	Ink.text(b,Vector2(426,31),Shelf.duration(offsets[i]),18,Ink.Aqua,101,UI.RIGHT)


func _pager(b:Button,dir:int)->void:
	P.glyph(b,"previous" if dir<0 else "next",b.size*.5,Color("a38a6b") if b.disabled else (Ink.Gold if b.is_hovered() else Ink.White),.74)
