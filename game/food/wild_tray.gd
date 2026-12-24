extends Control
## The same four native-pixel dishes are used on the tasting rail, order
## slip and flight to the table. Only discovered ingredients are shown.
const Tasting=preload("res://game/food/wild_tasting.gd")
const Ink=preload("res://game/ui/breeze.gd")
const UI=preload("res://game/ui/ui.gd")
const Paper=preload("res://game/food/counter.gd")
const COLORS:={"#":Color("19172d"),"w":Color("fff5d2"),"g":Color("ffc75f"),"t":Color("b86037"),
	"c":Color("ff7850"),"r":Color("b1333f"),"p":Color("633254"),"v":Color("986cca"),
	"m":Color("75ffd6"),"e":Color("29b58d"),"l":Color("3c825f"),"d":Color("22546a"),
	"b":Color("4394df"),"a":Color("93e8ff"),"i":Color("c8c5f9")}
const PIXELS:=[
	["       #####      ","     ##gwgcg#  #  ","    #wgcggcwc##m# ","    #rccccccr#e#  ",
	"     ##pwgp##d#   ","   ####www####    ","  #awwwwwwwwwa#   ","  #dwmmmmmmmmw#   ",
	"   #awmeeemea#    ","   #aemwmmema#    ","    #aemeeea#     ","     #daaad#      ",
	"      ######      ","       #wa#       ","   ####wwaw###    ","   #daaaaaaad#    ","    #########     "],
	["        ##        ","       #mw#  ##   ","      #eml###m#   ","    ###emllmme#   ",
	"   #gwwc#gwce#    ","  #wgcccgwggcc#   "," #mgcrgwcccrcg#   "," #ewgcgcrgwwwg##  ",
	" #dwwwwwggwwiad#  "," #ddiawwwwaaddd#  ","  #dddiiiiddml#   ","  #dmdlddddle#    ",
	"   #lldddddd#     ","    #dldddd#      ","     #dddd#       ","      ####        "],
	["     aa   a       ","      b a         ","       b##    ##  ","      ##aw#  #a#  ",
	"    ##wwaa###b#   ","   #wa#aaaaaba#   ","   #waaaaaabb#    ","    #########     ",
	"   #wwwwwwwwi#    ","  #waiwaaaaiwa#   "," #waaaabbbbbba#   "," #ababbvvvvibb#   ",
	" #bvvivvpppvvb#   ","##waaaaaaaaaaw##  ","#mgwwiiiiiiiigmm# "," ####tttttt####   ","     ######       "],
	["         #c       ","       # #g#   c  ","     # #gcgc#     ","  c #g#cgwgg# #c  ",
	"   #cgggwwcg##g#  ","  #ggwwgcgggwcg#  ","  #cgwgcgcggccr#  "," #wgcgcwggccgrrg# ",
	" #rrggggggrrrrt#  ","##ttwwgwgwwggtt## ","#gtrrccccccccrtg# "," ##gtrrrrrrrtg##  ",
	"   #ggtttttgg#    ","    ####gg###     ","    #ttggggt#     ","    #########     "]]
const TINT:=[Color("16695e"),Color("b44c22"),Color("255a7e"),Color("9a520d")]
const STEP:=94
var menu:Array[int]=[]
var model
var buttons:Dictionary={}


static func dish(c:CanvasItem,p:Vector2,i:int,magnify:=1)->void:
	var grid:Array=PIXELS[i]
	var start:Vector2=(p-Vector2(9,8)*magnify).round()
	for y in grid.size():
		var row:String=grid[y]
		for x in row.length():
			if row[x]!=" ":
				c.draw_rect(Rect2(start+Vector2(x,y)*magnify,Vector2.ONE*magnify),COLORS[row[x]])


func attach(host:Control,shift,top:int,select:Callable)->void:
	model=shift
	name="WildTray"
	for i in 4:
		if Tasting.harvested(Game.s,i):menu.append(i)
	var w:=maxi(227,20+STEP*menu.size())
	UI.place(host,self,Rect2(22,top,w,104 if menu.size()==1 else 146))
	for j in menu.size():
		var i:=menu[j]
		var area:=Rect2(9,34,w-18,61) if menu.size()==1 else Rect2(10+STEP*j,35,STEP,103)
		var button:=Ink.key(self,area,select.bind(i),"",_option.bind(i))
		button.name="Taste"+str(i)
		buttons[i]=button
	refresh()


