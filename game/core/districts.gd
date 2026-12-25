extends RefCounted
## The planet never changes identity when the ship moves on the surface.
## Each borefield has its own continuous cave, winches, guardian and caches.
## Archive only the other fields, so an active world can never contain itself.
const Route=preload("res://game/world/planet_routes.gd")
const Trail=preload("res://game/field/district_sites.gd")
const Research=preload("res://game/core/research.gd")
const TOTAL:=24
const MAX_BYTES:=12*1024*1024
const NAMES:=["着陆坡","灯盏峡","赤沙湾","鸣晶谷","苔冠丘","黑潮港","风铃涧","白镜原","鲸骨湾","红杉港","幻蕈洲","灰脊岭","蓝烟泽","旧星坞","花火脊","月轮坑","蓝钴角","石笛滩","薄暮沼","倒悬城","琥珀林","残阳谷","霜灯台","落星口"]
const THEMES:=[1,1,3,10,4,9,7,8,6,2,11,13,12,14,15,16,5,10,12,14,4,15,8,16]
const DEPTHS:=[26,58,92]
const SPECIALS:=["pearls","antitoxin","cinder"]
const SYMBOLS:=["遗迹机关","镜钳岩蟹","逐金鼹王","焚脉傀儡","月白蚌","毒沼琥珀","焰心果","古门守卫"]
const LETTERS:=[
	"从地心焰里传出一句求救。随后，群山一盏接一盏地亮起。",
	"你修好的是一段老航路。许多年前，矿工也在这片风里迷过路。",
	"那些停摆的升降机，曾把整座城的晚饭送进井底。",
	"采掘队的最后一班船没有失踪。他们留下了灯，给后来的人。",
	"十五道光交汇在天顶。跟着它们飞，就能穿过碎石带。",
	"群山重新闪耀。下一位迫降的旅客，终于能看见回家的方向。"]


static func start(state:Dictionary,required:bool,fresh:=true)->void:
	state.world.atlas={"v":1,"required":required,"hold":{},"done":{},"stars":{},"pages":{}}
	state.world.district=0
	state.world.theme=THEMES[0]
	if fresh:
		state.world.journey=true
		if state.world.get("continent",{}).has("relief"):
			state.world.atlas.crosscut=true
			state.world.atlas.gulf=true
		if required:state.world.atlas.star_fix=true
		if state.mode=="endless":state.world.law_seed=state.seed_id


static func tier(state:Dictionary)->int:
	return 3 if state.mode=="endless" else clampi(state.repaired,0,3)


static func unlocked(state:Dictionary)->int:
	return [0,7,15,23][tier(state)] if state.world.has("atlas") else 0


static func theme(state:Dictionary,index:int)->int:
	if index==0:return THEMES[0]
	var shift:=0 if state.world.get("atlas",{}).get("required",false) else posmod(hash(Vector2i(state.seed_id,211)),23)
	return THEMES[1+posmod(index-1+shift,23)]


static func seed_for(state:Dictionary,index:int)->int:
	if index==0:return state.seed_id
	# A coprime step yields distinct fields on the same planet.
	return 10000+posmod(int(state.seed_id)*8191+index*730837,99990000)


static func active_seed(state:Dictionary)->int:
	return seed_for(state,int(state.world.get("district",0)))


static func count(state:Dictionary)->int:
	var done:Dictionary=state.world.get("atlas",{}).get("done",{})
	return done.size()-int(done.has("0"))


static func needs_route(state:Dictionary)->bool:
	return state.mode=="story" and state.world.get("atlas",{}).get("required",false) and preload("res://game/core/journey.gd").missing(state)>=0


static func home_clear(state:Dictionary)->bool:
	if not state.world.get("district",0):return state.boss_dead
	return state.world.atlas.get("crash_guard",false)


static func _pack(world:Dictionary,state:Dictionary)->Dictionary:
	var field:=world.duplicate(false)
	field.erase("atlas")
	var raw:=JSON.stringify({"field":field,"boss":state.boss_dead,"guard":state.warden},"",false,true).to_utf8_buffer()
	if raw.size()>MAX_BYTES:return {}
	return {"size":raw.size(),"data":Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_ZSTD))}


