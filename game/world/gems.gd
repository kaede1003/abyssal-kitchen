extends RefCounted
## One crystal can be mounted on exactly one weapon. Inventory is the total,
## including the mounted stones. No mutation on an impossible arrangement.
const IDS:=["ember","frost","storm","vine","echo","rift"]
const LABELS:={"ember":"焰心石","frost":"雾凇石","storm":"雷纹石","vine":"青藤玉","echo":"回声晶","rift":"裂隙晶"}
const PRICE:={"ember":120,"vine":135,"frost":175,"storm":195,"echo":255,"rift":290}
# Trade deeds stay with their planet. They never consume a guardian core,
# which can still be spent on drilling, equipment or ship repairs.
const DEEDS:={"ember":26,"vine":26,"frost":58,"storm":58,"echo":92,"rift":92}
const TRIBUTE:={"ember":["ore",2],"vine":["cap",4],"frost":["crystal",2],
	"storm":["chip",2],"echo":["relic",2],"rift":["chip",3]}
const MERCHANT:={"ember":"井道补给机","vine":"露芽药铺","frost":"冰泉冷柜",
	"storm":"钳匠工坊","echo":"星铃商队","rift":"旧舰密库"}
const FIND:={"32":["ember","vine"],"80":["frost","storm"]}
const REQUIRED:=3
const TINT:={"ember":Color("ff744e"),"frost":Color("84ebff"),"storm":Color("ffcc4e"),"vine":Color("75ec88"),"echo":Color("c3a1ff"),"rift":Color("ff78af")}
const GUNS:=["blade","pulse","scatter","lance","arc"]
const TRIGGER:={"ember":"3 米内命中","frost":"远距命中","storm":"每 2 次命中","vine":"耐久低于 65%","echo":"每 3 次命中","rift":"目标耐久低于 45%"}
const SCALE:={"ember":1.0,"frost":1.0,"storm":1.25,"vine":1.25,"echo":1.70,"rift":1.50}
const BONUS:={"ember":.22,"frost":.32,"storm":.1,"vine":.18,"echo":.39,"rift":.16}
const ACTION:={"ember":"爆燃","frost":"冰棱","storm":"连雷","vine":"汲取","echo":"复响","rift":"穿星"}
const DESCRIPTIONS:={
	"ember":"3 米内命中 · 爆燃波及 2 米内两名敌人。",
	"frost":"4 米外命中（刀 1 米）· 冰棱延迟普通敌人的下一击。",
	"storm":"每 2 次命中 · 电弧向附近的两名敌人跳转。",
	"vine":"耐久低于 65% 时命中 · 汲取耐久，与汲能泵共用冷却。",
	"echo":"每 3 次命中 · 在命中位置再引爆一次声波。",
	"rift":"命中耐久低于 45% 的敌人 · 贯穿至其后方的敌人。"
}
# Gem cutting profiles. Each pair gives the inclusive edges of a facet row.
const CUTS:=[
	[7,8,5,10,4,11,3,12,2,13,2,13,1,14,1,14,1,14,2,13,2,13,3,12,4,11,6,9],
	[7,8,6,9,5,10,4,11,4,11,3,12,3,12,3,12,3,12,4,11,4,11,5,10,6,9,7,8],
	[4,11,3,12,2,13,1,14,0,15,0,15,1,14,2,13,3,12,4,11,5,10,6,9,7,8],
	[10,13,7,13,5,14,4,14,3,14,2,13,2,13,1,12,1,12,1,11,2,10,2,9,3,7,3,4],
	[5,10,3,12,2,13,1,14,1,14,0,15,0,15,0,15,0,15,1,14,1,14,2,13,3,12,5,10],
	[11,13,10,13,9,14,8,14,6,13,3,13,2,12,2,12,3,11,3,11,2,9,2,7,1,5,1,3]
]
const GLYPHS:=[
	["...x.","..xx.",".xx.x","xxxxx","xx.xx",".xxx."],
	["..x..","x.x.x",".xxx.","..x..",".xxx.","x.x.x"],
	["..xxx",".xxx.","xxx..","xxxxx","..xx.",".xx.."],
	["....x",".x.x.",".xx..","..xx.",".x..x","x...."],
	[".xxx.","x...x","x.x.x","x...x",".xxx.","....."],
	["....x","..xx.","xxx..",".xxx.","..x..","xx..."]
]
static var _cuts:Dictionary={}

