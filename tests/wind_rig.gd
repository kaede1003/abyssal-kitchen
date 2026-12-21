extends Node
## Isolated workshop and movement fixtures, never pilot inputs.
const Rig=preload("res://game/core/rig.gd")
const Camp=preload("res://game/screen/camp.gd")
const Track=preload("res://game/replay/story_track.gd")
const Dive=preload("res://game/world/expedition.gd")
var checks:=0
var failed:=0


func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(note)


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=false
	Game.settings.hints=true
	Game.storage.folder="user://wind-rig-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.new_game("story",82345)
	Game.go("base")
	check(Rig.gulf(Game.s),"New world offers wind passages")
	Game.s.credits=5000
	Game.s.stock.ore=16
	Game.s.stock.stone=16
	for i in 3:
		check(Rig.route_bonus(Game.s,i)==0,"No free upgrade at launch")
		check(Game.upgrade(Rig.ICONS[i]),"Upgrade "+Rig.ICONS[i])
		check(Rig.route_bonus(Game.s,i)==[8,5,4][i],"Tier two affects side trips")
	Game.s.protection.bit=6
	_dig(true)
	_dig(false)
	_bench()
	_ride()
	_compatibility()
	_languages()
	await Sound.shutdown()
	print("WIND RIG · %d checks · %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))


func _dive()->Dive:
	Game.s.evening=false
	check(Game.start_dive(),"Start dive")
	var d:=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	return d


func _dig(dead:bool)->void:
	var d:=_dive()
	# At the inside corner the reticle points mostly sideways, but its
	# first contact is the tile under the operator's feet.
	var corner:=Vector2i(Game.s.site_x+8,40)
	d.cave._put(corner.x,corner.y,"air")
	d.cave._put(corner.x,corner.y+1,"ore")
	d.rope.setup(d.cave,Dive.center_of(corner)+Vector2(-4.8,.95),Game.attr("rope"),[])
	d.aim=Vector2(.8,.6)
	d._drill(.1*d.impact.seconds(d,corner+Vector2i.DOWN,d.aim))
	check(d.drill_cell==corner+Vector2i.DOWN and is_equal_approx(d.drill_part,.1),"No same-column shortcut")
	for offset in [5,-6,9]:
		var p:=Vector2i(Game.s.site_x+offset,40)
		d.cave._put(p.x,p.y,"air")
		d.rope.setup(d.cave,Dive.center_of(p),Game.attr("rope"),[])
		for axis:Vector2i in [Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			var target:=p+axis
			d.cave._put(target.x,target.y,"ore")
			d.aim=Vector2(axis)
			d.drill_part=0.
			d._drill(.1*d.impact.seconds(d,target,d.aim))
			var lateral:=axis.x!=0 and absi(offset)>=6
			check(is_equal_approx(d.drill_part,.108 if lateral else .1),"Actual drill "+str([offset,axis]))
	d._drill(4.)
	check(Game.s.world.get("core_bag",{}).get("2")==40 and not Rig.ready(Game.s,0),"Pending core gives no proof")
	d.free()
	Game.finish_dive(dead,40)
	check(Rig.ready(Game.s,0)!=dead,"Only a living return qualifies")


func _bench()->void:
	var s:=Game.s
	s.stock.chip=13
	s.stock.relic=7
	s.stock.crystal=3
	var camp:=Camp.new()
	camp.size=Vector2(1440,810)
	add_child(camp)
	for i in 3:
		check(Track.command(camp,"base",["rig_open",i]),"Replay opens fitting")
		var parts:Control=camp.overlay.confirm.panel
		check(parts.get_node("Build").tooltip_text.contains(["+20%","+11%","−12%"][i]),"Preview includes base and fitting")
		check(Track.command(camp,"base",["rig_fit",i,false]),"First rank unlocked at 40 m")
		check(not Rig.ready(s,i),"Second rank still requires 140 m")
	check(s.stock.chip==2 and s.stock.relic==1 and s.world.atlas.cores=={"2":40},"Old prices, proof never consumed")
	check(Track.command(camp,"base",["rig_fit",2,true]),"Valve overcharge")
	camp.free()
	check(Game.storage.write(1,s,true) and Game.read_slot(1),"Save and reload")
	check(is_equal_approx(Rig.wind_air(Game.s),.76),"Overcharge replaces only the fitting")


func _ride()->void:
	var d:=_dive()
	var p:=Vector2i(Game.s.site_x,10)
	for x in 3:
		d.cave._put(p.x+x,p.y,"air")
		d.sight.visible[p.y*d.cave.width+p.x+x+d.cave.half_width]=1
	d.rope.setup(d.cave,Dive.center_of(p),Game.attr("rope"),[])
	d.cave.hollows=[{"well":p.x,"mouth":p,"side":1,"cells":[p,p+Vector2i.RIGHT,p+Vector2i.RIGHT*2]}]
	d.current.setup(d,{})
	d.depth=p.y
	d.exposure="air"
	d.submerged=false
	var base:=Dive.air_rate(d.depth,Game.s.gear.oxygen)
	var start:=d.actor
	var dt:=1./60.
	check(d.current.step(d,dt,1,false,false,Vector2.ZERO,Vector2.ZERO),"Steer into wind")
	check(is_equal_approx(d.actor.x-start.x,d.current.SPEED*1.11*dt),"Winch affects actual travel")
	d._breathe(1.)
	check(is_equal_approx(d.ambience.rate,base*.76),"Reduced dry glide drain")
	d.debris.buried=1.
	d._breathe(.1)
	check(is_equal_approx(d.ambience.rate,base+d.debris.SAND_DRAIN),"Burial still incurs full cost")
	d.debris.buried=0.
	d.submerged=true
	var rates:={}
	for liquid in ["water","swamp","lava"]:
		d.intake=liquid
		d._breathe(.1)
		rates[liquid]=d.ambience.rate
	d.current.step(d,dt,0,false,false,Vector2.ZERO,Vector2.ZERO)
	for liquid in rates:
		d.intake=liquid
		d._breathe(.1)
		check(is_equal_approx(d.ambience.rate,rates[liquid]),"No submerged discount "+liquid)
	d.submerged=false
	d.intake="air"
	d._breathe(1.)
	check(not d.current.riding() and is_equal_approx(d.ambience.rate,base),"Release immediately restores normal drain")
	d.free()
	Game.finish_dive(false,40)
	check(is_equal_approx(Rig.wind_air(Game.s),.88),"One charge only")


func _compatibility()->void:
	var s:=Game.s
	for kind in ["gate","dense","rock","cap","eel","sand"]:
		check(Rig.flank_cutter(s,Vector2.LEFT,kind,-12)==1.,"Non-mineral "+kind)
	for axis in [Vector2.DOWN,Vector2.UP,Vector2.ONE]:
		check(Rig.flank_cutter(s,axis,"relic",16)==1.,"Vertical and diagonal mining unaffected")
	for i in 3:
		for tier in [3,4]:
			s.gear[Rig.ICONS[i]]=tier
			var bonus:int=[[14,20],[9,12],[8,12]][i][tier-3]
			check(Rig.route_bonus(s,i,0)==bonus,"Tool progression")
			check(Rig.route_bonus(s,i,2)==bonus+[20,10,12][i],"Rank II")
			check(Rig.route_bonus(s,i,3)==bonus+[32,15,20][i],"Overcharge")
	s.erase(Rig.KEY)
	s.world.atlas.cores={"1":39}
	check(not Rig.ready(s,0),"Shallow core")
	var bench:=Camp.Workshop.RigBench.new()
	add_child(bench)
	check(bench.panel.get_node("Build").tooltip_text.contains("离井 9 米"),"Explain early alternative at current depth")
	bench.free()
	s.world.atlas.cores={"2":40}
	s.world.atlas.erase("gulf")
	check(not Rig.ready(s,0),"Legacy lock")
	check(Rig.wind_air(s)==1. and Rig.wind_speed(s)==1. and Rig.flank_cutter(s,Vector2.LEFT,"ore",-8)==1.,"No legacy changes")
	s.world.atlas.gulf=true
	s.world.atlas.erase("cores")
	s.stats.deepest=100
	check(Rig.ready(s,0),"Old unlock remains an option")


func _languages()->void:
	var table:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://game/i18n/wind_rig.json"))
	for code in L10n.CODES:
		L10n._activate(code)
		for key:String in table:
			var raw:=key.replace("%d","40").replace("%%","%")
			var label:=L10n.t(raw)
			check(label.count("40")==raw.count("40") and label.count("%")==raw.count("%") and (code in ["zh_CN","zh_TW"] or label!=raw),code+" "+label)
	L10n._activate("zh_CN")
