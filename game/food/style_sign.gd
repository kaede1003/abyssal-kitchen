extends Control
## Three utensils on a single hanging sign. Only the menu is interactive.
## Once service is over the same sign itemises the style's actual takings.
const UI = preload("res://game/ui/ui.gd")
const Art = preload("res://game/food/counter.gd")
const Shift = preload("res://game/food/shift.gd")
const Style = Shift.Style
const INK := Color("20142b")
const ICONS := {
	"normal":[
		"      w   w        ",
		"     ww  w         ",
		"      w   w     g  ",
		"        w     gg   ",
		"    kkkkkkkkkgr    ",
		"  kkwggworrggwkk   ",
		" kwggurrgyyrrggwk  ",
		" kwyyyyyrggyyrrwk  ",
		"  kwwwwwwwwwwwwk   ",
		"  kcttttttttttbk   ",
		"   kcwwbbbbbbbk    ",
		"   kbcctttttbbk    ",
		"    kbbcccccbbk    ",
		"      kbbbbbk      ",
		"      kwttbbk      ",
		"    kkkkkkkkkkk    "],
	"chef":[
		"        kkk     y  ",
		"       kwygk   ywy ",
		"        kgk     y  ",
		"     kkkkkkkkk     ",
		"    kwyyyygggrk    ",
		"   kwyywwgggggrk   ",
		"  kwywyyggggggrrk  ",
		"  kyywggggggggrrk  ",
		"  kygwgggggggrrrk  ",
		"  kgggggggggrrrok  ",
		"  kgggggggrrrrook  ",
		" kkrrrrrrrrrooookk ",
		"kwyyyyyyyyyygggggrk",
		" krrrrrrrrrrroooak ",
		"  kkkkkkkkkkkkkkk  ",
		"                   "],
	"rush":[
		"          y        ",
		"         yg   r    ",
		"        yg  yr     ",
		"    kkkkkkkkkkkkkk ",
		" ww  kwcccccccttbk ",
		"      ktttttttbbk  ",
		"    kkkkkkkkkkkkkk ",
		" wwwwkwyyyyyyygggk ",
		"      kgggggggrrk  ",
		"    kkkkkkkkkkkkkk ",
		"  ww kwcccccccttbk ",
		"      ktttttttbbk  ",
		"       kbbbbbbbk   ",
		"       kwwwwttbk   ",
		"     kkkkkkkkkkkk  ",
		"                   "]
}
const COLORS := {"k":INK,"g":Color("ffaf41"),"r":Color("e95332"),"a":Color("762940"),
	"y":Color("ffeb80"),"o":Color("a5362c"),"w":Color("fff9dc"),"u":Color("65cc6e"),
	"c":Color("caffef"),"t":Color("63d8d8"),"b":Color("357091")}
const BOARD := Rect2(500,0,444,112)
const SLOT := 134
var buttons:Dictionary={}
var captions:Dictionary={}
var choice:=""
var bill:=false
var stock:Label
var cost:Label
var detail:Label
var payout:Label


func _label(text:String,area:Rect2,px:int,tint:Color,align:int=UI.CENTER)->Label:
	return Art.soft(UI.label(self,text,area,px,tint,align))


func setup(parent:Control, model:Shift, select:Callable)->void:
	UI.place(parent,self,BOARD)
	bill=model.d.stage=="report"
	texture_filter=TEXTURE_FILTER_NEAREST
	if bill:
		_receipt(model.d.report)
		return
	for i in Style.IDS.size():
		var id:String=Style.IDS[i]
		var left:=21+SLOT*i
		var button:=UI.button(self,"",Rect2(left,16,SLOT,51),select.bind(id),"bare")
		button.accessibility_name=Style.LABEL[id]
		button.mouse_entered.connect(queue_redraw)
		button.mouse_exited.connect(queue_redraw)
		buttons[id]=button
		captions[id]=_label(Style.LABEL[id],Rect2(left+51,17,80,48),23,Art.PAPER)
	UI.icon(self,"yeast",Vector2(39,86),2.2)
	stock=_label("",Rect2(57,67,68,38),20,Art.MILK,HORIZONTAL_ALIGNMENT_LEFT)
	cost=_label("",Rect2(118,67,44,38),20,Art.BRIGHT)
	detail=_label("",Rect2(167,67,255,38),19,Art.GLASS)


func _fit(label:Label,text:String)->void:
	var px:=20
	while px>14 and UI.FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>label.size.x:
		px-=1
	label.text=text
	label.add_theme_font_size_override("font_size",px)


