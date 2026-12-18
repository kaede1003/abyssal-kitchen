extends Control
## The same machine has a second working face. No modal confirmation:
## everything here is reversible, including both stones' order.
signal closed
const Gear=preload("res://game/world/arsenal.gd")
const Gems=Gear.Gems
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Cast=preload("res://game/art/cast.gd")
const DEVICE=preload("res://game/field/images/refit.png")
const PLATE:=Rect2(150,44,1107,738)
const RIM:=[Vector2(336,348),Vector2(374,253),Vector2(469,205),Vector2(589,205),Vector2(678,253),Vector2(724,348)]
const SLOTS:=[Vector2(435,479),Vector2(623,479)]
const GOLD:=Color("ffcf76")
const PAPER:=Color("ffefd1")
const MINT:=Color("85ffdb")
const BLUE:=Color("a6d2e5")
const SHADE:=Color("12223b")
const RED:=Color("ff8773")
var gun:String
var elapsed:=0.0
var _buttons:={}
var _info:=""
var _timeout:=0.0
var _pair:Array

func _ready()->void:
	_pair=Gems.installed(Game.s,gun)
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	_btn("Back",Vector2(1387,82),Vector2(68,68),closed.emit,"回到武装台    Esc")
	_btn("Done",Vector2(1068,581),Vector2(238,73),closed.emit,"回到武装台    R")
	for i in Gems.IDS.size():
		var id:String=Gems.IDS[i]
		_btn(id,RIM[i],Vector2(90,87),_pick.bind(id),Gems.LABELS[id]+"    "+str(i+1)+"\n"+Gems.DESCRIPTIONS[id]+"\n开遗迹箱或在洞窟商铺换取")
	for i in 2:
		_btn("slot"+str(i),SLOTS[i],Vector2(98,101),_remove.bind(i),"取下宝石")
	_btn("Reverse",Vector2(531,479),Vector2(80,68),_swap,"交换触发与效果    Q")
	_btn("Reset",Vector2(1049,485),Vector2(266,57),_clear,"取下所有宝石    Backspace")

func _btn(id:String,at:Vector2,span:Vector2,action:Callable,hint:String)->void:
	var btn:=Ink.key(self,Rect2(at-span*.5,span),action,hint,func(_b):pass)
	btn.name=id
	btn.mouse_entered.connect(queue_redraw)
	btn.mouse_exited.connect(queue_redraw)
	_buttons[id]=btn

func _hot(id:String)->bool:
	return _buttons[id].is_hovered()

func _store(pair:Array)->void:
	if not Gems.set_pair(Game.s,gun,pair):return
	_pair=pair
	_timeout=0
	Game.save_game()
	Sound.fx("servo")
	queue_redraw()

func _pick(id:String)->void:
	if id in _pair:
		_remove(_pair.find(id))
		return
	if Gems.count(Game.s,id)<=Gems.used(Game.s,id):
		_info="先从另一件武器上取下" if Gems.count(Game.s,id)>0 else "遗迹宝箱  ·  地下商铺"
		_timeout=1.9
		Sound.fx("deny")
		queue_redraw()
		return
	var pair:=_pair.duplicate()
	if pair.size()==2:pair.pop_back()
	pair.append(id)
	_store(pair)

func _swap()->void:
	if _pair.size()==2:_store([_pair[1],_pair[0]])

func _remove(i:int)->void:
	if i<_pair.size():
		var pair:=_pair.duplicate()
		pair.remove_at(i)
		_store(pair)

func _clear()->void:
	if not _pair.is_empty():_store([])

func _input(event:InputEvent)->void:
	if not event is InputEventKey or not event.pressed or event.echo:return
	get_viewport().set_input_as_handled()
	match event.keycode:
		KEY_X,KEY_R,KEY_ESCAPE,KEY_ENTER:closed.emit()
		KEY_BACKSPACE:_clear()
		KEY_Q:_swap()
		_:
			if event.keycode>=KEY_1 and event.keycode<=KEY_6:_pick(Gems.IDS[event.keycode-KEY_1])

func _process(dt:float)->void:
	if Game.settings.motion:elapsed+=dt
	elif _timeout<=0:return
	_timeout=maxf(0,_timeout-dt)
	queue_redraw()

func _txt(p:Vector2,line:String,sz:int,color:Color,width:float,align:=UI.CENTER)->void:
	while sz>15 and UI.FONT.get_string_size(line,0,-1,sz).x>width:sz-=1
	Ink.text(self,p,line,sz,color,width,align)

func _bezel(p:Vector2,r:float,tone:Color,bright:bool)->void:
	if bright:draw_circle(p,r+9,Color(tone,.23))
	draw_circle(p+Vector2(0,4),r+5,Color("0c1923"))
	draw_circle(p,r+4,Color("35242e"))
	draw_circle(p,r+2,tone if bright else Color("ab7244"))
	draw_circle(p,r,SHADE)
	draw_arc(p,r+1,3.55,5.18,18,Color("ffe4a4"),2.2,true)

