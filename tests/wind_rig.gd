extends Node
## Isolated fixtures verifying core-gear wind glide, flank mining, and oxygen savings
## after removing the separate Deep Rig bench.
const Rig=preload("res://game/core/rig.gd")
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
		if Rig.ICONS[i]=="rope":Game.s.gear.rope=2
		else:check(Game.upgrade(Rig.ICONS[i]),"Upgrade "+Rig.ICONS[i])
	Game.s.protection.bit=6
	_dig(true)
	_dig(false)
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
	var corner:=Vector2i(Game.s.site_x+8,40)
	d.cave._put(corner.x,corner.y,"air")
	d.cave._put(corner.x,corner.y+1,"ore")
	d.rope.setup(d.cave,Dive.center_of(corner)+Vector2(-4.8,.95),Game.attr("rope"),[])
	d.aim=Vector2(.8,.6)
	var cut_mult:=Rig.cutter(Game.s,d.aim)
	d._drill(.1*d.impact.seconds(d,corner+Vector2i.DOWN,d.aim))
	check(d.drill_cell==corner+Vector2i.DOWN and is_equal_approx(d.drill_part,.1*cut_mult),"No same-column shortcut")
	var drill_lv:=clampi(int(Game.s.gear.drill)-1,0,3)
	var lat_cut:=1.0+0.01*float(Rig.LATERAL_DRILL[drill_lv])
	var lat_flank:=1.0+0.01*float(Rig.FLANK_DRILL[drill_lv])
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
			var mult:=1.0
			if axis.x!=0:
				mult*=lat_cut
				if absi(offset)>=6:mult*=lat_flank
			check(is_equal_approx(d.drill_part,.1*mult),"Actual drill "+str([offset,axis]))
	d._drill(4.)
	check(Game.s.world.get("core_bag",{}).get("2")==40 and not Rig.ready(Game.s,0),"Pending core gives no proof")
	d.free()
	Game.finish_dive(dead,40)
	check(Rig.ready(Game.s,0)!=dead,"Only a living return qualifies")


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
	check(d.current.near(d).is_empty() and d.current.flow(d)==0,"Wind current cues are disabled")
	check(not d.current.step(d,dt,1,false,false,Vector2.ZERO,Vector2.ZERO),"Steering into hollow does not auto-glide")
	check(not d.current.riding() and d.actor.is_equal_approx(start),"Actor does not move via wind current")
	d._breathe(1.)
	check(is_equal_approx(d.ambience.rate,base),"Normal dry breathing drain applies")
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
		check(is_equal_approx(d.ambience.rate,rates[liquid]),"Submerged drain stays consistent for "+liquid)
	d.submerged=false
	d.intake="air"
	d._breathe(1.)
	check(not d.current.riding() and is_equal_approx(d.ambience.rate,base),"Normal drain stays active")
	d.free()
	Game.finish_dive(false,40)


func _compatibility()->void:
	var s:=Game.s
	for kind in ["gate","dense","rock","cap","eel","sand"]:
		check(Rig.flank_cutter(s,Vector2.LEFT,kind,-12)==1.,"Non-mineral "+kind)
	for axis in [Vector2.DOWN,Vector2.UP,Vector2.ONE]:
		check(Rig.flank_cutter(s,axis,"relic",16)==1.,"Vertical and diagonal mining unaffected")
	for lv in range(1,5):
		s.gear.drill=lv
		s.gear.rope=lv
		s.gear.oxygen=lv
		check(is_equal_approx(Rig.flank_cutter(s,Vector2.LEFT,"relic",16),1.0+0.01*float(Rig.FLANK_DRILL[lv-1])),"Core drill flank Lv%d"%lv)
		check(is_equal_approx(Rig.wind_speed(s),1.0+0.01*float(Rig.WIND_GLIDE[lv-1])),"Core rope wind Lv%d"%lv)
		check(is_equal_approx(Rig.wind_air(s),1.0-0.01*float(Rig.WIND_AIR_SAVE[lv-1])),"Core oxygen wind Lv%d"%lv)
	s.world.atlas.erase("gulf")
	check(Rig.wind_air(s)==1. and Rig.wind_speed(s)==1. and Rig.flank_cutter(s,Vector2.LEFT,"ore",-8)==1.,"No legacy changes")


func _languages()->void:
	var table:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://game/i18n/wind_rig.json"))
	for code in L10n.CODES:
		L10n._activate(code)
		for key:String in table:
			var raw:=key.replace("%d","40").replace("%%","%")
			var label:=L10n.t(raw)
			check(label.count("40")==raw.count("40") and label.count("%")==raw.count("%") and (code in ["zh_CN","zh_TW"] or label!=raw),code+" "+label)
	L10n._activate("zh_CN")
