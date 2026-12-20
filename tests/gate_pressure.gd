extends Node
## A conservative damage envelope, plus old-slot and motion regressions.
## Every legal firing mode, rank, gear speed, and ordered gem socket pair
## is tested as if every pellet lands and every conditional bonus fires.
## This is NOT a playthrough clock. See gate_endurance for the real pilot.
const E=preload("res://game/world/gate_endurance.gd")
const A=preload("res://game/world/arsenal.gd")
const C=preload("res://game/art/wyrm_chain.gd")
const DT:=1./60
var checks:=0
var failures:=0


class Probe extends RefCounted:
	var cave:={"continental":true}
	var combat_tuning:={}
	var recovering:=false
	var actor:=Vector2.ZERO
	var hp:=110.
	var hp_max:=170.
	var oxygen:=40.
	var air_max:=230.
	var fauna:={"gate_drive":false}
	var support:=preload("res://game/core/life_support.gd").new()
	var view:Probe:
		get:return self
	var hud:Probe:
		get:return self
	var warnings:=0

	func float_text(_p,_label,_hue)->void:warnings+=1
	func ring(_p,_tone,_r,_dt)->void:pass
	func burst(_p,_tone,_n,_speed)->void:pass
	func quake(_strength)->void:pass
	func corrosion(amount:int,_reason:String)->void:hp=maxf(0.,hp-amount)


func check(success:bool,why:String)->void:
	checks+=1
	if not success:
		failures+=1
		push_error(why)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.s=Game._initial("story",42)
	_envelope()
	_migrate()
	_motion()
	await Sound.shutdown()
	print("GATE PRESSURE · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func _envelope()->void:
	var options:=[[]]
	for first in A.Gems.IDS:
		options.append([first])
		for second in A.Gems.IDS:
			if first!=second:options.append([first,second])
	var fastest:=INF
	var best:={}
	var count:=0
	for name in A.WEAPONS:
		var state:={"gear":{}}
		for rank in range(1,5):
			for speed in range(5):
				var parts:=["overdrive"] if speed else []
				check(A.fit(state,name,parts,rank),"Configure weapon")
				state.gear.overdrive=speed
				for alt in (2 if A.MODES.has(name) else 1):
					for pair in options:
						A.Gems.fixture(state,name,pair)
						var gun:=A.profile(state,name,{},alt!=0)
						check(gun.gems==pair,"Use mounted pair in order")
						var period:float=gun.cooldown
						var power:int=gun.power*(gun.count if name=="scatter" else 1)
						# 25% extra for a perfect alternating shot, and a
						# generous 40% parry bonus even on regular swings.
						var peak:=roundi(power*1.25)
						if not gun.ranged:peak=roundi(peak*1.40)
						var raw:=peak*(3 if gun.ranged else 2)
						var dealt:=E.pressure(raw,period,true)
						if not pair.is_empty():
							var extra:=maxi(1,roundi(peak*A.Gems.factor(pair)*A.Gems.BONUS[pair.back()]))
							dealt+=E.pressure(extra,period,false)
						var seconds:=E.BASE*period/dealt
						check(seconds>=600.,"Fastest theoretical loadout must still take ten minutes")
						if seconds<fastest:
							fastest=seconds
							best={"gun":name,"power":power,"level":rank,"gear":speed,"alt":alt,"gems":pair,"rate":dealt/period}
						if rank>=3 and pair.is_empty() and speed in [0,4]:
							var normal:=E.pressure(power,period,true)
							print("WARD RATE ",name," ",rank," ",speed," ",alt," base ",power," interval ",period," actual ",normal," steady DPS ",snappedf(normal/period,.01))
						count+=1
	print("WARD ENVELOPE ",count," peak ",JSON.stringify(best)," fastest ",snappedf(fastest,.01))
	check(E.temper({"gate_pool":E.BASE},44,false,false,0.)==44,"A bomb is not a gem trigger")
	check(E.temper({"gate_pool":E.BASE},300,false,true,0.)<=72,"Cap only oversized terrain impact")
	check(E.temper({},300,false,true,0.)==300,"No change on old maps")


func _migrate()->void:
	var d:=Probe.new()
	var m:={"total":645,"hp":645,"wake":true}
	C.setup(m)
	m.plates[1]=0
	m.plates[3]=17
	m.hp=m.skull_hp
	for n in m.plates:m.hp+=n
	var prior:=m.duplicate(true)
	Game.s.world={"guardian_body":C.world_state(m),"guardian_hp":m.hp}
	E.install(d,m,true)
	var wanted:=roundi(17.*m.plate_hp/prior.plate_hp)
	check(m.total==E.BASE and m.plates[1]==0 and m.plates[3]==wanted,"Scale surviving armour in place")
	check(m.hp==m.total-2*m.plate_hp+wanted,"Reconcile plate sum")
	check(Game.s.world.guardian_hp==m.hp and Game.s.world.guardian_body.plates==m.plates,"Mirror old save in world ledger")
	var fresh:={"total":645,"hp":m.hp}
	C.setup(fresh,Game.s.world.guardian_body)
	E.install(d,fresh,false)
	check(fresh.hp==m.hp and fresh.total==m.total and fresh.plates==m.plates,"Death or bail-out cannot regenerate armour")
	m.press_age=3.14
	m.press_echo=1.12
	m.press_x=-375.25
	var back:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(m,"",false,true)))
	E.install(d,back,true)
	check(back.hp==m.hp and back.plates==m.plates and back.skull_hp==m.skull_hp,"No second migration on load")
	check(is_equal_approx(back.press_age,3.14) and is_equal_approx(back.press_echo,1.12) and back.press_x==m.press_x,"Keep warning across save")
	Game.s.world={"guardian_hp":165}
	var regional:={"total":660,"hp":165,"ward":2}
	E.install(d,regional,false)
	check(absi(4*regional.hp-regional.total)<=2 and regional.ward==2,"Old regional guard remains one-quarter alive")
	var visit:={"total":999,"hp":regional.hp}
	E.install(d,visit,false)
	check(visit.total==regional.total and visit.hp==regional.hp,"Departure and return preserve the exact original pool")
	var legacy:=prior.duplicate(true)
	d.cave.continental=false
	E.install(d,legacy,true)
	check(legacy==prior,"Old single basin is untouched")
	d.cave.continental=true
	d.combat_tuning={"power":10}
	E.install(d,legacy,true)
	check(legacy==prior,"Battle lab is untouched")


