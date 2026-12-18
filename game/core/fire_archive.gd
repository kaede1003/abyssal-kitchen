extends RefCounted
## Two ruins per biome in each of the 24 districts. Each eight recovered
## ovens from a habitat restore a different page of the old ship's cookbook.
const GUILDS:=16
const PER_PAGE:=8
const ALL:=24*32
const ROW:=[1,2,4,5,7,8,11,13,14,16,18,20,21,22,24,26,28,30,31,33,34,35,38,39,
	41,42,44,46,48,50,51,53,56,57,58,60,61,63,64,65,67,69,71,72,73,76,77,79,
	81,82,84,86,89,90,91,93,95,96,98,100,101,104,105,107,109,110,111,112,114,
	116,118,119,121,124,125,127,128,129,132,134,136,137,138,139,141,142,144,145,148,150,151,153,154,156,157,160]
const NOTES:=[
	"熄火前，厨师把灯菇种进了锅底。",
	"盐藏在页缝里，翻动时还在落雪。",
	"沙船停靠的日子，枣糕切成了小船。",
	"雨把最后一行洗掉了。碗里有梨香。",
	"旧水车又转了，石臼开始磨豆子。",
	"渔火一亮，港口就飘来海藻的香气。",
	"蒸笼浮上洞顶。孩子们用线把它牵回来。",
	"送餐的雪橇归队了，车上多了一副碗筷。",
	"海底看不到星星，就把星星做进果冻里。",
	"矿工敲响杯沿，厨房也跟着唱起来。",
	"在黑暗里等一会儿，糖梨会自己发亮。",
	"离开的人在荷叶上，写下明年见。",
	"春雷炸开栗子壳，孩子们满地捡。",
	"老灶又在冒气。它还记得第一张订单。",
	"炸响最后一炉玉米，工人们就下班了。",
	"菜单的背面，画着一条回家的路。"]


static func product(group:int,page:int)->String:
	return "P%03d"%ROW[group*6+page]


static func resolve(game)->Array[String]:
	var world:Dictionary=game.s.world
	var gifts:Array[String]=[]
	if not world.has("atlas") or not world.has("hearths"):return gifts
	var book:Dictionary=world.atlas.get("kitchen",{})
	var index:=str(world.district)
	if not book.has("stamps"):book={"stamps":{},"layers":{},"count":0,"pages":0}
	var mask:int=book.stamps.get(index,0)
	for id:String in world.hearths:
		if int(world.hearths[id])<4:continue
		var no:=int(id.substr(1))-1
		if no<0 or no>=32 or mask&(1<<no):continue
		mask|=1<<no
		var code:=str(no/2)
		var n:=int(book.layers.get(code,0))+1
		book.layers[code]=n
		book.count+=1
		if n%PER_PAGE==0:
			var recipe:=product(no/2,n/PER_PAGE-1)
			gifts.append(recipe)
			book.pages+=1
			game.give(recipe)
			game.log_line("找回旧菜单 · "+game.item_name(recipe))
		if n==2:game.log_line(NOTES[no/2])
	if mask!=0:
		book.stamps[index]=mask
		world.atlas.kitchen=book
		if not gifts.is_empty():
			game.notice("船上收到一份旧灶菜 · "+game.item_name(gifts.back()))
	return gifts


static func ending(state:Dictionary)->String:
	var archive:Dictionary=state.world.get("atlas",{}).get("kitchen",{})
	if archive.get("count",0)>=ALL:return "一颗星的团圆饭"
	if archive.get("stamps",{}).size()==24:return "灯下有家"
	return "下一站，开饭。"
