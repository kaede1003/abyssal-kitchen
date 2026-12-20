extends RefCounted
## A single commissioned bowl on the first existing seat. "rice" remains the
## kitchen's base dish for scheduling and recipe accounting. No auto-order,
## passenger swap or extra signature dish is introduced in the general menu.
const EXTRA:=58
const TITLE:="夜航船饭"
const ID:="bento"


static func route(s:Dictionary)->Dictionary:
	return s.get("world",{}).get("atlas",{}).get("convoy",{})


static func ingredient(book:Dictionary)->String:
	return "pearls" if book.steps[0]==1 else "spice"


static func issue(shift)->String:
	var book:=route(Game.s)
	if not book.get("paid",false):return "尚未护送专列"
	if book.has("bento"):return "本星已收录"
	if shift.d.has("private_order"):return "首席已留给私房菜"
	if shift.d.has("duo"):return "首席已留给双味席"
	if shift.level("stove")<1:return "需一级炉灶"
	var missing:=PackedStringArray()
	for item in ["eel","cap",ingredient(book)]:
		if Game.count(item)<1:missing.append(Game.item_name(item))
	return "" if missing.is_empty() else "缺"+"、".join(missing)


static func toggle(shift)->bool:
	if shift.d.stage!="prep" or not is_same(shift.d,Game.s.dinner):return false
	if shift.d.has("bento"):
		shift.d.erase("bento")
		return true
	if not issue(shift).is_empty():return false
	shift.d.bento=ingredient(route(Game.s))
	return true


static func assign(d:Dictionary,guest:Dictionary)->void:
	if not d.has("bento") or d.index!=0:return
	guest.dish="rice"
	guest.ingredient=d.bento
	guest.bento="reserved"


static func deliver(d:Dictionary,guest:Dictionary)->int:
	if guest.get("bento")!="charged":return 0
	var book:=route(Game.s)
	if book.has("bento") or d.report.has("bento_extra"):return 0
	book.bento=Game.s.day
	d.report.bento_extra=EXTRA
	Game.log_line(TITLE+" · 第一次摆上这颗星球的餐桌。")
	return EXTRA


static func _bill(r:Dictionary,book:Dictionary,day:int)->bool:
	if not r.has("bento_extra"):return true
	if book.get("bento")!=day or not r.bento_extra is int or r.bento_extra!=EXTRA:return false
	return r.get("dishes") is Dictionary and r.dishes.get("rice") is int and r.dishes.rice>=1 and r.get("base") is int and r.base>=EXTRA


static func valid(s:Dictionary)->bool:
	var d:Dictionary=s.dinner
	var book:=route(s)
	if not _bill(s.report,book,s.day-1):return false
	if not d.get("report",{}) is Dictionary:return false
	if not d.get("slots",[]) is Array or not d.get("queue",[]) is Array:return false
	var r:Dictionary=d.get("report",{})
	if not _bill(r,book,s.day):return false
	var paid:=r.has("bento_extra")
	if paid and not d.has("bento"):return false
	if d.has("bento"):
		if s.phase!="dinner" or not book.get("paid",false) or book.has("bento")!=paid:return false
		if s.shop.get("stove",0)<1:return false
		if d.bento!=ingredient(book) or d.has("private_order") or d.has("duo"):return false
		if d.get("stage") not in ["prep","service","report"] or (paid and d.stage=="prep"):return false
	# An order may depart unpaid. A cooked or paid bowl must have passed
	# through the same one-time transaction before a save can be restored.
	var found:=false
	for g in d.get("slots",[]):
		if not g is Dictionary:return false
		if not g.has("bento"):continue
		if found or not d.has("bento") or d.stage!="service":return false
		if g.get("dish")!="rice" or g.get("ingredient")!=d.bento or g.has("chef_order"):return false
		if d.get("queue",[]).is_empty() or not d.queue[0] is Dictionary or g.get("kind")!=d.queue[0].get("kind"):return false
		if not g.get("paid") is int or g.paid<0 or paid!=(g.paid>0):return false
		if not g.has("state"):return false
		if g.state in ["cook","fly","eat"] or paid:
			if g.bento!="charged" or paid!=(g.state in ["eat","leave"]):return false
		elif g.bento!="reserved" or g.get("state") not in ["arrive","wait","leave","mad"]:return false
		found=true
	for g in d.get("queue",[]):
		if not g is Dictionary or g.has("bento"):return false
	return true
