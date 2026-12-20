extends Node
## Resource replay, NOT a pilot or boss clear. Observed counts are from the
## seed 42, level 3, no-module pulse clear in reef_endurance (trial C).
## Only contact times, failed moves and the pilot's supply choices are
## synthesized. The cabin, support, damage, weapon and magazine code is live.
const Dive=preload("res://game/world/expedition.gd")
const Arsenal=preload("res://game/world/arsenal.gd")
const Feed=Arsenal.Magazines
const Moves=preload("res://game/world/reef_king_patterns.gd")
const Support=preload("res://game/core/life_support.gd")
const DT:=1./60.
const FRAMES:=64011 # 1066.85 s from first combat frame
const ENTRY:=430 # 7.16667 s from dock until first combat frame
const SIEGE:=3990 # first exposed siege pattern at 73.67 s from dock
const SHOTS:=4216
const CONTACTS:=3928
const PIVOTS:=283
const MED:=2
const AIR:=1
const SHOT:=1
const HIT:=2
const DODGE:=4
# Cumulative hits at real 30 s checkpoints from dock, then the finish.
const SERIES:=[75,161,236,344,450,544,664,766,871,990,1109,1223,1341,1461,1566,1686,1792,1912,2019,2124,2243,2361,2469,2579,2698,2816,2936,3043,3163,3276,3384,3500,3610,3728,3838,3928]
var timeline:=PackedByteArray()
var checks:=0
var errors:=0
var output:=""


# No draw calls or floating labels are needed on a resource bench.
class Quiet:
	func ring(_at,_color,_size,_time):pass
	func float_text(_at,_text,_color):pass
	func burst(_at,_color,_count,_speed):pass
	func quake(_amount):pass


func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(label)


func _clock()->void:
	timeline.resize(FRAMES)
	timeline.fill(0)
	var period:=ceili(Arsenal.BASE.pulse.cooldown/DT)
	var holes:=ceili(float(FRAMES)/period)-CONTACTS
	var seen:=0
	var slot:=0
	var shots:=0
	var hits:=0
	for j in SERIES.size():
		var edge:=mini(FRAMES,(j+1)*1800-ENTRY)
		var next:=ceili(float(edge)/period)
		var n:=next-slot
		var need:int=SERIES[j]-hits
		check(n>=need,"Enough physical pulse slots at checkpoint %d"%j)
		for index in n:
			var tick:=(slot+index)*period
			if (index+1)*need/n>index*need/n:
				timeline[tick]=SHOT|HIT
				hits+=1
				shots+=1
			else:
				if (seen+1)*(SHOTS-CONTACTS)/holes>seen*(SHOTS-CONTACTS)/holes:
					timeline[tick]=SHOT
					shots+=1
				seen+=1
		slot=next
	check(hits==CONTACTS and shots==SHOTS,"Match the recorded 3928 hits and 4216 trigger pulls")
	# The observed final hit goes straight into the outro and contributes
	# only one frame of recoil, just as in reef_endurance.
	var last:=(slot-1)*period
	check(timeline[last]&HIT!=0,"Last trigger breaks the shell")
	timeline[last]=0
	timeline[FRAMES-1]=SHOT|HIT
	# Seven early evasions and 276 siege turns. The log has no exact dodge
	# time stamps. Space them uniformly within their respective phases.
	for i in PIVOTS:
		var tick:=roundi((i+.5)*SIEGE/7.) if i<7 else SIEGE+roundi((i-7+.5)*(FRAMES-SIEGE)/276.)
		timeline[tick]|=DODGE


func _rig(slot:int,gun:="pulse"):
	Game.s.gear.oxygen=4
	Game.s.gear.armor=4
	Game.s.repaired=1
	Arsenal.fit(Game.s,gun,["ward"],3)
	Game.s.gear.ward=4
	Game.s.consumables={"med":MED,"air":AIR,"bomb":0}
	Game.s.magazines=Feed.fresh()
	Game.s.erase("support")
	if slot>=0:
		Game.s.support={"slot":slot}
		Game.s.support[str(slot)]=2
	var d=Dive.new()
	d.hud=Quiet.new()
	d.view=Quiet.new()
	d.fauna.boss_active=true # select the actual major-combat hurt path
	d.depth=153
	d.cave.continental=true
	d.intake="water"
	d.submerged=true
	d.exposure="water"
	d.hp_max=Game.attr("hp")
	d.air_max=Game.attr("oxygen")
	d.hp=145.
	d.oxygen=187.179756416668
	d.support.setup(Game.s,{})
	var weapon:Dictionary=d.weapon_stats()
	check(d.major_combat() and d.hp_max==210 and d.air_max==345 and d.water_rate()==2.,"Same 153 m water bench")
	check(weapon.level==3 and is_equal_approx(weapon.guard,.32),"Rank III weapon plus rank IV buffer")
	return d


