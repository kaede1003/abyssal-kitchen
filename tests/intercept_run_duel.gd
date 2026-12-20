extends RefCounted
## Compare input policies at the same physical dock. Delay is per change of
## observed phase or dart. Aim error alternates sign on successive attacks.
## Entries are [policy, frames, degrees, desired final target]. A 20-second
## observation limit is reported as a timeout, never counted as a death.
const CASES:=[
	["pulse",0,0,0],["pulse",12,6,0],["pulse",21,10,0],["pulse",30,12,0],
	["pulse",12,6,1],["pulse",12,30,0],["standing",0,0,1],
	["blade",0,0,1],["held",0,0,1]]
const Pilot=preload("res://tests/intercept_run_inputs.gd")
const DT:=1./60.


static func _blade(d,held:bool)->void:
	var scene=d.convoy.part
	var phase:String=scene.task.phase
	var y:float=d.actor.y-scene.anchor.y
	var target:Vector2=scene.spike() if phase=="watch" else (scene.head() if phase=="dive" else scene.spot(1))
	var press:bool=phase=="roll" and scene.task.clock>=.30
	if phase=="watch":press=scene.fraction()>.51 and d.actor.distance_to(target)<28.
	if phase=="dive":press=scene.fraction()>.70 and d.actor.distance_to(target)<28.
	var shot:=Vector2.ZERO
	if held or (press and d.strike_cooldown<=0.):shot=d.actor.direction_to(target)
	d.advance(DT,0,y< -18.,y> -8.,Vector2.ZERO,shot)


static func run(test,fixture:String,selection:int)->void:
	if not FileAccess.file_exists(fixture):
		test.d.sync_save()
		var output:=FileAccess.open(fixture,FileAccess.WRITE)
		if not test.check(output!=null,"Write checkpoint"):return
		output.store_var(Game.s)
		output.close()
		test.d.free()
	var file:=FileAccess.open(fixture,FileAccess.READ)
	var state:Dictionary=file.get_var()
	file.close()
	if not test.check(Game.storage.write(1,state,true),"Validate pre-activation checkpoint"):return
	for i in CASES.size():
		if selection>=0 and i!=selection:continue
		if not test.check(Game.read_slot(1) and not Game.storage.recovered,"Reload physical shaft"):return
		test.mount()
		var d=test.d
		var scene=d.convoy.part
		var row:Array=CASES[i]
		var policy:String=row[0]
		if policy in ["blade","held"]:test.key(KEY_Q)
		if not test.check(Game.s.weapon==("blade" if policy in ["blade","held"] else "pulse"),"Active weapon"):return
		test.key(KEY_E)
		if not test.check(scene.active(),"Activate again"):return
		var start:float=d.elapsed
		var hp:float=d.hp
		var shots:=0
		var hits:=0
		var darts:=0
		var parries:=0
		var prior:=""
		var delay:=0
		var remaining:int=scene.task.hp
		var shell:int=scene.task.plating
		for tick in 1200:
			if d.hp<=0 or not scene.active():break
			var before:Dictionary=scene.task
			var stamp:="%s-%d-%d"%[before.phase,before.turn,before.left]
			if prior!=stamp:
				prior=stamp
				delay=row[1]
			var cool:float=d.strike_cooldown
			var previous:int=before.hp
			var left:int=before.left
			var phase:String=before.phase
			if test.trace and tick%12==0:
				print("SPAR ",i," ",tick," ",stamp," y ",snappedf(d.actor.y-scene.anchor.y,.1)," t ",snappedf(before.clock,.01)," hp ",previous," pilot ",d.hp)
			if not test.shots.is_empty() and policy=="blade":
				if phase=="watch" and left==1 and before.clock>.35:await test._record("second")
				if phase=="dive" and d.actor.distance_to(scene.head())<28.:await test._record("ready")
			if delay>0:
				delay-=1
				d.advance(DT)
			elif policy=="pulse":
				Pilot.step(d,scene.site,row[3],deg_to_rad(row[2])*(1 if shots%2==0 else -1))
			elif policy=="standing":
				var at:Vector2=scene.spike() if phase=="watch" else scene.spot(1)
				d.advance(DT,0,false,false,Vector2.ZERO,d.actor.direction_to(at))
			else:_blade(d,policy=="held")
			if d.strike_cooldown>cool:shots+=1
			if before.left<left:darts+=1
			if before.hp<previous:
				hits+=1
				if phase=="dive":
					parries+=1
					if not test.shots.is_empty():await test._record("parry")
			shell=before.plating
			remaining=before.hp
		var choice:int=scene.task.get("choice",-1)
		var result:="win" if choice==row[3] else ("wrong" if choice!=-1 else ("death" if d.hp<=0 else ("break" if scene.task.is_empty() else "timeout")))
		print("DUEL ",JSON.stringify({"case":i,"policy":policy,"delay_frames":row[1],"degrees":row[2],"aim":row[3],"result":result,"seconds":snappedf(d.elapsed-start,.001),"initial":hp,"hp":d.hp,"shell":shell,"boss":remaining,"actions":shots,"direct_hits":hits,"darts":darts,"parries":parries,"rail":scene.site.rail,"cargo":scene.site.cargo}))
		if scene.has_method("on_blade"):
			if policy=="held":test.check(parries==0,"Holding cannot spend a parry")
			if policy=="blade" and test.plan==4 and test.seed_id==0:
				test.check(parries>0 and choice==1 and hp==d.hp,"Counter a real lunge in the flooded dock")
			if policy=="pulse" and i==0:test.check(choice==0,"Perfectly aimed pulse fire retains the upper branch")
		d.free()
