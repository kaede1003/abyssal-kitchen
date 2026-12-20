extends "res://tests/depth_events.gd"
## Read a genuine pre-fight checkpoint created by reef_king --dock.
## Use --range only for tuning. The default steps the entire expedition.
const Driver=preload("res://tests/reef_king_inputs.gd")
const Practice=preload("res://tests/reef_range.gd")
var args:={}
var bands:={}
var seen:={}
var rounds:=0
var moments:=[]
var out_path:=""


func spawn()->void:
	if not args.has("range"):
		mount()
		return
	d=Practice.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)


func snapshot(label:String)->void:
	if out_path.is_empty():return
	if FileAccess.file_exists(out_path.path_join(label+".bin")):return
	d.sync_save()
	if not check(Game.storage._valid(Game.s),"Save "+label):return
	var file:=FileAccess.open(out_path.path_join(label+".bin"),FileAccess.WRITE)
	file.store_var(Game.s)
	file.close()


func restored(a:Dictionary,b:Dictionary)->bool:
	if a.size()!=b.size():return false
	for key in a:
		if not b.has(key):return false
		if a[key] is Dictionary:
			if not restored(a[key],b[key]):return false
		elif a[key] is float:
			if absf(a[key]-b[key])>1e-8:return false
		elif a[key]!=b[key]:return false
	return true


