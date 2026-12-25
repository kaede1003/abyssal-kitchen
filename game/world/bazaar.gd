extends RefCounted
## Transactions work from an offer ID and the live inventory. Never accept
## prices or quantities from a drawn row. Ship supply stations are removed:
## every material and supply must be explored or purchased from finite-stock
## surface/underground merchants, shops, vending machines, or the mysterious merchant.
const Gems = preload("res://game/world/gems.gd")
const Mag = preload("res://game/world/magazines.gd")
const C = preload("res://game/core/catalog.gd")
const Strata = preload("res://game/core/strata.gd")

const GOODS := [
	["air","med","cap","stone","bomb","ember"],
	["heal","cap","meat","med","air","vine"],
	["refill","eel","spice","air","lance","frost"],
	["ore","stone","scatter","lance","forge","storm"],
	["meat","spice","crystal","heal","refill","echo"],
	["chip","crystal","bomb","scatter","lance","rift"],
	["ore","crystal","chip","spice","eel","bomb"]
]
const SURFACE_GOODS := {
	10: ["cap","stone","ore","meat","med","air"],
	11: ["spice","eel","crystal","chip","bomb","scatter","lance","market"]
}
const QUOTAS := {
	"cap":3,"stone":2,"ore":2,"meat":2,"spice":2,"eel":2,"crystal":1,"chip":1,
	"air":2,"med":2,"bomb":2,"scatter":2,"lance":2,
	"heal":2,"refill":2,"forge":1,"market":2
}
const SURFACE_QUOTAS := {
	"cap":2,"stone":2,"ore":1,"meat":1,"spice":1,"eel":1,"crystal":1,"chip":1,
	"air":2,"med":2,"bomb":2,"scatter":2,"lance":2,"market":2
}
const FAVOURS := {
	"heal":["应急修补","med",35,"恢复 35 点生命，现场修复。"],
	"refill":["压缩氧气","air",60,"恢复 60 秒氧气，现场充填。"],
	"forge":["回收铜矿","ore",24,"用本次采到的铜矿换取星币。"]
}

static func material_unlocked(s:Dictionary,id:String)->bool:
	if not s.get("world",{}).has("continent"):
		return true
	if id in ["stone","ore","cap","meat","med","air","bomb","market"] or id in Mag.ORDERS or id in FAVOURS:
		return true
	var deepest_m:=Game.depth_meters(maxi(int(s.get("stats",{}).get("deepest",0)),int(s.get("dive",{}).get("deepest",0))))
	match id:
		"relic":
			return false
		"spice":
			return deepest_m>=120 or s.get("story_quests",{}).has("story_s1_survey") or int(s.get("stock",{}).get("spice",0))>0
		"eel":
			return deepest_m>=300 or s.get("story_quests",{}).has("story_s1_survey")
		"crystal":
			return s.get("story_quests",{}).has("story_rope_lv2") or Strata.stratum_pct(s,2)>=30
		"chip":
			return s.get("story_quests",{}).has("story_rope_lv3") and (Strata.stratum_pct(s,3)>=30 or deepest_m>=800)
	if id in C.ITEMS:
		return int(C.ITEMS[id][4])>0
	return true

static func ids(shop:Dictionary)->Array:
	if shop.is_empty():return []
	var k:=int(shop.get("kind",-1))
	var base:Array=[]
	if shop.get("surface",false):
		base=SURFACE_GOODS.get(k,[]).duplicate()
		for gid in Gems.merchant_stock(Game.s, k):
			if Gems.unlocked(Game.s, gid) and gid not in base:
				base.append(gid)
	elif k>=0 and k<GOODS.size():
		base=GOODS[k].duplicate()
		if k < 6:
			for gid in Gems.merchant_stock(Game.s, k):
				if Gems.unlocked(Game.s, gid) and gid not in base:
					base.insert(maxi(0, base.size() - 1), gid)
	var all_gems := Gems.all_ids()
	var filtered: Array = []
	for item_id in base:
		var sid := str(item_id)
		if sid in all_gems and not Gems.unlocked(Game.s, sid):
			continue
		if sid in C.ITEMS and not material_unlocked(Game.s, sid):
			continue
		filtered.append(item_id)
	return filtered