func refresh()->void:
	var d:Dictionary=model.d
	for i:int in menu:
		var b:Button=buttons[i]
		var key:=str([7,8,9,0][i])
		var learned:=Tasting.pages(Game.s).has(str(i))
		var open:bool=d.stage=="prep"
		var tagged:bool=d.get("tasting",[]).has(i)
		var whole:bool=d.get("tasting",[]).size()>=d.queue.size()
		var detail:String=Tasting.TITLE[i]+"　·　"+Tasting.FOOD[i]
		if learned:
			detail+="\n"+Tasting.TECHNIQUE[i]+"　"+Tasting.BENEFIT[i]
			if i==3:detail+="\n非烤饼招牌，接单时至少剩 65% 耐心。"
			detail+="\n"+key+(" 收起" if Tasting.active(Game.s)==i else " 启用")+"　每晚只选一种。"
		else:
			detail+="\n随主菜送达后收 "+str(Tasting.EXTRA[i])+" 星币。失单保留食材。"
			detail+="\n学会"+Tasting.TECHNIQUE[i]+"　"+Tasting.BENEFIT[i]
			if open:detail+="\n"+key+(" 取消" if tagged else " 依次搭配给前几位客人")
		b.disabled=not learned and (not open or (whole and not tagged))
		b.mouse_default_cursor_shape=CURSOR_ARROW if b.disabled else CURSOR_POINTING_HAND
		b.accessibility_name=detail.get_slice("\n",0)
		UI.tip(b,detail)
		b.queue_redraw()
	queue_redraw()


func _option(b:Button,i:int)->void:
	var solo:=menu.size()==1
	var d:Dictionary=model.d
	var known:=Tasting.pages(Game.s).has(str(i))
	var j:int=d.get("tasting",[]).find(i)
	var selected:bool=Tasting.active(Game.s)==i if known else (j>=0 and d.stage=="prep")
	var color:Color=TINT[i]
	var hot:bool=b.is_hovered() and not b.disabled
	var p:=Vector2(32,30) if solo else Vector2(47,22)
	if hot or selected:
		Paper.rounded(b,Rect2(Vector2(3,1),b.size-Vector2(6,2)),Color(color,.2 if hot else .14),10)
		b.draw_line(Vector2(12,b.size.y-3),Vector2(b.size.x-12,b.size.y-3),color,2.)
	if hot:p.y-=2
	Paper.glow(b,p,Vector2(32,22),Color(color,.32))
	dish(b,p,i,3 if solo else 2)
	var note:String
	if known:note=("◆ " if selected else "")+Tasting.TECHNIQUE[i]
	elif d.stage=="report":note="留存"
	elif selected:note="第 %d 客"%(j+1)
	else:note="+%d"%Tasting.EXTRA[i]
	Ink.text(b,Vector2(60,23) if solo else Vector2(0,63),Tasting.TITLE[i],18,Ink.White,143 if solo else STEP,UI.CENTER)
	Ink.text(b,Vector2(60,48) if solo else Vector2(0,87),note,17,color,143 if solo else STEP,UI.CENTER)


func _draw()->void:
	Paper.rounded(self,Rect2(1,6,size.x,size.y-2),Color("1a110990"),18)
	Paper.rounded(self,Rect2(Vector2.ZERO,size),Color("6e4e2d"),16)
	Paper.rounded(self,Rect2(2,2,size.x-4,size.y-5),Color("d8a962"),14)
	Paper.rounded(self,Rect2(4,5,size.x-8,size.y-9),Color("f5e7c9"),12)
	for x in [12,size.x-12]:
		draw_circle(Vector2(x,16),4,Paper.WOOD)
		draw_circle(Vector2(x,15),2,Paper.HONEY)
	Paper.dashed(self,15,31,int(size.x)-30)
	Ink.text(self,Vector2(24,24),"逐潮小碟",17,Ink.Gold,104)
	var d:Dictionary=model.d
	var total:=0
	if d.stage=="report":
		for n in d.report.get("tasting",{}).values():total+=int(n)
		total+=int(d.report.get("sear_tip",0))
	else:
		for i in d.get("tasting",[]):total+=int(Tasting.EXTRA[i])
	var caption:="另收 +%d"%total if total else "随餐搭配"
	if d.stage=="report":caption="已收 +%d"%total if total else "手艺"
	Ink.text(self,Vector2(123,24),caption,16,Ink.Aqua,size.x-146,UI.RIGHT)