func run()->void:
	var file:=FileAccess.open(args.get("dock",""),FileAccess.READ)
	if not check(file!=null,"Supply --dock=... from reef_king"):return
	var state:Dictionary=file.get_var()
	file.close()
	if args.has("kit"):
		# Matched battle fixture. Acquisition and payment are independently
		# replayed from unedited campaign mornings by supply_mornings.
		var id:=int(args.kit)
		state.gear.oxygen=3
		state.gear.armor=3
		state.support={"slot":id}
		if id>=0:state.support[str(id)]=2
		state.sidearm="scatter"
		state.gear.scatter=3
	if args.has("max"):
		Game.Arsenal.fit(state,"pulse",["overdrive","ward"],4)
	if not check(Game.storage.write(1,state,true) and Game.read_slot(1) and not Game.storage.recovered,"Actual fork save"):return
	spawn()
	var h=d.reef.parts[3]
	var row:Dictionary=h.site.duplicate()
	row.pick=int(args.get("end","1"))
	var start:float=d.elapsed
	var old_hp:float=d.hp
	var oxygen:float=d.oxygen
	var least:float=d.oxygen
	var stand:=args.has("stand")
	var missed:=0
	var next_miss:=90.
	var miss_id:=-1
	var harm:=0.
	var ammo:=0
	var supplies:=0
	var guards:=0
	var gain:=0.
	var profile:Dictionary=d.weapon_stats()
	var fire:=0
	var low:float=d.hp
	var first:=-1.
	var total:=0.
	var active:=0.
	var output:=0.
	var hits:=0
	var prior_pattern:=""
	var recoil:=0.
	var reload_done:=false
	var begun:=Time.get_ticks_msec()
	var goal:=int(args.get("seconds",3800))*60
	for tick in goal:
		if d.hp<=0. or not h.active():break
		var m:Dictionary=h.task
		var play:bool=m.phase in ["pin","charge","ebb","siege"]
		if not play and m.phase!="split" and h.entering() and args.has("skip"):
			key(KEY_SPACE)
			continue
		if play and first<0:first=d.elapsed
		var nameplate:String=m.phase
		if m.phase=="siege":
			var p:Dictionary=m.pattern
			var code:="%s-%d-%d"%[p.form,p.number,p.beat]
			if code!=prior_pattern:
				prior_pattern=code
				rounds+=1
				if not p.form in seen:snapshot(p.form)
				seen[p.form]=int(seen.get(p.form,0))+1
				nameplate="band"+str(p.band)
				if not nameplate in bands:
					bands[nameplate]=true
					snapshot(nameplate)
					print("BAND ",nameplate," elapsed ",snappedf(d.elapsed-start,.01)," wall ",m.wall," hp ",d.hp," air ",d.oxygen)
				if m.wall<1800 and m.wall>550:snapshot("last")
		if m.phase=="split" and not bands.has("split"):
			snapshot("end")
			bands.split=true
		if args.has("trace") and tick%15==0:
			print("TR ",tick," ",m.get("pattern",{}).get("form","?")," xy ",(d.actor-h.root_pos())*Vector2(m.side,1.)," target ",(h.target()-h.root_pos())*Vector2(m.side,1.)," goal ",m.get("pattern",{}).get("slot",0)," vel ",d.vel," fluid ",d.exposure," top ",d.rope.taut," hp ",d.hp)
		var before:float=d.strike_cooldown
		var left:int=m.claw+m.wall
		var lapse:=false
		if args.has("kit") and m.phase=="siege" and m.pattern.form=="stone":
			if m.age>=next_miss and m.clock<.08:
				next_miss=m.age+165.
				missed+=1
				miss_id=m.pattern.number
			lapse=m.pattern.number==miss_id
		var life:float=d.hp
		var gas:float=d.oxygen
		var stocked:int=Game.s.magazines.scatter.reserve
		var had:int=d.support.state.charges
		var shield:bool=d.support.state.shield
		if play and (stand or lapse):
			d.advance(DT,0,false,false,Vector2.ZERO,d.actor.direction_to(h.weak()))
		else:Driver.step(d,row)
		if had>d.support.state.charges:supplies+=1
		if shield and not d.support.state.shield:guards+=1
		ammo+=maxi(0,Game.s.magazines.scatter.reserve-stocked)
		gain+=maxf(0.,d.oxygen-gas)
		harm+=maxf(0.,life-d.hp)
		if d.strike_cooldown>before and play:fire+=1
		if play:
			total+=DT
			if m.claw+m.wall<left:
				check(d.strike_cooldown>before,"Damage must coincide with an attack")
				hits+=1
				output+=profile.cooldown
				recoil=profile.cooldown
			active+=minf(recoil,DT)
			recoil=maxf(0.,recoil-DT)
		low=minf(low,d.hp)
		least=minf(least,d.oxygen)
		if not reload_done and m.wall<h.WALL*.62 and m.phase=="siege" and not stand and not args.has("no-reload"):
			d.sync_save()
			var copy:Dictionary=m.duplicate(true)
			var kit_save:Dictionary=d.support.state.duplicate(true)
			if not check(Game.storage.write(2,Game.s,true) and Game.read_slot(2) and not Game.storage.recovered,"Deep save"):return
			d.free()
			spawn()
			h=d.reef.parts[3]
			if not check(restored(copy,h.task),"Preserve phase, marker and ledger"):return
			if not check(restored(kit_save,d.support.state),"Keep the auxiliary reserve"):return
			reload_done=true
		if tick%1800==0:
			moments.append([tick/60,m.phase,m.claw,m.wall,roundi(d.hp),roundi(d.oxygen),hits,roundi(active)])
			print("SAMPLE ",moments.back()," cpu_wall_ms ",Time.get_ticks_msec()-begun)
	var m:Dictionary=h.task
	var won:bool=m.get("returning",false)
	var result:={"planet":Game.s.seed_id,"city":row.city,"variant":row.variant,"isolated":args.has("range"),
		"stand":stand,"weapon":profile.id,"rank":profile.level,"parts":Game.s.modules,
		"health":old_hp,"final_hp":d.hp,"low_hp":low,"air":oxygen,"final_air":d.oxygen,"low_air":least,
		"died":d.hp<=0,"cause":d.death_cause,"won":won,"end":m.get("choice",-1),
		"from_dock":d.elapsed-start,"combat":total,"output":active,"fired":fire,"hits":hits,
		"claw":m.get("claw",-1),"wall":m.get("wall",-1),"dodges":m.get("dodges",0),"patterns":seen,
		"rounds":rounds,"restored":reload_done,"trace":moments}
	if args.has("kit"):
		result.stress={"kit":d.support.kit,"missed":missed,"food":supplies,"guard":guards,"ammo":ammo,
			"damage":harm,"oxygen_gained":gain,"armor":Game.s.gear.armor,"tank":Game.s.gear.oxygen}
		print("LOADOUT ",JSON.stringify(result.stress))
	print("TRIAL ",JSON.stringify(result))
	if args.has("seconds"):return
	if stand:
		check(not won and d.hp<=0. and total<30.,"Standing must lose, even with a perfect aim ray")
		return
	if not check(won and d.hp>0 and m.choice==row.pick,"Victory by the chosen action"):return
	check(active>=600. and total>=active and hits<=fire,"Ten effective minutes of confirmed hits")
	check(absf(output-m.output)<.01 and hits==m.hits,"Independent hit counter agrees")
	check(bands.size()==6 and seen.size()>=10,"Five attack bands and varied tells")
	check(reload_done or args.has("no-reload"),"Rejoin an actual attack")
	var at_end:float=d.hp
	for n in 355:d.advance(DT)
	check(not h.finale() and d.hp==at_end,"Protected finale returns control")
	key(KEY_R)
	key(KEY_ENTER)
	for n in 100:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	check(Game.s.phase=="base" and Game.s.world.atlas.reef.get("3",{}).get("choice")==row.pick,"Landing banks the chosen ending")
	check(Game.storage.write(2,Game.s,true) and Game.read_slot(2),"Receipt survives reload")


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://king-balance-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		var parts:=arg.trim_prefix("--").split("=",true,1)
		args[parts[0]]=parts[1] if parts.size()==2 else true
	out_path=args.get("snapshots","")
	if out_path:DirAccess.make_dir_recursive_absolute(out_path)
	run()
	if is_instance_valid(d):d.free()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("ENDURANCE · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