func _pilot(d)->void:
	# A human checks resources twice a second. Wait for the hot meal to
	# trigger before using a kit, and do not spend a kit at full health.
	var bag:Dictionary=Game.s.consumables
	if d.hp<=d.hp_max*.45 and bag.med>0 and d.repair_wait<=0.:
		d.use_supply("med")
	elif d.oxygen<=d.air_max*.23 and bag.air>0:
		d.use_supply("air")


func _trial(slot:int,gap:int,aim:int,form:String)->Dictionary:
	var d=_rig(slot)
	var gun:Dictionary=d.weapon_stats()
	var name:String=Support.NAMES[slot] if slot>=0 else "未装"
	var air:float=d.oxygen
	var hp:float=d.hp
	var attempts:=0
	var contacts:=0
	var landed:=0
	var evades:=0
	var faults:=0
	var lost:=0
	var blocked:=false
	var deadline:=gap*60
	var productive:=0.
	var recoil:=0.
	var ten_hit:=-1.
	var low_hp:=hp
	var low_air:=air
	var best_hp:=0.
	var best_air:=0.
	var med_at_10:=-1
	var air_at_10:=-1
	var output_at_10:=0.
	var raw:int=Moves.MOVES[form][3]
	for tick in FRAMES:
		d.elapsed+=DT
		d._tick_timers(DT)
		var event:=timeline[tick]
		# One complete missed opening after an error. No shots, hits, or
		# heat while the shell is closed. Stagger the next milestone by
		# its original clock, not by this mistake's timing.
		if event&DODGE:
			blocked=gap>0 and tick>=deadline
			if blocked:
				faults+=1
				deadline+=gap*60
				d.hurt(raw,d.actor,form)
				if d.hp<=0.:
					low_hp=0.
					break
			else:
				d.support.dodge(d,true,2. if tick<SIEGE else 3.)
				evades+=1
		if event&SHOT:
			if blocked:lost+=1
			elif d.strike_cooldown<=0. and d._discharge():
				attempts+=1
				d.strike_cooldown=gun.cooldown
				if event&HIT:
					contacts+=1
					if contacts*aim/100>(contacts-1)*aim/100:
						landed+=1
						d.support.hit(d,gun.cooldown)
						recoil=gun.cooldown
		productive+=minf(recoil,DT)
		recoil=maxf(0.,recoil-DT)
		if ten_hit<0 and productive+.00001>=600.:ten_hit=d.elapsed
		d._breathe(DT)
		low_hp=minf(low_hp,d.hp)
		low_air=minf(low_air,d.oxygen)
		if d.hp<=0.:break
		d.support.tick(d,DT,true)
		if tick%30==29:_pilot(d)
		if tick==35999:
			best_hp=d.hp
			best_air=d.oxygen
			med_at_10=Game.s.consumables.med
			air_at_10=Game.s.consumables.air
			output_at_10=productive
	var alive:bool=d.hp>0 and d.elapsed+.00001>=FRAMES*DT
	var row:={"slot":slot,"name":name,"mistake_s":gap,"retain_pct":aim,"form":form,"force":raw,
		"survived":alive,"wall_s":snappedf(d.elapsed,.01),"output_s":snappedf(productive,.01),
		"at_600_output_s":snappedf(ten_hit,.01),"shots":attempts,"hits":landed,"dodged":evades,
		"missed_turns":faults,"shots_skipped":lost,"low_hp":snappedf(low_hp,.01),
		"low_air":snappedf(low_air,.01),"hp":snappedf(d.hp,.01),"air":snappedf(d.oxygen,.01),
		"med_left":Game.s.consumables.med,"air_left":Game.s.consumables.air,"meal_left":d.support.state.charges,
		"at_10min":{"hp":snappedf(best_hp,.01),"air":snappedf(best_air,.01),"med_left":med_at_10,
			"air_left":air_at_10,"output_s":snappedf(output_at_10,.01)},"cause":d.death_cause}
	print("BENCH ",name," ",form," gap=",gap," aim=",aim," wall=",row.wall_s," output=",row.output_s," low=",row.low_hp,"/",row.low_air," end=",row.hp,"/",row.air," med/air/meal=",row.med_left,"/",row.air_left,"/",row.meal_left)
	if gap==0:
		check(alive and attempts==SHOTS and landed==CONTACTS and evades==PIVOTS,"Seed 42 event totals")
		check(absf(productive-942.4967)<.001,"Same clipped output clock as reef_endurance")
	if gap==70 and form=="stone" and aim==100:
		check((not alive and ten_hit<0) if slot==-1 else (alive and ten_hit>0),"Independent kit endurance under regular mistakes")
	if form=="crush":check(not alive and faults==1,"No support circumvents the lethal hammer")
	check(landed<=attempts and d.hp<=d.hp_max and d.oxygen<=d.air_max,"Bounded resources")
	d.free()
	return row