static func _unpack(entry:Dictionary,storage)->Dictionary:
	var size:=int(entry.get("size",0))
	if size<=0 or size>MAX_BYTES:return {}
	var body:=Marshalls.base64_to_raw(entry.get("data","")).decompress(size,FileAccess.COMPRESSION_ZSTD)
	if body.size()!=size:return {}
	var parsed:Variant=JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary or not parsed.get("field") is Dictionary:return {}
	if not parsed.get("boss") is bool or not parsed.get("guard") is String:return {}
	var guard:String=parsed.guard
	if guard.length()!=4 or not guard.begins_with("B") or not guard.substr(1).is_valid_int():return {}
	var n:=int(guard.substr(1))
	if n<1 or n>16 or guard!="B%03d"%n:return {}
	var field:Dictionary=storage._as_ints(parsed.field)
	if not preload("res://game/core/journey.gd").valid_field(field) or field.has("atlas") or not field.get("continent") is Dictionary:return {}
	if not field.get("district") is int or not field.get("theme") is int:return {}
	if field.district<0 or field.district>=TOTAL or field.theme<1 or field.theme>16:return {}
	if field.continent.get("version")!=1 or not field.continent.get("story") is bool:return {}
	if not Route.valid_relief(field.continent):return {}
	if field.continent.has("routes") and (field.continent.routes!=Route.REVISION or field.continent.story):return {}
	return parsed


static func move(game,index:int)->bool:
	var s:Dictionary=game.s
	if s.phase!="base" or s.evening or not s.world.has("atlas"):return false
	var at:int=s.world.district
	if index==at or index<0 or index>unlocked(s):return false
	var atlas:Dictionary=s.world.atlas
	var sector:=str(index)
	var loaded:Dictionary
	if atlas.hold.has(sector):
		loaded=_unpack(atlas.hold[sector],game.storage)
		if loaded.is_empty() or loaded.field.get("district",-1)!=index:
			game.notice("矿区记录未能读取，已留在原地。")
			return false
	else:
		if index==0:return false
		var region:=theme(s,index)
		loaded={"field":{"continent":Route.chart(false),"district":index,"theme":region},
			"boss":false,"guard":"B%03d"%region}
		if s.world.continent.has("relief"):
			loaded.field.continent.relief=s.world.continent.relief
	var record:=_pack(s.world,s)
	if record.is_empty():return false
	snapshot(s)
	if at==0:atlas.crash_guard=s.boss_dead
	atlas.hold[str(at)]=record
	atlas.hold.erase(sector)
	if s.world.get("journey",false):
		loaded.field.journey=true
		if s.world.has("law_seed"):loaded.field.law_seed=s.world.law_seed
	s.world=loaded.field
	s.world.atlas=atlas
	s.warden=loaded.guard
	s.boss_dead=loaded.boss
	s.charted[s.warden]=true
	s.site_x=0
	s.debrief={}
	game._prepare_biomes()
	game.log_line(("主厨出发 · " if s.mode=="story" else "移泊 · ")+NAMES[index])
	game.save_game()
	return true


static func survey(state:Dictionary)->Dictionary:
	var world:Dictionary=state.world
	var trail:=Trail.report(world)
	var seats:Dictionary=world.get("soundings",{})
	var solved:bool=trail.cleared>0
	# A falling weight can open a door in an unrelated room. A normal
	# reliquary must be looted and opened in the very same chamber.
	if not solved:
		for room:Dictionary in world.get("sites",{}).get("progress",{}).values():
			if room.get("open",false) and room.get("looted",false):
				solved=true
				break
	var proof:=[solved]
	for rank in DEPTHS:proof.append(world.get("elites",{}).has(str(rank)))
	for id in SPECIALS:proof.append(world.get("salvage",{}).has(id))
	proof.append(state.boss_dead)
	var n:=proof.count(true)
	var food:Dictionary=world.get("tavern",{})
	var strong:=0
	for depth in seats.values():
		if depth>=40:strong+=1
	var lit:bool=seats.size()>=4 and n>=3 and not food.is_empty()
	var middle:bool=lit and strong>=5 and n>=6 and trail.looted>=4 and food.size()>=2
	var full:bool=middle and strong>=9 and n==8 and trail.looted>=12 and (trail.complete or world.get("district",0)==0) and food.size()>=3
	return {"proof":proof,"n":n,"seats":seats,"food":food,"deep":strong,"trail":trail,
		"tier":3 if full else 2 if middle else 1 if lit else 0}


