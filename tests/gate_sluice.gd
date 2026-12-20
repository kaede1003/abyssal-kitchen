extends SceneTree
## Pure XY solver. A vertical excavation is intentionally opened faster
## than a pilot can drill. Optional --legacy=/... replays unmodified M13
## surface or dive snapshots against the newly installed grates.
const Cave=preload("res://game/world/caverns.gd")
const Routes=preload("res://game/world/planet_routes.gd")
const SEEDS:=[12,24,51,1,4,13,19,2,31,6,7,16,17,42,9,21]
const DT:=1./60.
const FULL:=Cave.Strata.FULL
var failures:=0
var checks:=0
var fingerprints:={}
var legacy:=""


func check(ok:bool,why:String)->void:
	checks+=1
	if ok:return
	failures+=1
	if failures<20:push_error(why)


func _world(id:int)->Dictionary:
	var data:={"continent":Routes.chart(id==14),"district":0,"theme":1,"journey":true}
	if id!=14:data.law_seed=SEEDS[id-1]
	return data


func _mine(id:int,state:Dictionary):
	var cave:=Cave.new()
	var key:int=SEEDS[id-1]
	cave.setup(key,key%3,1,state,"B%03d"%id)
	return cave


func _basin(c)->Array:
	var volumes:=[0,0,0,0]
	for y in range(c.ceiling+1,c.vault.y+1):
		for x in range(c.gate.x-8,c.gate.x+9):
			var mat:String=c.tile(x,y)
			if c.solid(x,y):volumes[3]+=1
			elif mat!="air":
				volumes[Cave.Strata.FLUID.find(mat)]+=roundi(c.fluid_level(x,y)*FULL)
	return volumes


func _mass(c)->int:
	var total:=0
	for n in c.physics.liquid.values():total+=int(n)
	for n in c.sluice.discharged:total+=int(n)
	var reacted:Dictionary=c.physics.reaction.measures
	return total+int(reacted.cooled)+int(reacted.boiled)+int(reacted.toxic_vapour)


func _advance(c,n:int)->void:
	for i in n:c.step(DT)


func _save_and_resume(c,id:int):
	c.sync_save()
	var data:Dictionary=JSON.parse_string(JSON.stringify(c._world,"",false,true))
	var other=_mine(id,data)
	check(_mass(c)==_mass(other),"Preserve liquid and all earlier discharge")
	check(_basin(c)==_basin(other),"Restore basin on "+str(id))
	check(c._grid==other._grid,"Restore terrain on "+str(id))
	_advance(c,15)
	_advance(other,15)
	check(c.physics.liquid==other.physics.liquid,"Continue same flow on "+str(id))
	check(c.sluice.discharged==other.sluice.discharged,"Continue same discharge on "+str(id))
	return other


func _fresh(id:int)->void:
	var c=_mine(id,_world(id))
	var original:=_basin(c)
	var total:=_mass(c)
	var profile:=""
	for dy in range(1,9):
		for dx in range(-8,9):
			var x:int=c.gate.x+dx
			var y:int=c.ceiling+dy
			var rock:bool=c.solid(x,y)
			profile+=c.tile(x,y).left(1)
			if absi(dx)<=2 or (absi(dx)==3 and dy==6) or (absi(dx)==4 and dy==7):
				check(not rock,"Pilot, reflectors and core must fit")
			elif id==15 and dx==5 and dy==8:
				check(not c.can_break_support(x,y) and c.hardness(x,y)>0.,"Glass sill resists the attack but not the pilot")
			elif rock:check(c.can_break_support(x,y),"Ordinary breakable cover")
	check(not fingerprints.has(profile),"Distinct geography "+str(id))
	fingerprints[profile]=id
	check(original[3]>0 if id!=14 else original[3]==0,"Open turn for worm, shelves elsewhere")
	check(c.sluice.id==id and not c.sluice.old_room,"New room")
	for y in range(c.ceiling+1):
		if c.solid(c.gate.x,y):c.dig(c.gate.x,y)
	c.lift_pillars()
	_advance(c,210)
	var half:=_basin(c)
	c=_save_and_resume(c,id)
	_advance(c,525)
	check(total==_mass(c),"Conserve units in source, liquid, conversion and back aquifer on "+str(id))
	var after:=_basin(c)
	check(original.slice(0,3)==after.slice(0,3),"No external flood in "+str(id))
	if id in [6,9,12,15]:
		var key:=2 if id==15 else (1 if id==12 else 0)
		check(after[key]>0,"Native pools remain")
		if id==15:
			for side in [-5,5]:
				for y in [c.vault.y-1,c.vault.y]:
					if c.can_break_support(c.gate.x+side,y):c.dig(c.gate.x+side,y)
			_advance(c,600)
			var reserve:int=_basin(c)[2]
			check(reserve>=3*FULL and reserve<4*FULL,"Smelter leaves the lower east reserve")
			for dx in [6,7,8]:
				check(c.fluid_level(c.gate.x+dx,c.vault.y)==1.,"Stable molten base")
			c.dig(c.gate.x+5,c.vault.y)
			_advance(c,600)
			var open:int=_basin(c)[2]
			check(open<FULL,"Drilling the sill drains the remaining east reservoir")
			check(c.sluice.discharged[2]>0,"Real magma passing through scuppers")
			check(total==_mass(c),"Magma conserved")
			print("KILN RESERVE ",reserve," after drill ",open)
	print("GATE SOIL B%03d"%id," seed ",SEEDS[id-1]," before ",original," mid ",half," after ",after," out ",c.sluice.discharged)


