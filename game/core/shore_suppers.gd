extends RefCounted
## A family in each district writes back four times. Each course pairs
## a different stratum with a fresh dinner. Depth ranks are local: room
## numbers alone do not predict depth on procedural planets.
const COUNTS:=[1,2,4,6]
const COURSES:=[["soup","grill"],["skewer","soup","grill"],["rice","skewer"],["feast","rice"]]
const REWARDS:=[["yeast",1],["chip",2],["yeast",3],["relic",2]]
const BANDS:=["浅井","中层","深井","地心"]
const TALES=preload("res://game/core/shore_letters.gd")

static func chapter(w:Dictionary)->int:
	return w.get("atlas",{}).get("letters",{}).get(str(w.get("district",0)),0)


static func course(s:Dictionary,j:int)->String:
	# The first stop teaches cooking with the mushrooms from the east hearth.
	if j==0 and s.world.district==1:return "soup"
	var deck:Array=COURSES[j]
	var i:=posmod(hash(Vector3i(s.seed_id,s.world.district,251+j)),deck.size())
	if j==1 and deck[i]==course(s,0):return "skewer"
	if j>=2 and deck[i]==course(s,j-1):return "rice" if j==2 else "feast"
	return deck[i]


static func _order(a:Array,b:Array)->bool:
	var da:=int(a[2])+(3 if a[0]==1 else 6)
	var db:=int(b[2])+(3 if b[0]==1 else 6)
	return da<db if da!=db else a[0]<b[0]


static func request(s:Dictionary)->Dictionary:
	var w:Dictionary=s.world
	var j:=chapter(w)
	if j>=4:return {}
	var offer:={"stage":j,"dish":course(s,j),"n":0,"left":COUNTS[j],"targets":[]}
	var plan:Array=w.get("sites",{}).get("layout",[]).duplicate()
	if plan.size()!=32:return offer
	plan.sort_custom(_order)
	var bank:int=w.atlas.get("kitchen",{}).get("stamps",{}).get(str(w.district),0)
	for i in range(j*8,j*8+8):
		var mark:Array=plan[i]
		var id:=int(mark[0])
		if bank&(1<<(id-1)):
			offer.n+=1
		else:
			# Point to the entrance. The player still has to solve the room.
			offer.targets.append(Vector2i(mark[1],int(mark[2])+(3 if id==1 else 6)))
	offer.left=maxi(0,COUNTS[j]-offer.n)
	return offer


static func deliver(game,r:Dictionary)->bool:
	var s:Dictionary=game.s
	var w:Dictionary=s.world
	if not w.has("atlas") or not w.atlas.has("kitchen") or not game.local_haul():return false
	var order:=request(s)
	if order.is_empty() or order.left>0 or r.get("local_dishes",{}).get(order.dish,0)<1:return false
	var j:int=order.stage
	var key:=str(w.district)
	w.atlas.get_or_add("letters",{})[key]=j+1
	var gift:Array=REWARDS[j]
	game.give(gift[0],gift[1])
	var story:Array=TALES.LETTERS[w.district]
	game.log_line(story[1]+"来信 · "+story[3+j])
	game.notice(story[0]+"  ·  "+game.item_name(gift[0])+" ×"+str(gift[1]))
	return true


static func fresh_for(dish:String)->bool:
	if not Game.local_haul():return false
	var recipes:Dictionary=Game.recipes()
	if not recipes.has(dish):return false
	var extra:Dictionary=preload("res://game/food/shift.gd").specialty(dish)
	if not extra.is_empty() and Game.local_food_count(extra.item)>0:return true
	for item in recipes[dish].cost:
		if Game.local_food_count(item)>0:return true
	return false


static func nourish(d,w:Dictionary)->bool:
	if chapter(w)<4:return false
	d.hp=minf(d.hp_max,d.hp+6.0)
	d.oxygen=minf(d.air_max,d.oxygen+24.0)
	return true
