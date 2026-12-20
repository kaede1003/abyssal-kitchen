extends RefCounted
## One little boat on the hanging reservation slip, order and dining table.
const Course=preload("res://game/food/convoy_bento.gd")
const Ink=preload("res://game/ui/breeze.gd")
const Paper=preload("res://game/food/counter.gd")
const UI=preload("res://game/ui/ui.gd")
const DARK:=Color("221831")
const GOLD:=Color("ffc35e")
const HULL:=Color("9e3637")
const HOT:=Color("ff6541")
const PEARL:=Color("7afbef")
const FROST:=Color("308cba")
const RICE:=Color("fff1c2")
const SHEET:=[
	"           #            ",
	"          #u#           ",
	"         #wu##          ",
	"        #wuu#u#         ",
	"       #wwuo#w#         ",
	"   gg #######uu#  p     ",
	"  #wgpo#wwp##pp#oow#    ",
	" #pwuowwowwggowgwuwwo#  ",
	"##gyggyygoyggyyggggyyg##",
	" #rrggggggggggggggggrr# ",
	"  #rrodrrrorrrrorrror#  ",
	"   #dddoodddoodddood#   ",
	"    ##gggggggggggg##    ",
	"      ############      "]
const COLORS:={"#":DARK,"w":Color("fffcf4"),"y":RICE,"g":GOLD,
	"r":HOT,"d":HULL,"p":Color("3eb986"),"o":Color("b95a30")}


static func boat(c:CanvasItem,at:Vector2,whale:bool,scale_px:int=1)->void:
	var start:Vector2=(at-Vector2(12,7)*scale_px).round()
	for y in SHEET.size():
		var row:String=SHEET[y]
		for x in row.length():
			var k:=row[x]
			if k==" ":continue
			var color:Color=COLORS.get(k,PEARL if whale else HOT)
			if whale and k=="d":color=FROST
			c.draw_rect(Rect2(start+Vector2(x,y)*scale_px,Vector2.ONE*scale_px),color)


static func tag(host:Control,shift,toggle:Callable)->Button:
	var book:=Course.route(Game.s)
	if not book.get("paid",false):return null
	var prep:bool=shift.d.stage=="prep"
	if not prep and not shift.d.has("bento"):return null
	var y:=135 if prep else (264 if book.get("day")==Game.s.day and book.has("note") else 95)
	var key:=Ink.key(host,Rect2(24,y,350,106),toggle,"",func(b):_paint(b,shift))
	key.name="Bento"
	refresh(key,shift)
	return key


static func refresh(key:Button,shift)->void:
	if not is_instance_valid(key):return
	var book:=Course.route(Game.s)
	var extra:=Course.ingredient(book)
	var booked:bool=shift.d.has("bento")
	var prep:bool=shift.d.stage=="prep"
	var issue:=Course.issue(shift)
	var head:="夜航船饭　·　留给首位客人" if prep else "夜航船饭　·　首席"
	var tip:=head+"\n银鳗、灯菇、"+Game.item_name(extra)+"各一份，一级炉灶。"
	if prep and not book.has("bento"):
		tip+="\n首席上菜后另收 %d 星币，每星限一份。"%Course.EXTRA
		tip+="\nB 取消留席" if booked else "\nB 预订" if issue.is_empty() else "\n"+issue
	elif not prep:tip+="\n菜金已计入账单。" if book.has("bento") else "\n没能上菜，下次仍可预订。"
	else:tip="夜航船饭　·　本星第 %d 夜已收录"%book.bento
	key.accessibility_name=head
	key.disabled=not prep or (not booked and not issue.is_empty())
	key.mouse_default_cursor_shape=Control.CURSOR_ARROW if key.disabled else Control.CURSOR_POINTING_HAND
	UI.tip(key,tip)
	key.queue_redraw()


static func _paint(b:Button,shift)->void:
	var book:=Course.route(Game.s)
	var whale:bool=book.steps[0]==1
	var prep:bool=shift.d.stage=="prep"
	var booked:bool=shift.d.has("bento")
	var hot:bool=b.is_hovered() and not b.disabled
	var tint:=Paper.LEAF if whale else Paper.OXIDE
	Paper.paper(b,Rect2(0,5,342,96),93,hot)
	Paper.tile(b,0,6,6,91,tint)
	Paper.dashed(b,98,16,74,true)
	Paper.tile(b,24,1,53,8,Paper.WOOD)
	Paper.tile(b,24,0,53,5,Paper.HONEY)
	boat(b,Vector2(52,46),whale,3)
	Ink.text(b,Vector2(10,87),"月白蚌" if whale else "星椒",17,Paper.BROWN,84,UI.CENTER,false)
	Ink.text(b,Vector2(115,41),Course.TITLE,23,Paper.PRINT,133,HORIZONTAL_ALIGNMENT_LEFT,false)
	var line:="首席预订" if not booked else "已留首席"
	if not prep:line="菜章已收录" if book.has("bento") else "未上菜"
	elif not Course.issue(shift).is_empty():line=Course.issue(shift)
	Ink.text(b,Vector2(115,78),line,19,tint,221,HORIZONTAL_ALIGNMENT_LEFT,false)
	if prep and book.has("bento"):
		Ink.text(b,Vector2(224,41),"第 %d 夜"%book.bento,18,tint,94,UI.RIGHT,false)
	elif prep or book.has("bento"):
		Ink.text(b,Vector2(242,41),"+%d"%Course.EXTRA,23,tint,78,UI.RIGHT,false)
	if (booked or book.has("bento")) and (prep or book.has("bento")):
		b.draw_circle(Vector2(304,75),17,Color("a0393a"))
		b.draw_arc(Vector2(304,75),13,0,TAU,28,Paper.PAPER,1.5)
		Ink.text(b,Vector2(290,81),"印" if book.has("bento") else "留",17,Paper.PAPER,28,UI.CENTER,false)
