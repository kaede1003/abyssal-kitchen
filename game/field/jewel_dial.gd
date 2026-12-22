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
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_btn("Back",Vector2(1387,82),Vector2(68,68),closed.emit,"回到武装台    Esc")
	_btn("Done",Vector2(1068,581),Vector2(238,73),closed.emit,"回到武装台    R")
	for i in Gems.LEGACY_IDS.size():
		var id:String=Gems.LEGACY_IDS[i]
		_btn(id,RIM[i],Vector2(90,87),_pick.bind(id),_source(id,i))
	for i in 2:
		_btn("slot"+str(i),SLOTS[i],Vector2(98,101),_remove.bind(i),"取下宝石")
	_btn("Reverse",Vector2(531,479),Vector2(80,68),_swap,"交换触发与效果    Q")
	_btn("Reset",Vector2(1049,485),Vector2(266,57),_clear,"取下所有宝石    Backspace")

func _source(id:String,index:int)->String:
	var hint:String=Gems.LABELS[id]+"    "+str(index+1)+"\n"+Gems.DESCRIPTIONS[id]
	var fee:Array=Gems.TRIBUTE[id]
	hint+="\n%s  ·  %s ×%d  ·  %d 星币"%[Gems.MERCHANT[id],Game.item_name(fee[0]),fee[1],Gems.price(Game.s,id)]
	if not Gems.unlocked(Game.s,id):hint+="\n须先击败"+Game.bounty(Gems.DEEDS[id])
	for key in Gems.FIND:
		if id not in Gems.FIND[key]:continue
		var clue:=Gems.ruin_hint(Game.s.world,int(key))
		if not clue.is_empty():hint+="\n"+clue+"（可能获得）"
	return hint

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
		_info="先从另一件武器上取下" if Gems.count(Game.s,id)>0 else "可在"+Gems.MERCHANT[id]+"换取"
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
			if event.keycode>=KEY_1 and event.keycode<=KEY_6:_pick(Gems.LEGACY_IDS[event.keycode-KEY_1])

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
		var id:String=Gems.LEGACY_IDS[i]
		var at:Vector2=RIM[i]
		var hot:=_hot(id)
		var fitted:=id in _pair
		var remaining:=Gems.count(Game.s,id)-Gems.used(Game.s,id)
		var color:Color=Gems.TINT[id]
		_bezel(at,36 if hot else 32,color,hot or fitted)
		Gems.icon(self,at,id,56 if hot else 48)
		if remaining==0 and not hot and not fitted:draw_circle(at,29,Color("081522ac"))
		if fitted:
			_facet(at+Vector2(26,22),color,7.0)
		elif remaining>1:
			var mark:=at+Vector2(25,21)
			draw_circle(mark,14,Color("182235"))
			_txt(mark+Vector2(-14,6),str(remaining),17,GOLD,28)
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

func _facet(p:Vector2,t:Color,r:float)->void:
	var v:=Vector2.DOWN*r
	var h:=Vector2.RIGHT*r*.78
	draw_colored_polygon(PackedVector2Array([p-v,p+h,p+v,p-h]),t.darkened(.25))
	draw_colored_polygon(PackedVector2Array([p-v,p+h,p-h]),t.lightened(.5))
	draw_colored_polygon(PackedVector2Array([p-v,p+v,p-h]),Color(1,1,1,.42))

func _filigree(y:int,t:Color)->void:
	var p:=Vector2(1049,y)
	for signum in [-1,1]:
		var side:=Vector2(signum,0)
		draw_line(p+side*19,p+side*123,Color(t,.32),1)
		draw_line(p+side*19,p+side*57,Color(t,.52),2)
		_facet(p+side*14,t,3.0)
	_facet(p,t,6.0)

func _trait(first:String)->String:
	match first:
		"ember":return "3 米内命中时"
		"frost":return "命中距离至少 %d 米时"%(1 if gun=="blade" else 4)
		"storm":return "每两次命中"
		"vine":return "自身耐久不足 65% 时命中"
		"echo":return "每三次命中"
		"rift":return "命中耐久不足 45% 的敌人"
	return ""