static func _bake(id:String)->Texture2D:
	var idx:=IDS.find(id)
	var cut:Array=CUTS[idx]
	var glyph:Array=GLYPHS[idx]
	var t:Color=TINT[id]
	var image:=Image.create(16,16,false,Image.FORMAT_RGBA8)
	var rim:=t.lerp(Color("110c30"),.73)
	for y in cut.size()/2:
		var left:int=cut[2*y]
		var right:int=cut[2*y+1]
		for x in range(left,right+1):
			var depth:=mini(mini(x-left,right-x),mini(y,cut.size()/2-1-y))
			var side:=x-8
			var top:=y-6
			var tone:=t
			if depth==0:
				tone=rim
			elif depth==1:
				tone=t.lerp(Color.WHITE,.68) if side+top<0 else t.darkened(.21)
			elif depth==2:
				tone=t if side+top<0 else t.lerp(Color("1e1754"),.59)
			elif absf(side)>absf(top):
				tone=t.darkened(.22) if side<0 else t.lerp(Color("541945"),.52)
			else:
				tone=t.darkened(.32) if top<0 else t.darkened(.16)
			if x>=6 and x<11 and y>=4 and y<10 and glyph[y-4][x-6]=="x":
				tone=Color("fffbe9")
			image.set_pixel(x,y+1,tone)
	var pin:=Vector2i(cut[6]+1,5)
	for off in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
		image.set_pixelv(pin+off,t.lerp(Color.WHITE,.72))
	image.set_pixelv(pin,Color.WHITE)
	return ImageTexture.create_from_image(image)

static func icon(c:CanvasItem,center:Vector2,id:String,size:float=32.0)->void:
	if id not in IDS:return
	if not _cuts.has(id):_cuts[id]=_bake(id)
	c.draw_texture_rect(_cuts[id],Rect2((center-Vector2.ONE*size*.5).round(),Vector2.ONE*size),false)

static func fresh()->Dictionary:
	return {"stock":{},"sockets":{},"hits":{}}

static func count(state:Dictionary,id:String)->int:
	return int(state.get("gems",{}).get("stock",{}).get(id,0))

static func grant(state:Dictionary,id:String,qty:=1)->bool:
	if id not in IDS or qty<1 or count(state,id)+qty>GUNS.size():return false
	if not state.has("gems"):state.gems=fresh()
	state.gems.stock[id]=count(state,id)+qty
	return true

static func price(state:Dictionary,id:String)->int:
	return ceili(PRICE[id]*(1.0+count(state,id)*.5))

static func unlocked(state:Dictionary,id:String)->bool:
	return int(state.world.get("elites",{}).get(str(DEEDS[id]),0))>0

static func sold_today(state:Dictionary)->bool:
	# Read the ordinary store ledger so an in-progress older save that
	# already purchased a crystal today cannot buy at the next store.
	for shop in state.world.get("shops",{}).get("sites",[]):
		if shop.day!=state.day:continue
		for gem in shop.sold:
			if gem in IDS and shop.sold[gem]>0:return true
	return false

static func band(y:int)->String:
	return "80" if y>=80 else "32" if y>=32 else ""

static func seals(world:Dictionary,key:String)->Array:
	return world.get("gem_seals",{}).get(key,[])

static func ruin_hint(world:Dictionary,y:int)->String:
	var key:=band(y)
	if key.is_empty():return ""
	var missing:=REQUIRED-seals(world,key).size()
	if missing<=0:return ""
	var depth:="32 至 79 米" if key=="32" else "80 米及更深处"
	return "%s  ·  再解封 %d 座遗迹可得宝石"%[depth,missing]

