extends "res://tests/gate_endurance.gd"
## Continental vault probe. Start at the surface with the same loadout
## as the previous sixteen trials, or reopen their independent entry saves.
## Never writes an injury, fluid level or a combat state into the world.
var frames:=60*45
var entry_only:=false


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://gate-land-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var args:=OS.get_cmdline_user_args()
	proof.configure(args)
	for arg in args:
		if arg.begins_with("--seed="):planet=int(arg.trim_prefix("--seed="))
		if arg.begins_with("--door="):door=arg.trim_prefix("--door=")
		if arg.begins_with("--sample="):frames=60*int(arg.trim_prefix("--sample="))
		if arg=="--entry-only":entry_only=true
	if check(proof.enabled() and frames>0,"Expected guardian, positive observation time") and _reach() and proof.prepare(self):
		print("LANDING ",JSON.stringify(_basin()))
		if not entry_only:_observe()
	if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("GATE HABITATS · ",proof.expected," · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func _basin()->Dictionary:
	var cave=d.cave
	var water:={"water":0.0,"lava":0.0,"swamp":0.0}
	var walls:=0
	for j in range(cave.gate.y+1,cave.vault.y+1):
		for x in range(cave.gate.x-8,cave.gate.x+9):
			var key:String=cave.tile(x,j)
			if water.has(key):water[key]+=cave.fluid_level(x,j)
			elif cave.solid(x,j):walls+=1
	for key in water:water[key]=snappedf(water[key],.001)
	water["walls"]=walls
	return water


# Save slots round floating point coordinates at JSON precision.
func _same_volley(before:Array,after:Array)->bool:
	if before.size()!=after.size():return false
	for i in before.size():
		if before[i].size()!=after[i].size():return false
		for key in before[i]:
			if not after[i].has(key):return false
			if before[i][key] is float or before[i][key] is int:
				if absf(float(before[i][key])-float(after[i][key]))>.00001:return false
			elif before[i][key]!=after[i][key]:return false
	return true


func _observe()->void:
	var m:Dictionary=d.fauna.guardian
	var seen:={}
	var routes:={}
	var lo:Vector2=m.p
	var hi:Vector2=m.p
	var start:int=m.hp
	var low_hp:float=d.hp
	var restored:=false
	var samples:=[_basin()]
	for i in frames:
		if not d.fauna.boss_active or d.hp<=0 or not d.card.is_empty():break
		if m.state=="charge":
			seen[m.pattern]=true
			var route:String=str(m.get("hunt_move",""))
			if not route.is_empty():routes[route]=true
			if not restored and i>180 and (not route.is_empty() or m.has("plates") or i>=900):
				var before:Vector2=m.p
				var health:int=m.hp
				var lanes:Array=m.get("lanes",[]).duplicate(true)
				var timer:float=m.timer
				var basin:=_basin()
				d.sync_save()
				if not check(Game.storage.write(2,Game.s,true),"Mid-charge save") or not _reload():return
				m=d.fauna.guardian
				check(health==m.hp and is_equal_approx(m.timer,timer) and m.p.is_equal_approx(before),"Same guardian on reload")
				check(_same_volley(lanes,m.get("lanes",[])) and route==str(m.get("hunt_move","")),"Same telegraph on reload")
				check(basin==_basin(),"Same basin on reload")
				restored=true
		Driver.run(d,DT)
		lo=lo.min(m.p)
		hi=hi.max(m.p)
		low_hp=minf(d.hp,low_hp)
		if (i+1)%300==0:samples.append(_basin())
	check(d.fauna.boss_active and d.hp>0 and start>m.hp,"Mobile pilot alive and landing hits")
	check(restored or frames<1200,"Checked a mid-attack restoration")
	check(not seen.is_empty(),"Witnessed telegraphed attacks")
	var final:=_basin()
	print("HABITAT ",JSON.stringify({"key":proof.expected,"frames":frames,"patterns":seen.keys(),"routes":routes.keys(),
		"dx":snappedf(hi.x-lo.x,.1),"dy":snappedf(hi.y-lo.y,.1),"low_hp":snappedf(low_hp,.01),
		"damage":start-m.hp,"entry":samples[0],"final":final,"history":samples,"restored":restored}))
