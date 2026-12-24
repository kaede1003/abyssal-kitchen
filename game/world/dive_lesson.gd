extends RefCounted
## An instrument on every dive. The short first-dive cues use the pilot's
## own instruments and inventory only. No input handling or saved flags.
const UI=preload("res://game/ui/ui.gd")
const Dial=preload("res://game/world/dive_instruments.gd")
const Enamel=preload("res://game/world/dive_enamel.gd")
const Cast=preload("res://game/art/cast.gd")
const HOME:=Rect2(90,728,224,60)
enum Step { MOVE, MINE, CARGO, RETURN, DONE }
var step:=Step.MOVE
var visible:=false
var age:=0.
var sample:=false
var short_line:=false
var low_air:=false


func _next(n:Step)->void:
	step=n
	age=0.


func tick(d,dt:float,battle:bool)->void:
	visible=false
	if step==Step.DONE:return
	if Game.s.stats.get("dives",0)>0 or Game.s.phase!="dive" or not d.combat_tuning.is_empty():
		_next(Step.DONE)
		return
	if not Game.settings.hints or battle or d.recovering or d.hp<=0 or not d.card.is_empty():return
	age+=dt
	var loaded:bool=not Game.s.bag.is_empty()
	var w:Dictionary=Game.s.world
	sample=not w.get("field_samples",{}).is_empty() or not w.get("core_bag",{}).is_empty()
	short_line=d.rope.max_length-d.rope.length<=3.*d.TILE
	low_air=d.oxygen<=25.
	if step<Step.RETURN and (short_line or low_air):
		_next(Step.RETURN)
	elif step==Step.MOVE and d.depth>0 and (age>=1.5 or d.elapsed>8.):
		_next(Step.MINE)
	elif step<=Step.MINE and (loaded or sample) and age>=1.5:
		_next(Step.CARGO)
	elif step==Step.CARGO and age>=2.6:
		_next(Step.RETURN)
	elif step==Step.RETURN and age>=6.:
		_next(Step.DONE)
	visible=step!=Step.DONE and age<10.


static func _key(c:CanvasItem,p:Vector2,text:String,lit:bool)->void:
	var box:=Rect2(p-Vector2(17,17),Vector2(34,34))
	Dial.cut(c,Rect2(box.position+Vector2.DOWN*3,box.size),Color("7d5830"),6)
	Dial.cut(c,box,Color("f0c46c") if lit else Color("fbf2dc"),6)
	c.draw_rect(Rect2(p-Vector2(11,16),Vector2(22,2)),Color("fffbe6"))
	Dial.caption(c,p,text,23,Color("2b1b0e"))


func home(c:Control,hot:bool,pressed:bool)->void:
	var focus:bool=visible and step==Step.RETURN and Game.settings.hints
	var rim:=Color("16695e") if hot else (Color("b06012") if focus else Enamel.BRASS_DIM)
	var rect:=HOME
	if pressed:rect.position.y+=2
	var mid:=rect.get_center()
	if focus:
		var pulse:=.4+.14*sin(age*5.) if Game.settings.motion else .46
		Dial.shadow(c,mid,rect.size+Vector2(108,62),Color("e3a545",pulse))
	var fill := Color("e6b04d") if focus and not hot else (Color("f8eccbf5") if hot else Color("f4e6c7ee"))
	Dial.cut(c, Rect2(rect.position + Vector2(0, 2.5), rect.size), Color("1a11097a"), 9)
	Dial.cut(c, rect, rim, 8)
	Dial.cut(c, rect.grow(-1.5), fill, 7)
	var ship:=Vector2(rect.position.x+31,mid.y)
	Cast.item(c,ship,"ship",4.1 if hot else 3.8)
	var px:=L10n.fit(UI.FONT,L10n.t("返航"),111,c.figure_px(24))
	Dial.readout(c,mid-Vector2(1,1),"返航",px,Color("241307") if focus and not hot else (Color("16695e") if hot else Color("2b1b0e")))
	_key(c,mid+Vector2(80,-1),"R",true)


func paint(c:Control)->void:
	if not visible or step==Step.RETURN or not Game.settings.hints:return
	var caption:="移动"
	var icon:="drill"
	match step:
		Step.MINE:
			caption="按住左键钻取矿脉"
			icon="ore"
		Step.CARGO:
			caption="矿样已收好" if sample else "物资已装入背包"
			icon="pack"
	# Float cleanly above the bottom-center 5-slot riveted brass hotbar.
	var center:=Vector2(720,680)
	var brief:=step==Step.MOVE
	var width:=464 if brief else 394
	var box:=Rect2(center-Vector2(width*.5,28),Vector2(width,56))
	Dial.backing(c,box,16.)
	if brief:
		_key(c,center+Vector2(-192,-1),"A",false)
		_key(c,center+Vector2(-149,-1),"D",false)
		Dial.readout(c,center+Vector2(-69,0),caption,L10n.fit(UI.FONT,L10n.t(caption),105,c.figure_px(20)),Color("2b1b0e"))
		_key(c,center+Vector2(32,-1),"J",false)
		Dial.readout(c,center+Vector2(134,0),"按住钻探",L10n.fit(UI.FONT,L10n.t("按住钻探"),149,c.figure_px(20)),Color("2b1b0e"))
	else:
		Cast.item(c,center-Vector2(158,0),icon,3.1)
		Dial.readout(c,center+Vector2(22,0),caption,L10n.fit(UI.FONT,L10n.t(caption),307,c.figure_px(21)),Color("16695e") if step==Step.CARGO else Color("2b1b0e"))