static func snapshot(state:Dictionary,scan:Dictionary={})->void:
	var w:Dictionary=state.world
	if not w.has("atlas"):return
	if scan.is_empty():scan=survey(state)
	w.atlas.pages[str(w.district)]={"wells":scan.seats.size(),"n":scan.n,"food":scan.food.size(),"deep":scan.deep,"opened":scan.trail.looted,"lost":w.get("lost",[]).size()}


static func landed(s:Dictionary,dead:bool,depth:int)->void:
	var w:Dictionary=s.world
	if not w.has("atlas"):return
	if not dead:
		if depth>=14:
			if not w.has("soundings"):w.soundings={}
			var shaft:=str(s.site_x)
			w.soundings[shaft]=maxi(depth,w.soundings.get(shaft,0))
		for id in SPECIALS:
			if w.get("deep_harvest",{}).get(id,-1)!=s.day or s.bag.get(id,0)<1:continue
			if not w.has("salvage"):w.salvage={}
			w.salvage[id]=s.day
	snapshot(s)


## Compute the same cumulative district ledger for a receipt and a real
## close. Previously delivered dishes persist even on a pantry-only night.
static func supper_preview(s:Dictionary,r:Dictionary,local_haul:bool)->Dictionary:
	var w:Dictionary=s.world
	if not w.has("atlas"):return {}
	var food:Dictionary=w.get("tavern",{}).duplicate()
	var fresh:bool=local_haul and r.get("local_meals",0)>0
	if fresh:
		for dish in r.get("local_dishes",{}):food[dish]=s.day
		if food.is_empty():food["fresh"]=s.day
	var field:=w.duplicate(false)
	field.tavern=food
	var scan:=survey({"world":field,"boss_dead":s.boss_dead})
	var key:=str(w.district)
	var old:=int(w.atlas.stars.get(key,0))
	var rewards:={}
	if old<2 and scan.tier>=2:rewards["crystal"]=2
	if old<3 and scan.tier>=3:
		rewards["carapace"]=1
		if int(s.get("stats",{}).get("deepest",0))>=140:rewards["chip"]=1
	return {"scan":scan,"fresh":fresh,"key":key,"previous":old,"upgraded":scan.tier>old,"rewards":rewards}


static func supper(game,r:Dictionary)->void:
	var s:Dictionary=game.s
	var w:Dictionary=s.world
	if not w.has("atlas"):return
	var preview:=supper_preview(s,r,game.local_haul())
	var scan:Dictionary=preview.scan
	if preview.fresh:w.tavern=scan.food
	preload("res://game/core/shore_suppers.gd").deliver(game,r)
	var key:String=preview.key
	var atlas:Dictionary=w.atlas
	snapshot(s,scan)
	if not preview.upgraded:return
	atlas.stars[key]=scan.tier
	if preview.previous==0:
		atlas.done[key]=s.day
		Research.record(s)
		if w.district>0 and count(s) in [1,4,8,12,15,23]:
			game.log_line(LETTERS[[1,4,8,12,15,23].find(count(s))])
	var message:String=NAMES[w.district]+" · "+["","信标点亮","工坊重启","全境修复"][scan.tier]
	for id in preview.rewards:
		game.give(id,preview.rewards[id])
		message+=" · %s ×%d"%[game.item_name(id),preview.rewards[id]]
	game.log_line(message)
	game.notice(message)
