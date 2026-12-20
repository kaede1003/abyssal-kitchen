extends RefCounted
## A short tasting flight occupies the first two existing seats. Keep both
## the accepted special and the paid components on the resumable receipt.
const Catalog=preload("res://game/core/catalog.gd")
const PICK:=14
const BLEND:=24
const ROTATE:=16
const RARE:=24
const PAIR:=42
const LIMIT:=3
const RATE:=.55


static func independent(a:String,b:String)->bool:
	if a==b or a=="bread" or b=="bread":return false
	if not Catalog.RECIPES.has(a) or not Catalog.RECIPES.has(b):return false
	# The two dishes cannot compete for a single fresh component, even if
	# the assistant starts cooking the second ticket first.
	for item in Catalog.RECIPES[a].cost:
		if Catalog.RECIPES[b].cost.has(item):return false
	return true


static func companion(shift)->String:
	var special:String=shift.d.special
	if shift.level("stove")<1 or not shift.local_recipe(special) or shift.servings(special)<1:return ""
	var second:=""
	var best:=0
	for id in Catalog.RECIPES:
		if not independent(special,id) or shift.servings(id)<1 or not shift.local_recipe(id):continue
		var value:int=shift.price(id,false,shift.specialty_count(id)>0)
		if value>best:
			best=value
			second=id
	return second


static func repeated(s:Dictionary,id:String)->bool:
	return s.report.get("signature","")==id


static func settle(s:Dictionary,d:Dictionary,guest:Dictionary,tip:int,stale:bool)->int:
	var dish:String=guest.dish
	if not s.world.get("journey",false) or dish=="bread":return tip
	var r:Dictionary=d.report
	var signature:bool=dish==d.special
	var advanced:bool=Catalog.RECIPES[dish].level>0
	if signature:r.signature=dish
	var fresh:bool=guest.get("fresh",false)
	var rare:bool=guest.get("deep",false) or (guest.get("chef_prepared",false) and r.get("course","dawn")!="dawn")
	if not fresh and not rare:
		# Reduce only the discretionary service and passenger tip. Recipe
		# prices, staff, weather, snacks, equipment and starter meals retain
		# their own rules. One shallow catch never upgrades the whole room.
		if advanced and (stale or (signature and repeated(s,dish))):
			return roundi(tip*RATE)
		return tip
	var previous:=int(r.get("table_bonus",0))
	if advanced and fresh and int(r.get("picked",0))<LIMIT:
		r.picked=int(r.get("picked",0))+1
		if guest.get("harvest",[]).size()>=2 and int(r.get("blends",0))<2:
			r.blends=int(r.get("blends",0))+1
	if advanced and signature and fresh and s.report.has("signature") and not repeated(s,dish):
		r.rotation=true
	if rare:r.deep_course=true
	if d.has("duo") and fresh:
		if signature:r.first_taste=true
		if dish==d.duo:r.second_taste=true
	var now:=total(r)
	if now>0:r.table_bonus=now
	return tip+now-previous


static func total(r:Dictionary)->int:
	var bonus:=int(r.get("blends",0))*BLEND+int(r.get("picked",0))*PICK
	if r.get("rotation",false):bonus+=ROTATE
	if r.get("deep_course",false):bonus+=RARE
	if r.get("first_taste",false) and r.get("second_taste",false):bonus+=PAIR
	return bonus


static func receipt(r:Dictionary)->String:
	var parts:=PackedStringArray()
	if r.get("picked",0)>0:parts.append("现采主菜  %d 份   +%d"%[r.picked,PICK*r.picked])
	if r.get("blends",0)>0:parts.append("鲜料组合  %d 份   +%d"%[r.blends,BLEND*r.blends])
	if r.get("rotation",false):parts.append("更换招牌   +%d"%ROTATE)
	if r.get("deep_course",false):parts.append("深层特餐   +%d"%RARE)
	if r.get("first_taste",false) and r.get("second_taste",false):parts.append("双味席   +%d"%PAIR)
	return "\n".join(parts)


static func valid_bill(bill:Dictionary)->bool:
	if bill.has("signature"):
		if not bill.signature is String or not Catalog.RECIPES.has(bill.signature) or bill.signature=="bread":return false
		if not bill.get("dishes") is Dictionary or not bill.dishes.get(bill.signature) is int or bill.dishes[bill.signature]<1:return false
	if not bill.get("picked",0) is int or bill.get("picked",0) not in range(LIMIT+1):return false
	if not bill.get("blends",0) is int or bill.get("blends",0) not in range(mini(2,bill.get("picked",0))+1):return false
	for key in ["rotation","deep_course","first_taste","second_taste"]:
		if not bill.get(key,false) is bool:return false
	if bill.get("rotation",false) and (not bill.has("signature") or bill.get("picked",0)==0):return false
	if bill.get("first_taste",false) and not bill.has("signature"):return false
	if not bill.get("table_bonus",0) is int or bill.get("table_bonus",0)!=total(bill):return false
	if bill.get("table_bonus",0)>0:
		if not bill.get("tips") is int or bill.tips<bill.table_bonus:return false
		if not bill.get("served") is int or bill.served<maxi(1,bill.get("picked",0)):return false
	return true


static func valid(s:Dictionary)->bool:
	var d:Dictionary=s.dinner
	var r:Dictionary=d.get("report",{})
	if d.has("duo"):
		if not s.world.get("journey",false) or not d.duo is String or not d.get("special") is String:return false
		if d.get("reserve",false) or not independent(d.special,d.duo):return false
	elif r.has("first_taste") or r.has("second_taste"):return false
	return valid_bill(r) and valid_bill(s.get("report",{}))
