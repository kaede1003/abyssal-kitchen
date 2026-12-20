extends RefCounted
## Optional audit for the full gate endurance scene. Only the initial
## expedition gear is a fixture. All later changes are gameplay actions.
var expected:=""
var folder:=""
var opening:={}
var ready:=false
var stationary:={}
var saved_last:=false
var moments:Array=[]
var casts:={}
var reload_hp:=0
var seen_final:=false


func configure(args:PackedStringArray)->void:
	for arg in args:
		if arg.begins_with("--expect="):expected=arg.trim_prefix("--expect=")
		if arg.begins_with("--proof="):folder=arg.trim_prefix("--proof=")


func enabled()->bool:
	return not expected.is_empty()


func reserve(d)->void:
	# Drop excess cargo through the pack on the same landing, before the
	# comparison fork. The core has to enter the bag just like other loot.
	if Game.weight()<=Game.attr("weight")-8 and Game.volume()<=Game.attr("volume")-6:return
	d.show_card("pack")
	for item in Game.s.bag.keys():
		while Game.count(item,true)>0 and (Game.weight()>Game.attr("weight")-8 or Game.volume()>Game.attr("volume")-6):
			d.drop_one(item,false)
	d.handle_back()


func export_slot(t,slot:int,name:String)->bool:
	if folder.is_empty():return true
	if not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder)!=OK:return t.check(false,"Absolute proof directory")
	var path:=ProjectSettings.globalize_path(Game.storage._path(slot))
	return t.check(DirAccess.copy_absolute(path,folder.path_join(name+".sav"))==OK,"Copy "+name)


func prepare(t)->bool:
	var d=t.d
	var m:Dictionary=d.fauna.guardian
	var gun:Dictionary=d.weapon_stats()
	if not t.check(m.get("warden","B014")==expected and m.has("plates")==(expected=="B014"),"Matching controller"):return false
	if not t.check(Game.s.warden==expected and d.cave.continental and not Game.s.boss_dead,"Natural guardian "+expected):return false
	if not t.check(d.combat_tuning.is_empty() and gun.id=="pulse" and not gun.has("mode") and gun.level==4 and d.support.kit==2 and d.support.level==2,"Standard loadout"):return false
	if not t.check(m.hp==m.total and Game.count("core")==0 and Game.count("core",true)==0,"Full health, empty core ledger"):return false
	if not t.check(Game.volume()+Game.unit_volume("core")<=Game.attr("volume") and Game.weight()+Game.unit_weight("core")<=Game.attr("weight"),"Bag has space for a core"):return false
	opening={"key":expected,"seed":Game.s.seed_id,"mode":Game.s.mode,"name":d.fauna.boss_name(),"gate":d.cave.vault.y,
		"day":Game.s.day,"dives":Game.s.stats.get("dives",0),"hp":d.hp,"oxygen":d.oxygen,"arrival":d.elapsed,
		"guard":m.total,"weapon":gun.id,"rank":gun.level,"parts":Game.s.modules,"kit":d.support.kit,"tier":d.support.level}
	print("OPENING ",JSON.stringify(opening))
	ready=export_slot(t,2,"entry")
	return ready


func observe(t,m:Dictionary,frame:int,hits:int,effective:float)->void:
	var d=t.d
	if frame%1800==0:
		moments.append([frame,m.hp,snappedf(d.hp,.01),snappedf(d.oxygen,.01),hits,snappedf(effective,.001)])
	if m.state=="charge" and not casts.has(m.pattern):casts[m.pattern]=frame
	if not saved_last and m.hp<=400 and not folder.is_empty():
		d.sync_save()
		saved_last=true
		if t.check(Game.storage.write(3,Game.s,true),"Save last attack sequence"):export_slot(t,3,"last")


func finish(t,battle:Dictionary)->void:
	if not ready:return
	if battle.stationary:
		stationary=battle
		return
	var d=t.d
	if not t.check(battle.won and d.hp>0 and battle.total==opening.guard and battle.remaining==0,"Surviving full clear"):return
	if not t.check(stationary.get("hp",1)==0 and not stationary.won and stationary.total==battle.total,"Matched standing control"):return
	if not t.check(Game.count("core",true)==1 and Game.s.world.guardian_hp==0,"Actual core picked up"):return
	var entry:Dictionary=Game.Records.row(expected)
	var stamps:=[entry.id,entry.relicId,entry.decorId]
	for id in stamps:
		if not t.check(Game.s.book.seen.has(id),"Collection "+id):return
	if not t.check(not d.fauna.boss_active and d.fauna.guardian.is_empty(),"Guardian removed"):return
	t.key(KEY_R)
	t.key(KEY_ENTER)
	for i in 90:
		if Game.s.phase=="base":break
		d._physics_process(t.DT)
	if not t.check(Game.s.phase=="base" and Game.s.evening and Game.s.day==opening.day and Game.s.stats.dives==opening.dives+1,"Same-day surface return"):return
	if not t.check(Game.storage.write(3,Game.s,true) and Game.read_slot(3) and not Game.storage.recovered,"Verified landing readback"):return
	var s:Dictionary=Game.s
	if not t.check(s.phase=="base" and s.evening and not s.debrief.dead and s.warden==expected and s.boss_dead and s.world.guardian_hp==0,"Guardian stays cleared"):return
	if not t.check(s.bag.is_empty() and s.dive.is_empty() and s.debrief.haul.get("core",0)==1 and Game.count("core")==1,"One stored core"):return
	if not t.check(s.discoveries.has("guardian/"+expected) and s.world.atlas.traces.has("guardian/"+expected),"Journal receipt"):return
	for id in stamps:
		if not t.check(s.book.seen.has(id),"Persistent collection "+id):return
	if not export_slot(t,3,"returned"):return
	var report:={"opening":opening,"control":stationary,"battle":battle,"saved_hp":reload_hp,"patterns":casts,
		"trace":moments,"core":Game.count("core"),"collection":stamps,"exit":s.phase,"day":s.day}
	print("CLEAR ",JSON.stringify(report))
	seen_final=true