func refresh(model:Shift)->void:
	choice=model.style_id()
	for id:String in Style.IDS:
		UI.tip(buttons[id],model.style_tip(id)+"\n切换营业方式    Q / E")
		captions[id].self_modulate=Color.WHITE if id==choice else Color("ded0cb")
		captions[id].add_theme_color_override("font_color",Art.BRIGHT if id==choice else Art.PAPER)
	var required:=int(Style.COST[choice])
	var have:=Game.count("yeast")
	_fit(stock,"星酵 %d"%have)
	cost.text="−%d"%required if required else ""
	cost.add_theme_color_override("font_color",Art.CORAL if required>have else Art.BRIGHT)
	var terms:="常规客流   不耗星酵"
	if choice=="chef":
		var delay:=roundi(100*(Style.cook_factor(choice,model.level("cook"))-1))
		var pace:="照常出餐" if delay==0 else "用时 +%d%%"%delay
		terms="招牌小费 20–30%   "+pace
	elif choice=="rush":
		terms="多接 %d 位   出餐快，客人急"%Style.EXTRA_GUESTS
		if model.d.weather!=Shift.Weather.CLEAR:
			terms="高周转暂停   今晚限 %d 位"%model.guest_total()
	_fit(detail,terms)
	UI.tip(self,"现有 %d 星酵。"%have+"\n"+model.style_tip(choice))
	queue_redraw()


func _receipt(r:Dictionary)->void:
	choice=r.style
	_label(Style.LABEL[choice],Rect2(85,16,94,49),24,Art.BRIGHT)
	var amount:="招牌小费  +%d"%r.get("style_bonus",0)
	if choice=="rush":
		amount="加桌 %d 位   +%d"%[r.get("style_extra",0),r.get("style_sales",0)]
	payout=_label("",Rect2(183,16,232,49),23,Art.MILK)
	_fit(payout,amount)
	UI.icon(self,"yeast",Vector2(79,86),2.2)
	cost=_label("",Rect2(101,67,130,37),20,Art.BRIGHT)
	_fit(cost,"消耗 %d"%r.get("style_cost",0))
	detail=_label("",Rect2(235,67,132,37),20,Art.GLASS)
	_fit(detail,"酿得 %d"%r.yeast)
	var description:="招牌小费已计入小费。" if choice=="chef" else "加桌食客的实付金额已计入菜金和小费。"
	UI.tip(self,description+"\n账单中的星酵为扣除营业消耗后的净变化。")


func _utensil(id:String,x:int,y:int,lit:bool)->void:
	var lines:Array=ICONS[id]
	for row in lines.size():
		var line:String=lines[row]
		for col in line.length():
			var key:=line[col]
			if key==" ":continue
			var ink:Color=COLORS[key]
			if not lit:ink=ink.lerp(Color("743743"),.22)
			Art.tile(self,x+col*2,y+row*2,2,2,ink)


func _board(x:int,y:int,w:int,h:int,color:Color)->void:
	Art.tile(self,x+8,y,w-16,h,color)
	Art.tile(self,x+3,y+4,w-6,h-8,color)
	Art.tile(self,x,y+9,w,h-18,color)


func _draw()->void:
	for x in [56,386]:
		Art.tile(self,x-4,0,10,20,INK)
		Art.tile(self,x-2,0,6,20,Art.COPPER)
		for y in range(0,20,6):
			Art.tile(self,x-2,y,4,4,Art.HONEY)
			Art.tile(self,x+2,y+3,2,2,Art.BRIGHT)
	# The lower board tucks behind the carved wooden beam.
	_board(10,50,424,61,INK)
	_board(13,52,418,56,Color("a65538"))
	_board(16,52,412,53,Color("15252f"))
	Art.tile(self,24,105,396,2,Color("da9054"))
	_board(0,12,444,59,INK)
	_board(3,14,438,54,Art.COPPER)
	_board(5,15,434,49,Color("6f3432"))
	_board(7,19,430,42,Color("4f2532"))
	Art.tile(self,12,14,420,3,Art.HONEY)
	Art.tile(self,15,18,414,2,Color("9d4e32"))
	for x in [26,135,301,383]:
		Art.tile(self,x,14,30,2,Art.MILK)
		Art.tile(self,x,22,14,2,Color("783832"))
		Art.tile(self,x+18,58,22,2,Color("763328"))
	for x in [15,428]:
		Art.dot(self,Vector2(x,42),Art.COPPER,4)
	if bill:
		_utensil(choice,47,25,true)
		return
	for i in Style.IDS.size():
		var id:String=Style.IDS[i]
		var left:=21+SLOT*i
		var selected:=id==choice
		var hot:bool=buttons[id].is_hovered()
		if selected or hot:
			Art.glow(self,Vector2(left+65,39),Vector2(86,36),Color("ff9c4050") if selected else Color("ffdca532"))
		if selected:
			Art.tile(self,left+13,60,110,3,Art.BRIGHT)
			Art.dot(self,Vector2(left+68,62),Art.BRIGHT,4)
		_utensil(id,left+9,23 if hot else 26,selected or hot)
