extends Control
## Unified surface exploration and archive hub consolidating codex, medals,
## regulars, beacons, chapters, recorder, relics, wilds, reef and combat prep.
signal closed
signal navigate(section:String)
signal district_step(direction:int)

const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Cast=preload("res://game/art/cast.gd")
const D=preload("res://game/core/districts.gd")
const Meals=preload("res://game/core/shore_suppers.gd")
const Guests=preload("res://game/food/regulars.gd")

var _cards:Array[Dictionary]=[]
var _buttons:Array[Button]=[]
var _focus_idx:=0
var _leaving:=false


func _ready()->void:
	size=UI.RECT.size
	mouse_filter=Control.MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_build()


func _collect()->Array[Dictionary]:
	var s:=Game.s
	var items:Array[Dictionary]=[]
	var seen_n:int=s.book.get("seen",{}).size()
	var medal_n:int=s.book.get("earned",{}).size()
	items.append({"id":"book","icon":"journal","title":"图鉴","key":"G","badge":str(seen_n),"alert":false,"tint":Ink.Aqua})
	items.append({"id":"medals","icon":"achievement","title":"成就","key":"H","badge":"%d / 96"%medal_n,"alert":false,"tint":Ink.Gold})
	if Guests.available():
		var pin:=Guests.pinned()
		items.append({"id":"guestbook","icon":"dinner","title":"常客簿","key":"J","badge":"已留座" if not pin.is_empty() else "","alert":not pin.is_empty(),"tint":Ink.Gold})
	if s.world.has("atlas"):
		var sector:int=int(s.world.district)
		var order:=Meals.request(s)
		var supper_ready:bool=not order.is_empty() and int(order.get("left",1))==0
		items.append({"id":"district","icon":"signal","title":"航灯矿区","key":"M","badge":D.NAMES[sector],"alert":supper_ready,"tint":Ink.Aqua,"district":true})
	if s.world.has("journey"):
		var pending:=0
		for row:Dictionary in Game.Commissions.offers(s):
			if row.ready:pending+=1
		items.append({"id":"chapters","icon":"compass","title":"深井航记","key":"F","badge":"","alert":false,"tint":Ink.Gold})
		items.append({"id":"journey","icon":"chip","title":"星球" if s.world.has("law_seed") else "黑匣子","key":"P","badge":("待领 %d"%pending) if pending>0 else "","alert":pending>0,"tint":Ink.Gold if pending>0 else Ink.Aqua})
		items.append({"id":"field_build","icon":"relic","title":"遗物工坊","key":"Z","badge":"","alert":false,"tint":Ink.Gold})
	if s.world.get("journey",false):
		items.append({"id":"wilds","icon":"cap","title":"逐潮纪","key":"8","badge":"","alert":false,"tint":Ink.Aqua})
		items.append({"id":"reef","icon":"carapace","title":"活礁沉城","key":"7","badge":"","alert":false,"tint":Ink.Gold})
		items.append({"id":"life_support","icon":"blade","title":"长战战备","key":"6","badge":"","alert":false,"tint":Ink.Pink})
	return items


func _build()->void:
	UI.clear(self)
	_cards=_collect()
	_buttons=[]
	UI.swatch(self,UI.RECT,Color("060e1ec4"))
	var panel_rect:=Rect2(178,108,1084,594)
	var plate:=Ink.backplate(self,panel_rect,.94)
	UI.icon(plate,"compass",Vector2(56,50),3.8)
	Ink.label(plate,"探索与档案",Rect2(92,22,420,56),31,Ink.White)
	Dial.key(plate,"close",Rect2(998,22,60,56),handle_back,"返回    Esc","","plain",1.2)
	UI.swatch(plate,Rect2(36,92,1012,1),Color("a0cddc45"))
	var cols:=4
	var rows:=ceili(float(_cards.size())/float(cols))
	var cw:=236.0
	var ch:=134.0
	var gx:=20.0
	var gy:=20.0
	var total_h:=rows*ch+(rows-1)*gy
	var y0:=114.0+maxf(0.0,(450.0-total_h)*0.5)
	for i in _cards.size():
		var item:Dictionary=_cards[i]
		var r:=i/cols
		var c:=i%cols
		var row_count:=mini(cols,_cards.size()-r*cols)
		var row_w:=row_count*cw+(row_count-1)*gx
		var x0:=(plate.size.x-row_w)*0.5
		var rect:=Rect2(x0+c*(cw+gx),y0+r*(ch+gy),cw,ch)
		var b:=Ink.key(plate,rect,_open_card.bind(str(item.id)),str(item.title)+"    "+str(item.key),_draw_card.bind(i))
		b.name="Hub_"+str(item.id)
		b.mouse_entered.connect(_focus_card.bind(i))
		_buttons.append(b)
		if item.get("district",false) and D.unlocked(Game.s)>0 and not Game.s.evening:
			for dx:int in [-1,1]:
				var arrow:=Dial.key(plate,"left" if dx<0 else "right",Rect2(rect.position.x+(8 if dx<0 else rect.size.x-42),rect.end.y-36,34,30),district_step.emit.bind(dx),"Q" if dx<0 else "E","","plain",0.82)
				arrow.name="DistrictPrev" if dx<0 else "DistrictNext"
	_focus_idx=clampi(_focus_idx,0,maxi(0,_cards.size()-1))


