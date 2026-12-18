extends RefCounted
## Transactions work from an offer ID and the live inventory. Never accept
## prices or quantities from a drawn row. Only carried items are bartered.
const Gems = preload("res://game/world/gems.gd")
const Mag = preload("res://game/world/magazines.gd")
const C = preload("res://game/core/catalog.gd")
const SHIP := ["med","air","bomb","scatter","lance","market"]
const GOODS := [
	["air","med","scatter","bomb","ember"],
	["heal","air","med","vine"],
	["refill","air","bomb","lance","frost"],
	["scatter","lance","bomb","forge","storm"],
	["heal","refill","med","echo"],
	["refill","bomb","scatter","lance","rift"]
]
const QUOTAS := {"air":2,"med":2,"bomb":2,"scatter":2,"lance":2,"heal":2,"refill":2,"forge":1}
const FAVOURS := {
	"heal":["应急修补","med",35,"恢复 35 点生命，现场修复。"],
	"refill":["压缩氧气","air",60,"恢复 60 秒氧气，现场充填。"],
	"forge":["回收铜矿","ore",24,"用本次采到的铜矿换取星币。"]
}

static func ids(shop:Dictionary)->Array:
	return SHIP if shop.is_empty() else GOODS[shop.kind]

static func quote(d,shop:Dictionary,id:String)->Dictionary:
	if not id in ids(shop):return {}
	var s:=Game.s
	var away:=not shop.is_empty()
	var k:=int(shop.get("kind",-1))
	var row:={"id":id,"icon":id,"label":Game.item_name(id),"tip":"","stock":"","qty":1,
		"cost":0,"token":"","fee":0,"reason":"","left":-1}
	if away:
		row.left=int(QUOTAS.get(id,1))-int(shop.sold.get(id,0))
	if id in C.SUPPLIES:
		var data:Array=C.SUPPLIES[id]
		row.cost=data[1]+(4 if away else 0)
		row.tip=data[2]
		row.stock="×%d"%s.consumables[id]
		row.tip+="\n携带上限 9"
		if s.consumables[id]>=9:row.reason="随身补给已满"
		if k==1 and id=="med":row.cost=14
	elif id in Mag.ORDERS:
		var spec:Dictionary=Mag.FEEDS[id]
		var bill:=Mag.quote(s,id)
		row.label=spec.name
		row.tip=Game.item_name(id)+"  ·  "+Mag.tip(s,id)
		row.stock="%d 发"%s.magazines[id].reserve
		row.tip+="\n备弹上限 %d 发"%spec.limit
		if bill.is_empty():
			row.reason="备弹已满"
		else:
			row.qty=bill.qty
			row.cost=bill.price
			if away:row.cost=ceili(bill.price*(.8 if k==3 else 1.2))
	elif id=="market":
		row.icon="fuel"
		row.label="黑市燃料"
		row.cost=45
		row.tip="灰帽商人在店时限购两格"
		if s.world.has("continent"):
			row.tip="偶数日带货返航并招待灰帽商人，次日限购两格。"
		row.stock="%d 格"%s.fuel
		row.tip+="\n油箱容量 %d 格"%s.max_fuel
		if not s.market:row.reason="今日未到"
		elif s.market_left<=0:row.reason="售罄"
		elif s.fuel>=s.max_fuel:row.reason="燃料已满"
		else:row.left=s.market_left
	elif id in FAVOURS:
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
	elif id in Gems.IDS:
		row.label=Gems.LABELS[id]
		row.tip=Gems.DESCRIPTIONS[id]
		row.cost=Gems.price(s,id)
		row.stock="持有 %d"%Gems.count(s,id)
		row.token=Gems.TRIBUTE[id][0]
		row.fee=Gems.TRIBUTE[id][1]
		row.tip+="\n每颗星球每天合计限购一颗，重复购入同种宝石加价。"
		if Gems.count(s,id)>=Gems.GUNS.size():row.reason="宝石已满"
		elif Gems.sold_today(s):
			row.left=0
			row.reason="今日宝石已售出"
		elif not Gems.unlocked(s,id):
			row.reason="须先击败"+Game.BOUNTIES[Gems.DEEDS[id]]
	else:return {}
	if row.left==0 and row.reason.is_empty():row.reason="售罄"
	if row.fee>0:
		var have:=Game.count(row.token,true)
		row.tip+="\n背包中有%s ×%d"%[Game.item_name(row.token),have]
		if have<row.fee and row.reason.is_empty():row.reason="背包缺"+Game.item_name(row.token)
	if row.cost>s.credits and row.reason.is_empty():row.reason="星币不足"
	return row

static func buy(d,shop:Dictionary,id:String)->bool:
	if shop.is_empty():
		if Game.s.phase!="base" or d!=null:return false
		if id in Mag.ORDERS:return Game.buy_ammo(id)
		if id in C.SUPPLIES:return Game.buy_supply(id)
		return id=="market" and Game.make_fuel("market")
	if not is_instance_valid(d) or Game.s.phase!="dive" or d.card!="shop" or d.hp<=0 or d.finished or d.recovering or d.fauna.boss_active:return false
	if not is_same(d.shops.current,shop) or not d.shops.near(d,shop):return false
	if shop.day!=Game.s.day or not Game.s.world.has("shops") or not is_same(d.shops.sites,Game.s.world.shops.sites):return false
	var row:=quote(d,shop,id)
	if row.is_empty() or not row.reason.is_empty() or row.left<=0:return false
	if id in Gems.IDS:
		if not Gems.grant(Game.s,id):return false
	elif id in Mag.ORDERS:
		if Mag.grant(Game.s,id,row.qty)!=row.qty:return false
	elif id in C.SUPPLIES:Game.s.consumables[id]+=1
	elif id=="heal":d.hp=minf(d.hp_max,d.hp+row.qty)
	elif id=="refill":d.oxygen=minf(d.air_max,d.oxygen+row.qty)
	elif id=="forge":Game.s.credits+=24
	else:return false
	Game.s.credits-=row.cost
	if row.fee>0:
		Game.s.bag[row.token]-=row.fee
		if Game.s.bag[row.token]==0:Game.s.bag.erase(row.token)
	shop.sold[id]=int(shop.sold.get(id,0))+1
	Game.inc("barter")
	d.sync_save()
	Game.save_game()
	Sound.fx("cash")
	return true