static func quote(d,shop:Dictionary,id:String)->Dictionary:
	if shop.is_empty() or not id in ids(shop):return {}
	var s:=Game.s
	var on_surface:=bool(shop.get("surface",false))
	var k:=int(shop.get("kind",-1))
	var sold_map:Dictionary=shop.get("sold",{})
	var quota:=int((SURFACE_QUOTAS if on_surface else QUOTAS).get(id,1))
	var sold:=int(sold_map.get(id,0))
	var row:={"id":id,"icon":id,"label":Game.item_name(id),"tip":"","stock":"","qty":1,
		"cost":0,"token":"","fee":0,"reason":"","left":maxi(0,quota-sold)}
	if id in C.SUPPLIES:
		var data:Array=C.SUPPLIES[id]
		row.cost=data[1]+(2 if on_surface else 4)
		row.tip=data[2]
		row.stock=str(int(s.consumables.get(id,0)))
		row.tip+="\n随身携带上限 9"
		if s.consumables[id]>=9:row.reason="随身补给已满"
		if k==1 and id=="med":row.cost=14
	elif id in Mag.ORDERS:
		var spec:Dictionary=Mag.FEEDS[id]
		var bill:=Mag.quote(s,id)
		row.label=spec.name
		row.tip=Game.item_name(id)+"  "+Mag.tip(s,id)
		row.stock=str(int(s.magazines.get(id,{}).get("reserve",0)))
		row.tip+="\n备弹上限 %d 发"%spec.limit
		if bill.is_empty():
			row.reason="备弹已满"
		else:
			row.qty=bill.qty
			row.cost=bill.price
			if not on_surface:row.cost=ceili(bill.price*(.85 if k==3 else 1.15))
	elif id in C.ITEMS:
		var spec:Array=C.ITEMS[id]
		var ref_price:=int(spec[4])
		if ref_price<=0:return {}
		row.cost=ceili(float(ref_price)*1.50) if on_surface else (ref_price if k==6 else ceili(float(ref_price)*1.1))
		if not on_surface:
			if k==1 and id=="cap":row.cost=maxi(8,ref_price-2)
			if k==3 and id in ["ore","stone"]:row.cost=maxi(10,ref_price-3)
		row.tip=str(spec[5])
		row.stock=str(Game.count(id,false)+Game.count(id,true))
		if not on_surface:
			var fit_w:=floori((Game.attr("weight")-Game.weight())/Game.unit_weight(id))
			var fit_v:=floori((Game.attr("volume")-Game.volume())/Game.unit_volume(id))
			if mini(fit_w,fit_v)<1:
				row.reason="背包空间不足"
	elif id=="market":
		row.icon="fuel"
		row.label="黑市燃料"
		row.cost=45
		row.tip="偶数日带货返航并招待灰帽商人，次日限量供应 2 格。"
		row.stock=str(int(s.fuel))
		if not s.market:
			row.left=0
			row.reason="今日未到"
		elif s.market_left<=0 or row.left<=0:
			row.left=0
			row.reason="本回合售罄"
		elif s.fuel>=s.max_fuel:row.reason="燃料已满"
		else:row.left=mini(row.left,int(s.market_left))
	elif id in FAVOURS:
		if not is_instance_valid(d):return {}
		var service:Array=FAVOURS[id]
		row.label=service[0]
		row.icon=service[1]
		row.tip=service[3]
		row.stock="即用"
		match id:
			"heal":
				row.qty=mini(35,ceili(d.hp_max-d.hp))
				if row.qty<1:row.reason="生命已满"
				row.token="cap"
				row.fee=2
			"refill":
				row.qty=mini(60,ceili(d.air_max-d.oxygen))
				if row.qty<1:row.reason="氧气已满"
				row.cost=9
			"forge":
				row.token="ore"
				row.fee=2
				row.stock="+24 星币"
	elif id in Gems.all_ids():
		row.label=Gems.label(id)
		row.tip=Gems.description(id)
		row.cost=Gems.price(s,id)
		row.stock=str(Gems.count(s,id))
		row.token=Gems.TRIBUTE[id][0]
		row.fee=Gems.TRIBUTE[id][1]
		row.tip+="\n每颗星球每天合计限购一颗，重复购入同种宝石加价。"
		if Gems.count(s,id)>=Gems.GUNS.size():row.reason="宝石已满"
		elif Gems.sold_today(s):
			row.left=0
			row.reason="今日宝石已售出"
		elif not Gems.unlocked(s,id):
			row.reason="须先击败"+Game.bounty(Gems.DEEDS[id])
	else:return {}
	if row.left<=0 and row.reason.is_empty():row.reason="本回合售罄"
	if row.fee>0:
		var have:=Game.count(row.token,not on_surface)
		row.tip+="\n持有%s ×%d"%[Game.item_name(row.token),have]
		if have<row.fee and row.reason.is_empty():row.reason="缺少"+Game.item_name(row.token)
	if row.cost>s.credits and row.reason.is_empty():row.reason="星币不足"
	return row

