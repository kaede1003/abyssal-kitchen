extends Control
## A matching wax seal on the courier, the kitchen check and the postcard.
## These small native-pixel stamps never occupy an order slot.
const Letter=preload("res://game/food/convoy_letter.gd")
const UI=preload("res://game/ui/ui.gd")
const Paper=preload("res://game/food/counter.gd")
const INK:={"x":Color("1e1b36"),"a":Color("5b3456"),"c":Color("bf553b"),"r":Color("ff7372"),
	"g":Color("ffb94e"),"y":Color("ffe08c"),"w":Color("fff8da"),"s":Color("aefbff"),
	"b":Color("5bb4ec"),"p":Color("5269bf"),"t":Color("276995"),"m":Color("68ffcb")}
const WHALE:=[
	"....s.s..........","...b.s....xx.....",".....s...xbx..xxx",
	"...xxxxxxxpx.xxpx","..xssbbbbbbxxbbtx",".xsbbbbbbbbbpbtx.",
	".xbsxbbbbbpbpbx..",".xbbwbbbbpppbtx..",".xbbrbbppbpttx...",
	".xwwwsssbptxx....","..xsswwsxtx......","...xxxxxxx......."]
const POD:=[
	"......xxxxx......","....xxgggggxx....","...xgywwyyyggx...",
	"..xggaacccaaggx..",".xcgxxxxxxxxxgcx.",".xgyxmtxxxmtxygx.",
	".xcgxstxxxstxgcx.",".xacxxxxxxxxxcax.","..xccgwwwwwgccx..",
	"...xaccgggccax...","...xgaaxxxaagx...","...xxxx...xxxx..."]
const LETTER:=[
	"xxxxxxxxxxx","xwwwwwwwwwx","xgywwwwwygx","xyggwwwggyx",
	"xyyygcgyyyx","xwwycrcywwx","xgyyyyyyygx","xxxxxxxxxxx"]
const HEART:=[".xx..xx.","xrrxxrrx","xwrrrrrx","xrrrrrrx",".xrrrrx.","..xrrx..","...xx..."]
const TEAR:=["..x..",".xsx.",".xbx.","xwsbx","xsbbx","xtbbx",".xxx."]
var whale:=false
var happy:=false
var encounter:=0


static func _stamp(c:CanvasItem,p:Vector2,pattern:Array,s:=1)->void:
	var origin:Vector2=(p-Vector2(pattern[0].length(),pattern.size())*s*.5).round()
	for y in pattern.size():
		var row:String=pattern[y]
		for x in row.length():
			if row[x]!=".":c.draw_rect(Rect2(origin+Vector2(x,y)*s,Vector2.ONE*s),INK[row[x]])


static func envelope(c:CanvasItem,p:Vector2,scale_px:=1)->void:
	_stamp(c,p,LETTER,scale_px)


static func messenger(c:CanvasItem,p:Vector2,guest:Dictionary,t:float)->void:
	var book:=Letter.today(Game.s)
	if book.is_empty():return
	var bob:=roundf(sin(t*4.)) if Game.settings.motion else 0.
	if guest.state=="wait":
		envelope(c,p+Vector2(-8.,9.+bob))
		return
	var lost:bool=guest.state in ["mad","leave"] and guest.paid<=0
	var served:bool=guest.state in ["eat","leave"] and guest.paid>0
	if guest.state=="arrive" or guest.state=="leave":
		envelope(c,p+Vector2(0,bob))
	else:
		_stamp(c,p+Vector2(0,bob),WHALE if book.steps[0] else POD)
	if lost or served:
		_stamp(c,p+Vector2(8,-5.+bob),HEART if served else TEAR)


func hang(parent:Control,book:Dictionary)->void:
	var words:=Letter.text(book)
	if words.is_empty():
		queue_free()
		return
	name="ConvoyPost"
	whale=book.steps[0]==1
	happy=book.note.served
	encounter=book.steps[2]
	UI.place(parent,self,Rect2(24,94,388,154))
	var lines:=words.split("\n")
	UI.label(self,lines[0],Rect2(23,18,240,32),22,Paper.LEAF)
	UI.label(self,lines[1],Rect2(22,67,352,34),19,Paper.PRINT)
	UI.label(self,lines[2],Rect2(22,101,302,33),19,Paper.BROWN)


func _draw()->void:
	Paper.paper(self,Rect2(Vector2.ZERO,size),117)
	for j in 22:
		var p:=Vector2(11+j*17,3)
		draw_line(p+Vector2(0,6),p+Vector2(6,0),Paper.LEAF if j%2 else Paper.OXIDE,5)
	Paper.dashed(self,22,57,236)
	Paper.dashed(self,23,135,335)
	# The postmark changes with the last shot. An intact arc is the wake
	# left by a retreating beast. The other is pierced by a spear.
	draw_arc(Vector2(285,42),18.,0.,TAU,30,Color(Paper.OXIDE,.45),2,true)
	for j in 3:
		draw_arc(Vector2(274,32+6*j),14.,2.94,5.5,13,Color(Paper.OXIDE,.38),1.5,true)
	if encounter==1:draw_line(Vector2(269,58),Vector2(300,26),Color(Paper.OXIDE,.65),2,true)
	if encounter==2:
		# Echo walk: the intact heart still beats beneath the bridge.
		draw_polyline(PackedVector2Array([Vector2(261,47),Vector2(278,47),Vector2(282,37),
			Vector2(288,52),Vector2(292,46),Vector2(301,46)]),Paper.LEAF,2,true)
	Paper.tile(self,305,17,65,46,Color("c29977"))
	Paper.tile(self,307,19,61,42,Color("1c4e6f") if whale else Color("85444c"))
	for i in 8:
		for y in [16,62]:Paper.tile(self,309+8*i,y,3,3,Paper.PAPER)
	_stamp(self,Vector2(337,39),WHALE if whale else POD,3)
	_stamp(self,Vector2(363,58),HEART if happy else TEAR,2)
	envelope(self,Vector2(340,114),3)