## Count distinct completed puzzles, never the number of interactions.
## Choosing a chest or reloading before opening it cannot reroll the stone.
static func unseal(state:Dictionary,room:Dictionary)->String:
	var key:=band(room.chest.y)
	if key.is_empty() or room.micro or not room.state.open or not room.state.looted:return ""
	var world:Dictionary=state.world
	var entries:=seals(world,key)
	if entries.size()>=REQUIRED or room.id in entries:return ""
	if not world.has("gem_seals"):world.gem_seals={}
	entries.append(room.id)
	world.gem_seals[key]=entries
	if entries.size()<REQUIRED:return ""
	# Prefer the least represented stone. A full collection of both
	# still receives a sellable relic instead of a sixth unusable copy.
	var pool:Array=FIND[key]
	var pick:=posmod(hash(Vector2i(state.seed_id,int(key))),pool.size())
	for id in pool:
		if count(state,id)<count(state,pool[pick]):pick=pool.find(id)
	return pool[pick] if grant(state,pool[pick]) else "relic"

static func installed(state:Dictionary,gun:String)->Array:
	return state.get("gems",{}).get("sockets",{}).get(gun,[]).duplicate()

static func used(state:Dictionary,id:String,ignore:="")->int:
	var total:=0
	for k in state.get("gems",{}).get("sockets",{}):
		if k!=ignore and id in state.gems.sockets[k]:total+=1
	return total

static func valid_pair(pair:Variant)->bool:
	if not pair is Array or pair.size()>2:return false
	for stone in pair:
		if stone not in IDS or pair.count(stone)!=1:return false
	return true

static func valid(state:Dictionary)->bool:
	var seals_by_band:Variant=state.get("world",{}).get("gem_seals",{})
	if not seals_by_band is Dictionary:return false
	var seen:={}
	for key in seals_by_band:
		var group:Variant=seals_by_band[key]
		if key not in FIND or not group is Array or group.size()>REQUIRED:return false
		for room_id in group:
			if not room_id is String or seen.has(room_id):return false
			seen[room_id]=true
	if not state.has("gems"):return true
	var g:Variant=state.gems
	if not g is Dictionary:return false
	for k in ["stock","sockets","hits"]:
		if not g.get(k) is Dictionary:return false
	for id in g.stock:
		if id not in IDS or not g.stock[id] is int or g.stock[id] not in range(1,6):return false
	for gun in g.sockets:
		if gun not in GUNS or state.gear.get(gun,0)<1 or not valid_pair(g.sockets[gun]):return false
	for id in IDS:
		if used(state,id)>count(state,id):return false
	for gun in g.hits:
		if gun not in GUNS or not g.hits[gun] is int or g.hits[gun] not in range(6):return false
	return true

static func set_pair(state:Dictionary,gun:String,pair:Array)->bool:
	if gun not in GUNS or state.gear.get(gun,0)<=0 or not valid_pair(pair):return false
	for id in pair:
		if used(state,id,gun)>=count(state,id):return false
	if not state.has("gems"):state.gems=fresh()
	if installed(state,gun)==pair:return true
	state.gems.sockets[gun]=pair.duplicate()
	state.gems.hits[gun]=0
	return true

static func fixture(state:Dictionary,gun:String,pair:Array)->void:
	state.gems=fresh()
	for id in pair:grant(state,id)
	set_pair(state,gun,pair)

static func tax(pair:Array)->float:
	return [1.0,1.05,1.12][pair.size()]

static func factor(pair:Array)->float:
	return float(SCALE[pair.front()])*(.7 if pair.size()==1 else 1.0)

static func requirement(gun:String,stone:String)->String:
	if stone=="frost":return "至少 %d 米命中"%(1 if gun=="blade" else 4)
	return TRIGGER[stone]

static func detail(pair:Array)->String:
	if pair.is_empty():return ""
	var power:=factor(pair)
	match pair.back():
		"ember":return "2 米内溅射 ×2 · 各 %d%%"%roundi(32*power)
		"frost":return "延迟普通敌人出招 0.20 秒"
		"storm":return "3.6 米连锁 · %d%% → %d%%"%[roundi(45*power),roundi(27*power)]
		"vine":return "修复 2 耐久 · 间隔 1.35 秒"
		"echo":return "单体重击 · 沿用命中部位"
		"rift":return "向后贯穿 4 米 · %d%%"%roundi(75*power)
	return ""

static func bonus(pair:Array)->int:
	return 0 if pair.is_empty() else roundi(100*factor(pair)*float(BONUS[pair.back()]))