func _lines(last:String,stats:Dictionary)->Array:
	var power:=Gems.factor(_pair)
	match last:
		"ember":return ["溅射 2 米内至多两名敌人","各造成 %d%% 伤害"%roundi(32*power)]
		"frost":return ["冰棱延缓普通敌人的下一击","出招最多延后 0.20 秒"]
		"storm":return ["电弧可跳跃两次，每跳 3.6 米","依次造成 %d%% 和 %d%% 伤害"%[roundi(45*power),roundi(27*power)]]
		"vine":return ["修复自身 %d 点耐久"%maxi(stats.heal,2),"与汲能泵共享 1.35 秒冷却"]
		"echo":return ["声波再次击中同一部位","保留对头部或节甲的判定"]
		"rift":return ["贯穿后方 4 米内的一名敌人","造成 %d%% 伤害"%roundi(75*power)]
	return []

func _screen()->void:
	var stats:=Gear.profile(Game.s,gun)
	var fitted:=not _pair.is_empty()
	var hue:=GOLD if _pair.size()==2 else MINT if fitted else PAPER
	var nameplate:String=Gear.LABELS[gun]
	if fitted:nameplate=Gems.ACTION[_pair.back()]+nameplate
	_txt(Vector2(905,263),nameplate,27,hue,287)
	_txt(Vector2(905,293),"攻击间隔 %.2f 秒"%stats.cooldown,19,BLUE,287)
	_filigree(309,hue)
	if not fitted:
		var p:=Vector2(1049,374)
		for i in 12:
			var d:=Vector2.from_angle(TAU*i/12+elapsed*.18)
			draw_line(p+d*36,p+d*(42 if i%3 else 47),Color(BLUE,.57),1.7)
		draw_arc(p,31,0,TAU,48,Color(BLUE,.22),1.2)
		_facet(p,BLUE,18)
		_txt(Vector2(905,447),"尚未镶嵌",20,BLUE,287)
	else:
		var lines:=_lines(_pair.back(),stats)
		var x:=920
		_txt(Vector2(x,338),_trait(_pair.front()),21,PAPER,268,HORIZONTAL_ALIGNMENT_LEFT)
		_txt(Vector2(x,368),"附加 %d%% 伤害"%Gems.bonus(_pair),21,Color("97fca8"),268,HORIZONTAL_ALIGNMENT_LEFT)
		_txt(Vector2(x,398),lines[0],20,Color("8ae6ff"),268,HORIZONTAL_ALIGNMENT_LEFT)
		_txt(Vector2(x,425),lines[1],20,Color("8ae6ff"),268,HORIZONTAL_ALIGNMENT_LEFT)
		_txt(Vector2(x,456),"攻击间隔延长 %d%%"%roundi(100*(Gems.tax(_pair)-1)),20,Color("ffb495"),268,HORIZONTAL_ALIGNMENT_LEFT)
		_facet(Vector2(906,331),Gems.TINT[_pair.front()],5)
		_facet(Vector2(906,391),Gems.TINT[_pair.back()],5)
	if _timeout>0:_txt(Vector2(904,493),_info,20,RED,288)
	elif fitted:_txt(Vector2(913,495),"全部取下",19,GOLD if _hot("Reset") else BLUE,270)
	_txt(Vector2(957,597),"完成",24,Color("5e2d13"),64)

func _draw()->void:
	draw_rect(UI.RECT,Color("070d1b"))
	draw_texture_rect(DEVICE,PLATE,false)
	Gems.icon(self,Vector2(65,75),"echo",56)
	_txt(Vector2(103,83),"镶嵌台",30,GOLD,183,HORIZONTAL_ALIGNMENT_LEFT)
	Dial.mark(self,"close",Vector2(1387,82),GOLD if _hot("Back") else PAPER,1.12)
	_wheel()
	_screen()