func _historic(id:int)->void:
	var file:=legacy.path_join("B%03d"%id).path_join("last.sav")
	var content:=FileAccess.open(file,FileAccess.READ)
	check(content!=null,"Read "+file)
	if not content:return
	var stamp:=content.get_line()
	var body:=content.get_buffer(content.get_length()-content.get_position()).get_string_from_utf8()
	if stamp!=body.sha256_text():
		check(false,"Unexpected save checksum "+file)
		return
	var data:Dictionary=JSON.parse_string(body)
	var state:Dictionary=data.world
	var original:Array=state.strata.pools
	var c=Cave.new()
	c.setup(int(data.seed_id),int(data.biome),int(data.day),state,data.warden)
	var initial:=_basin(c)
	check(c.sluice.old_room,"Do not inject new walls through an old save")
	var before:=[0,0,0]
	for entry in original:
		var i:=int(entry[0])
		if absi(i%c.width-c.half_width-c.gate.x)<=8 and i/c.width in range(c.ceiling+1,c.ceiling+9):
			before[int(entry[1])]+=int(entry[2])
	check(before==initial.slice(0,3),"Do not silently remove water at load")
	var mass:=_mass(c)
	_advance(c,600)
	var after:=_basin(c)
	check(after[1]<=FULL and after[1]<=initial[1],"Older toxic lake drains")
	check(_mass(c)==mass,"Retrofit conserves liquid totals")
	print("GATE M13 ",data.warden," old ",initial," drained ",after," out ",c.sluice.discharged)


func _unopened()->void:
	# Older untouched vaults have a world-wide finite liquid snapshot, but
	# no opening and no chamber tiles in it. Backfill only the new pool.
	var c=_mine(9,_world(9))
	var original:=_basin(c)
	var data:Dictionary=c._world.duplicate(true)
	data.erase("sluice")
	var retained:=[]
	for entry in data.strata.pools:
		var i:=int(entry[0])
		if absi(i%c.width-c.half_width-c.gate.x)>8 or i/c.width not in range(c.ceiling+1,c.ceiling+9):
			retained.append(entry)
	data.strata.pools=retained
	var upgraded=_mine(9,data)
	check(not upgraded.sluice.old_room and _basin(upgraded)==original,"Install unopened chamber exactly once")
	_save_and_resume(upgraded,9)


func _initialize()->void:
	var single:=0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--id="):single=int(arg.trim_prefix("--id="))
		if arg.begins_with("--legacy="):legacy=arg.trim_prefix("--legacy=")
	for id in range(1,17):
		if single>0 and id!=single:continue
		if legacy.is_empty():_fresh(id)
		else:_historic(id)
	if not single and not legacy.is_empty():_unopened()
	print("SLUICES · ",checks," checks | ",failures," failed")
	quit(int(failures>0))