func _focus_card(idx:int)->void:
	if idx<0 or idx>=_buttons.size() or idx==_focus_idx:return
	_focus_idx=idx
	for b in _buttons:b.queue_redraw()


func _draw_card(b:Button,idx:int)->void:
	if idx<0 or idx>=_cards.size():return
	var item:Dictionary=_cards[idx]
	var hot:=b.is_hovered() or idx==_focus_idx
	var accent:Color=item.tint
	var bg:=Color("1a334df0") if hot else Color("0f2136d8")
	var rim:=accent if hot else Color("5c869888")
	var st:=UI.box(bg,rim,13,2 if hot else 1)
	st.anti_aliasing=true
	st.corner_detail=6
	b.draw_style_box(st,Rect2(Vector2.ZERO,b.size))
	b.draw_rect(Rect2(14,2,b.size.x-28,2),Color(accent,0.55 if hot else 0.16))
	if hot:
		var arm:=12.0
		var col:=Color("e8b96dcc")
		b.draw_line(Vector2(6,6+arm),Vector2(6,6),col,2.0,true)
		b.draw_line(Vector2(6,6),Vector2(6+arm,6),col,2.0,true)
		b.draw_line(Vector2(b.size.x-6-arm,b.size.y-6),Vector2(b.size.x-6,b.size.y-6),col,2.0,true)
		b.draw_line(Vector2(b.size.x-6,b.size.y-6),Vector2(b.size.x-6,b.size.y-6-arm),col,2.0,true)
	var cx:=b.size.x*0.5
	b.draw_circle(Vector2(cx,46),28.0,Color("081526d4"),true,-1,true)
	b.draw_arc(Vector2(cx,46),28.0,0.0,TAU,36,Color(accent,0.75 if hot else 0.34),1.8,true)
	Cast.item(b,Vector2(cx,46),str(item.icon),3.9 if hot else 3.55)
	Ink.text(b,Vector2(10,98),str(item.title),21,Ink.Gold if hot else Ink.White,b.size.x-20,UI.CENTER)
	var badge:String=str(item.badge)
	if not badge.is_empty():
		var bw:=clampf(UI.FONT.get_string_size(badge,0,-1,14).x+22.0,56.0,b.size.x-28.0)
		Ink.pill(b,Rect2(cx-bw*0.5,104,bw,22),badge,accent,14)
	var k:=str(item.key)
	if not k.is_empty():
		b.draw_style_box(UI.box(Color("0b1828cc"),Color("6f93a477"),5,1),Rect2(b.size.x-34,8,26,22))
		Ink.text(b,Vector2(b.size.x-34,24),k,13,Ink.Fog,26,UI.CENTER,false)
	if item.alert:
		b.draw_circle(Vector2(18,18),6,Color("0b1626"))
		b.draw_circle(Vector2(18,18),4,Ink.Gold)


func _open_card(id:String)->void:
	if _leaving:return
	_leaving=true
	navigate.emit(id)


func handle_back()->bool:
	if not _leaving:
		_leaving=true
		closed.emit()
	return true


func _input(e:InputEvent)->void:
	if _leaving or not is_visible_in_tree() or not e is InputEventKey or not e.pressed or e.echo:return
	var code:Key=e.keycode
	if code not in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D,KEY_UP,KEY_W,KEY_DOWN,KEY_S,KEY_ENTER,KEY_SPACE,KEY_ESCAPE,KEY_BACKSPACE]:
		return
	var vp:=get_viewport()
	if vp:vp.set_input_as_handled()
	match code:
		KEY_LEFT,KEY_A:_focus_card(posmod(_focus_idx-1,_cards.size()))
		KEY_RIGHT,KEY_D:_focus_card(posmod(_focus_idx+1,_cards.size()))
		KEY_UP,KEY_W:_focus_card(posmod(_focus_idx-4,_cards.size()))
		KEY_DOWN,KEY_S:_focus_card(posmod(_focus_idx+4,_cards.size()))
		KEY_ENTER,KEY_SPACE:_open_card(str(_cards[_focus_idx].id))
		KEY_ESCAPE,KEY_BACKSPACE:handle_back()
