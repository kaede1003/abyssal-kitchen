extends RefCounted
## The drill holds one cross-section per 20 m stratum per planet.
## Samples in the head go through the refinery on live return.
const WIDTH:=20
const MAX_DEPTH:=460
const END:=MAX_DEPTH/WIDTH
const STRATA:=[0,0,0,1,1,2,2,3,4]
const RECENT:=[0,0,0,0,0,2,2,4,5]
const STONE:=["rock","dense","obsidian","stone","ore","crystal","chip","relic"]


static func enabled(s:Dictionary)->bool:
	return s.get("world",{}).get("atlas",{}).get("crosscut",false)


static func span(band:int)->int:
	return 15 if band>=8 else 12 if band>=5 else 9 if band>=2 else 6


static func missing(s:Dictionary,rank:int)->int:
	if rank<3 or rank>=STRATA.size() or not enabled(s):return -1
	var rows:Dictionary=s.world.atlas.get("cores",{})
	for key in rows:
		if int(key)>=RECENT[rank] and rows.size()>=STRATA[rank]:return -1
	for n in range(RECENT[rank],END+1):
		if not rows.has(str(n)):return n
	return -1


static func hint(s:Dictionary,rank:int)->String:
	var next:=missing(s,rank)
	if next<0:return ""
	return L10n.t("岩芯 · %d 米层，离井 %d 米横钻")%[Game.depth_meters(maxi(5,next*WIDTH)),span(next)]


static func valid(w:Dictionary)->bool:
	var a:Variant=w.get("atlas",{})
	if not a is Dictionary or not a.get("crosscut",false) is bool:return false
	if not a.get("gulf",false) is bool or (a.get("gulf",false) and not a.get("crosscut",false)):return false
	var seen:={}
	for table:Variant in [a.get("cores",{}),w.get("core_bag",{})]:
		if not table is Dictionary or table.size()>END+1:return false
		if not table.is_empty() and not a.get("crosscut",false):return false
		for key in table:
			if not key is String or str(int(key))!=key or int(key) not in range(END+1):return false
			if seen.has(key) or not table[key] is int or table[key]<5 or table[key]>MAX_DEPTH or table[key]/WIDTH!=int(key):return false
			seen[key]=true
	return true


static func drill(d,cell:Vector2i,kind:String,aim:Vector2)->void:
	if not enabled(Game.s) or absf(aim.x)<=absf(aim.y) or kind not in STONE:return
	var p:Vector2i=d.tile_at(d.actor)
	var band:=p.y/WIDTH
	if cell.x==p.x or p.y<5 or p.y>MAX_DEPTH or absi(p.x-Game.s.site_x)<span(band):return
	var w:Dictionary=Game.s.world
	var key:=str(band)
	if w.atlas.get("cores",{}).has(key) or w.get("core_bag",{}).has(key):return
	w.get_or_add("core_bag",{})[key]=p.y
	var at:Vector2=d.center_of(cell)
	d.view.ring(at,Color("83efcc"),29.,.46)
	d.hud.float_text(at+Vector2.UP*20,L10n.t("岩芯 · %d 米")%Game.depth_meters(p.y),Color("b0ffe6"))
	d.hint(L10n.t("岩芯入钻 · 返航提炼"),2.)


static func yield_for(band:int)->Dictionary:
	if band==0:return {"crystal":1}
	if band<7:return {"crystal":2,"ore":2 if band<3 else 3}
	return {"crystal":3,"chip":1}


static func bank(game,dead:bool)->void:
	var w:Dictionary=game.s.world
	var rows:Dictionary=w.get("core_bag",{})
	w.erase("core_bag")
	if dead or rows.is_empty() or not enabled(game.s):return
	var saved:Dictionary=w.atlas.get_or_add("cores",{})
	for key in rows:
		if saved.has(key):continue
		saved[key]=rows[key]
		var stock:=yield_for(int(key))
		# Store the neutral source in saves and recordings. The log is
		# translated when it is displayed, like other voyage messages.
		var line:="岩芯 · %d 米"%game.depth_meters(rows[key])
		for item in stock:
			game.give(item,stock[item])
			line+="  "+game.item_name(item)+" +"+str(stock[item])
		game.log_line(line)