func _wheel()->void:
	var center:=Vector2(531,344)
	var tone:Color=Gems.TINT[_pair.back()] if not _pair.is_empty() else GOLD
	draw_arc(center,112,0,TAU,96,Color(tone,.15),2.2,true)
	for i in 35:
		var spin:=i*TAU/35+elapsed*.15
		var dir:=Vector2.from_angle(spin)
		draw_line(center+dir*107,center+dir*(99 if i%5==0 else 104),Color(tone,.52),2)
	for i in 2:
		var end:Vector2=SLOTS[i]
		var dir:=center.direction_to(end)
		var start:=center+dir*59
		var tip:=end-dir*46
		draw_line(start,tip,Color("132032"),9)
		draw_line(start,tip,Color(tone,.38),4)
		for j in 4:
			var dot:=start.lerp(tip,fposmod(elapsed*.64+j*.25,1.0))
			draw_circle(dot,2,tone)
	_bezel(center,57,tone,true)
	Cast.item(self,center,gun,6.6)
	for i in 6:
		var id:String=Gems.IDS[i]
		var at:Vector2=RIM[i]
		var hot:=_hot(id)
		var fitted:=id in _pair
		var remaining:=Gems.count(Game.s,id)-Gems.used(Game.s,id)
		var color:Color=Gems.TINT[id]
		_bezel(at,36 if hot else 32,color,hot or fitted)
		Gems.icon(self,at,id,56 if hot else 48)
		if remaining==0 and not hot and not fitted:draw_circle(at,29,Color("081522ac"))
		var mark:=at+Vector2(25,21)
		draw_circle(mark,14,Color("182235"))
		_txt(mark+Vector2(-14,6),str(remaining) if not fitted else ("Ⅰ" if _pair[0]==id else "Ⅱ"),17,MINT if fitted else GOLD,28)
		_txt(at+Vector2(-52,61),Gems.LABELS[id],19,PAPER if fitted or remaining>0 else BLUE,104)
	for i in 2:
		var pos:Vector2=SLOTS[i]
		var occupied:=_pair.size()>i
		var col:Color=Gems.TINT[_pair[i]] if occupied else BLUE
		_bezel(pos,42,col,occupied or _hot("slot"+str(i)))
		if occupied:Gems.icon(self,pos,_pair[i],64)
		else:_txt(pos+Vector2(-24,9),"+",34,BLUE,48)
		_txt(pos+Vector2(-59,77),"触发" if i==0 else "效果",22,col,118)
	var arrow:=GOLD if _hot("Reverse") else MINT
	for side in [-1,1]:
		var d:=Vector2(side,0)
		var p:=Vector2(531,479-side*6)
		draw_line(p-d*24,p+d*24,arrow,2)
		draw_line(p+d*24,p+d*14-Vector2(0,side*7),arrow,3)
	_txt(Vector2(384,609),Gear.LABELS[gun],26,PAPER,292)

func _screen()->void:
	_txt(Vector2(913,265),"宝石共鸣",27,MINT,160,HORIZONTAL_ALIGNMENT_LEFT)
	_txt(Vector2(1078,265),"%d / 2"%_pair.size(),22,GOLD,108,UI.RIGHT)
	if _pair.is_empty():
		_txt(Vector2(909,329),"选择一颗宝石",24,GOLD,282)
		_txt(Vector2(909,383),"首颗决定触发条件",21,PAPER,282)
		_txt(Vector2(909,419),"次颗决定释放效果",21,PAPER,282)
	else:
		var first:String=_pair.front()
		var last:String=_pair.back()
		_txt(Vector2(906,312),Gems.requirement(gun,first)+"  →  "+Gems.ACTION[last],23,Gems.TINT[last],285)
		_txt(Vector2(906,353),"追加伤害  %d%%"%Gems.bonus(_pair),23,PAPER,285)
		_txt(Vector2(905,390),Gems.detail(_pair),19,PAPER,286)
		var stats:=Gear.profile(Game.s,gun)
		_txt(Vector2(905,433),"间隔 +%d%%    %.2f 秒"%[roundi(100*(Gems.tax(_pair)-1)),stats.cooldown],20,GOLD,286)
	if _timeout>0:_txt(Vector2(904,493),_info,20,RED,288)
	elif not _pair.is_empty():_txt(Vector2(913,493),"全部取下",21,GOLD if _hot("Reset") else BLUE,270)
	_txt(Vector2(957,597),"完成",24,Color("5e2d13"),64)

func _draw()->void:
	draw_rect(UI.RECT,Color("070d1b"))
	draw_texture_rect(DEVICE,PLATE,false)
	Gems.icon(self,Vector2(65,75),"echo",56)
	_txt(Vector2(103,83),"镶嵌台",30,GOLD,183,HORIZONTAL_ALIGNMENT_LEFT)
	Dial.mark(self,"close",Vector2(1387,82),GOLD if _hot("Back") else PAPER,1.12)
	_wheel()
	_screen()
