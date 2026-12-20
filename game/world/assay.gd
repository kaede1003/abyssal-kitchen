extends RefCounted
## A sample is a property of a *carried* chunk. It cannot be purchased,
## inherited from a different planet or earned by detonating a shaft.
const Habitats=preload("res://game/world/habitats.gd")
const ROCK:=["stone","ore","crystal","chip","relic"]
const BANK:="assays"
const PENDING:="field_samples"
const LOW:=[5,24,52,90]
const TONES:=[Color("ffd482"),Color("80ebba"),Color("99dcff"),Color("e6a1ff")]
const REAGENT:=["","stone","ore","ore","spice","crystal","eel","spice","crystal","eel","crystal","chip","spice","chip","relic","crystal","chip"]


static func valid(world:Dictionary)->bool:
	var recorded:Variant=world.get("atlas",{}).get(BANK,{}) if world.get("atlas",{}) is Dictionary else null
	var pending:Variant=world.get(PENDING,{})
	for rows:Variant in [recorded,pending]:
		if not rows is Dictionary or rows.size()>16:return false
		for key in rows:
			if not key is String or str(int(key))!=key or int(key) not in range(1,17):return false
			var pair:Variant=rows[key]
			if not pair is Array or pair.size()!=2 or pair[0] not in ROCK or not pair[1] is int or pair[1]<5 or pair[1]>192:return false
	return true


static func tier(y:int)->int:
	return 3 if y>=90 else 2 if y>=52 else 1 if y>=24 else 0


static func district_sample(d,p:Vector2i,kind:String)->int:
	if kind not in ROCK or p.y<5 or d.cave.relief_seed==0:return 0
	var world:Dictionary=Game.s.world
	if not world.has("atlas") or absi(p.x-Game.s.site_x)<5:return 0
	var zone:=Habitats.zone_at(p.x,p.y,Game.cave_seed(),Game.s.climate)
	if world.atlas.get(BANK,{}).has(str(zone)) or world.get(PENDING,{}).has(str(zone)):return 0
	for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		if d.cave.tile(p.x+delta.x,p.y+delta.y)==kind:return zone
	return 0


static func collect(d,p:Vector2i,kind:String)->void:
	var zone:=district_sample(d,p,kind)
	if zone==0:return
	var w:Dictionary=Game.s.world
	if not w.has(PENDING):w[PENDING]={}
	w[PENDING][str(zone)]=[kind,p.y]
	var tint:Color=TONES[tier(p.y)]
	var at:Vector2=d.center_of(p)
	d.view.ring(at,tint,25.,.42)
	d.view.burst(at,tint,10,35)
	d.hud.float_text(at+Vector2.UP*21,L10n.t("矿样"),tint)


static func bank(game,dead:bool)->void:
	var w:Dictionary=game.s.world
	var pending:Dictionary=w.get(PENDING,{})
	w.erase(PENDING)
	if dead or pending.is_empty() or not w.has("atlas"):return
	if not w.atlas.has(BANK):w.atlas[BANK]={}
	var used:Dictionary={}
	for key in pending:
		var row:Array=pending[key]
		var item:String=row[0]
		if w.atlas[BANK].has(key) or game.count(item,true)<=used.get(item,0):continue
		used[item]=int(used.get(item,0))+1
		w.atlas[BANK][key]=row
		var bonus:String=REAGENT[int(key)]
		game.give(bonus)
		game.log_line("%s · %s +1"%[Habitats.NAMES[int(key)],game.item_name(bonus)])


# A local fabrication option undercuts importing the fittings. The
# original material remains required, including all boss and quest parts.
static func price(s:Dictionary,bill:Dictionary,rank:int)->Dictionary:
	if not s.world.get("continent",{}).has("relief") or not s.world.has("atlas") or bill.is_empty():return bill
	var out:=bill.duplicate()
	var metal:String=["stone","ore","crystal"][rank]
	var needs:=rank+1
	var deep:=false
	var samples:Dictionary=s.world.atlas.get(BANK,{})
	for row in samples.values():
		if row[1]>=LOW[rank]:deep=true
	if deep and samples.size()>=needs:
		out.credits=ceili(out.credits*.92)
	else:
		out.credits=ceili(out.credits*(1.1+.05*rank))
		out[metal]=int(out.get(metal,0))+1
	return out


static func paint(c,d,cam:Vector2,t:float)->void:
	if d.cave.relief_seed<=0 or d.major_combat():return
	var bins:={}
	# Only glint on the live, illuminated face. One star per visible cluster
	# group keeps the silhouette of a rich seam legible.
	for i in d.sight._live:
		var mat:String=d.cave._grid[i]
		if mat not in ROCK:continue
		var p:=Vector2i(i%d.cave.width-d.cave.half_width,i/d.cave.width)
		var zone:=district_sample(d,p,mat)
		if zone==0 or bins.has(zone):continue
		bins[zone]=true
		var a:Vector2=(d.center_of(p)-cam+Vector2(3,-5)).round()
		var pulse:=.5+.5*cos(4.*t+float(zone)) if Game.settings.motion else .7
		var tint:Color=TONES[tier(p.y)]
		var size:=2+roundi(pulse*2)
		c.draw_circle(a,6.,Color(tint,.07+.09*pulse))
		c.draw_rect(Rect2(a-Vector2(size,0),Vector2(1+size*2,1)),tint)
		c.draw_rect(Rect2(a-Vector2(0,size),Vector2(1,1+size*2)),tint)
		c.draw_rect(Rect2(a-Vector2(1,1),Vector2(3,3)),Color("fff8dc"))