func _motion()->void:
	var d:=Probe.new()
	Game.s.world={}
	var m:={"total":645,"hp":645,"wake":true}
	E.install(d,m,false)
	d.fauna.guardian=m
	E.contact(m,55,false)
	d.fauna.gate_drive=true
	d.actor.x=27.
	E.tick(d,m,DT)
	check(d.hp==110. and d.oxygen==40.,"Falling rocks never prime a reward")
	E.contact(m,12,true)
	d.actor.x=50.
	E.tick(d,m,DT)
	check(d.hp==110. and d.oxygen==40.,"Small shuffles do not trigger")
	d.actor.x=52.
	E.tick(d,m,DT)
	check(d.hp==110.+E.REPAIR and d.oxygen==40.+E.AIR,"Landed strike and active displacement restore resources")
	E.contact(m,12,true)
	d.actor.x=80.
	E.tick(d,m,DT)
	check(d.hp==110.+E.REPAIR and d.oxygen==40.+E.AIR,"No multi-hit reward burst")
	d.hp=d.hp_max-1.
	d.oxygen=d.air_max-1.
	E.reflect(d)
	check(d.hp==d.hp_max and d.oxygen==d.air_max,"Deflection respects both capacities")
	d.fauna.gate_drive=false
	for i in 40:E.tick(d,m,DT)
	for i in 190:
		E.contact(m,10,true)
		d.actor.x+=2. # simulated knockback, still no movement input
		E.tick(d,m,DT)
	check(d.warnings>0 and d.hp==d.hp_max-ceili(.35*d.hp_max) and m.press_crack,"First collapse damages the pilot and cracks the ground")
	var saved:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(m,"",false,true)))
	E.install(d,saved,true)
	check(saved.press_crack and is_equal_approx(saved.press_age,m.press_age),"Fractured ground persists over a save")
	d.fauna.gate_drive=true
	d.actor.x+=27.
	E.tick(d,saved,DT)
	check(not saved.press_crack and saved.press_age==0.,"Active movement clears fractured ground")
	d.fauna.gate_drive=false
	for i in 220:
		d.actor.x+=2.
		E.tick(d,m,DT)
		if d.hp<=0:break
	check(d.warnings>0 and d.hp==0,"Pressure persists through purely passive displacement")
	d=Probe.new()
	m={"total":645,"hp":645,"wake":true}
	E.install(d,m,false)
	for i in 202:E.tick(d,m,DT)
	d.fauna.gate_drive=true
	d.actor.y-=26.
	E.tick(d,m,DT)
	check(d.hp==110. and m.press_age==0.,"Last-second dodge is valid without attacking")