func _magazine(slot:int,weapon:String,aim:int)->Dictionary:
	var d=_rig(slot,weapon)
	var gun:Dictionary=d.weapon_stats()
	var mag:Dictionary=Game.s.magazines[weapon]
	Feed.grant(Game.s,weapon,Feed.FEEDS[weapon].limit)
	var start:int=mag.loaded+mag.reserve
	var fired:=0
	var hits:=0
	var load_count:=0
	var effective:=0.
	# Pure-fire dry range. No dodge or kills, no loot, and the chamber
	# and reserve are both full. Include reload delays and natural caps.
	for i in FRAMES:
		d.elapsed+=DT
		d._tick_timers(DT)
		d.support.tick(d,DT,true)
		if d.strike_cooldown>0. or mag.wait>0.:continue
		if not d._discharge():break
		d.strike_cooldown=gun.cooldown
		fired+=1
		if fired*aim/100>(fired-1)*aim/100:
			hits+=1
			effective+=gun.cooldown
			d.support.hit(d,gun.cooldown)
		if mag.wait>0.:load_count+=1
	var dry:bool=mag.loaded+mag.reserve==0
	check(Feed.valid(Game.s.magazines) and (slot==0 or fired==start),"Valid live magazine and conservation")
	var row:={"slot":slot,"id":weapon,"aim_pct":aim,"initial":start,"dry":dry,"elapsed":snappedf(d.elapsed,.01),
		"reloads":load_count,"hits":hits,"shots":fired,"left":mag.loaded+mag.reserve,"output_s":snappedf(effective,.01)}
	print("FEED ",JSON.stringify(row))
	d.free()
	return row


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.new_game("story",42)
	var quick:bool="--quick" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):output=arg.trim_prefix("--out=")
	_clock()
	var trials:=[]
	var mags:=[]
	for point in [[0,100],[165,100],[90,100],[70,100],[55,100],[40,100],[30,100],[70,76],[70,54],[70,100,"crush"]]:
		if quick and point not in [[0,100],[70,100]]:continue
		for slot in [-1,0,1,2]:
			trials.append(_trial(slot,point[0],point[1],point[2] if point.size()>2 else "stone"))
	if not quick:
		for weapon in Feed.ORDERS:
			for aim in [100,75,50]:
				for slot in [-1,0]:mags.append(_magazine(slot,weapon,aim))
	var report:={"trials":trials,"magazines":mags,"assumptions":{"frames":FRAMES,"fps":60,
		"entry":[145,187.179756416668],"maxima":[210,345],"depth":153,"submerged":true,
		"weapon":"pulse III","module":"ward IV","med":MED,"air":AIR,"seed":42,"source":"reef_endurance trial C",
		"shots":SHOTS,"hits":CONTACTS,"turns":PIVOTS,"pin_s":SIEGE*DT,"hit_bins":SERIES,
		"timing":"Uniform contacts per recorded 30 s bin. 7 early evades, 276 siege evades uniform by phase. First evade after each deadline takes damage and skips fire until next evade.",
		"pilot":"Check supplies every 0.5 s. Repair below 45% HP, air below 23%, no refills.",
		"output":"Active cooldown after a hit, clipped to the combat clock. A survival test, not a kill. Dry range starts at full ammo; no loot or movement."}}
	if not output.is_empty():
		var file:=FileAccess.open(output,FileAccess.WRITE)
		check(file!=null,"Open JSON report")
		if file:file.store_string(JSON.stringify(report,"  "))
	await Sound.shutdown()
	print("SUPPORT TRIALS · ",checks," checks | ",errors," failed")
	get_tree().quit(1 if errors else 0)
