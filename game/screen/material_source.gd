extends RefCounted
## The warehouse and fabrication bench use the same local supply guide.
## A link only opens a report. It never pays or chooses the reward.
const L=preload("res://game/ui/ledger.gd")
const Ink=preload("res://game/ui/breeze.gd")
const UI=preload("res://game/ui/ui.gd")
const ROCKS:={
	"crystal":"横向找蓝色晶簇，常见于 20 米以下。",
	"chip":"38 米以下找机械矿层，或击败野外守卫。",
	"relic":"走访古代遗迹，或在 46 米以下寻找遗物矿床。"
}


static func hint(id:String)->String:
	# Legacy caves retain their earlier ore distribution.
	if not Game.s.world.get("continent",{}).has("relief"):return Game.item_tip(id)
	var m20 := Game.depth_meters(20)
	var m38 := Game.depth_meters(38)
	var m46 := Game.depth_meters(46)
	var base: String = ROCKS.get(id, "")
	if id == "crystal":
		base = "横向找蓝色晶簇，常见于 %d 米以下。" % m20
	elif id == "chip":
		base = "%d 米以下找机械矿层，或击败野外守卫。" % m38
	elif id == "relic":
		base = "走访古代遗迹，或在 %d 米以下寻找遗物矿床。" % m46
	if Game.s.world.get("atlas",{}).get("crosscut",false):
		if id=="crystal":return base+"\n远离井口横钻取岩芯，每层返航提炼一次。"
		if id=="chip":return "采集 %d 米以下的机械矿，或带回 %d 米起的岩芯。\n本星击败的第 5、13 种野外守卫各掉一枚。" % [m38, m20]
	return base


static func source(id:String)->Dictionary:
	var lead:={}
	for row in Game.Commissions.offers(Game.s):
		if row.claimed or not row.items.has(id):continue
		if row.ready:return row
		if lead.is_empty():lead=row
	return lead


static func draw(host:Control,id:String,box:Rect2,requested:Signal)->void:
	var order:=source(id)
	var wide:=box.size.x>200.
	if wide or order.is_empty():
		var area:=box
		if wide:area.size.x=169.
		var sale:=Ink.label(host,"仅可出售",area,20,Ink.Gold if wide else Ink.Fog,HORIZONTAL_ALIGNMENT_LEFT if wide else UI.RIGHT)
		sale.name="SellOnly_"+id
		UI.tip(sale,hint(id))
	if order.is_empty():return
	if wide:
		box.position.x+=175.
		box.size.x-=175.
	var text:="可领 ×%d"%order.items[id] if order.ready else "委托物资"
	var note:String=hint(id)+"\n"+order.title+"  ·  "+Game.cost_text(order.items)
	L.link(host,"SupplyReport_"+id,box,"journal",text,requested.emit.bind(order.key),note,
		Ink.Aqua if order.ready else Ink.Gold,19)