static func buy(d,shop:Dictionary,id:String)->bool:
	if shop.is_empty():return false
	var on_surface:=bool(shop.get("surface",false))
	if on_surface:
		if Game.s.phase!="base" or d!=null:return false
		if int(shop.get("day",-1))!=Game.s.day:return false
	else:
		if not is_instance_valid(d) or Game.s.phase!="dive" or d.card!="shop" or d.hp<=0 or d.finished or d.recovering or d.fauna.boss_active:return false
		if not is_same(d.shops.current,shop) or not d.shops.near(d,shop):return false
		if shop.day!=Game.s.day or not Game.s.world.has("shops") or not is_same(d.shops.sites,Game.s.world.shops.sites):return false
	var row:=quote(d,shop,id)
	if row.is_empty() or not row.reason.is_empty() or row.left<=0:return false
	if Game.s.credits<row.cost:return false
	if row.fee>0 and Game.count(row.token,not on_surface)<row.fee:return false
	if id in Gems.all_ids():
		if Gems.sold_today(Game.s) or not Gems.unlocked(Game.s,id):return false
		if not Gems.grant(Game.s,id):return false
	elif id in Mag.ORDERS:
		if Mag.grant(Game.s,id,row.qty)!=row.qty:return false
	elif id in C.SUPPLIES:
		Game.s.consumables[id]=int(Game.s.consumables.get(id,0))+1
	elif id in C.ITEMS:
		if on_surface:
			Game.give(id,1)
		else:
			if Game.carry(id,1)<=0:return false
	elif id=="market":
		if not Game.s.market or Game.s.market_left<=0 or Game.s.fuel>=Game.s.max_fuel:return false
		Game.s.market_left-=1
		Game.s.fuel=mini(Game.s.max_fuel,Game.s.fuel+1)
	elif id=="heal":d.hp=minf(d.hp_max,d.hp+row.qty)
	elif id=="refill":d.oxygen=minf(d.air_max,d.oxygen+row.qty)
	elif id=="forge":Game.s.credits+=24
	else:return false
	Game.s.credits-=row.cost
	if row.fee>0:
		if on_surface:
			Game.give(row.token,-row.fee)
		else:
			Game.s.bag[row.token]-=row.fee
			if Game.s.bag[row.token]<=0:Game.s.bag.erase(row.token)
	var sold_map:Dictionary=shop.get_or_add("sold",{})
	sold_map[id]=int(sold_map.get(id,0))+1
	Game.inc("barter")
	if is_instance_valid(d):d.sync_save()
	Game.save_game()
	Sound.fx("cash")
	return true
