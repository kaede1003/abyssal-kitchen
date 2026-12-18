extends "res://tests/wyrm_showcase.gd"
## Reach B014 on the continent and play through two physical tunnel edges.
## Optional --out=/absolute/folder records the HUD and the actual inputs.

var checks:=0
var errors:=0
var trace:=false


func verify(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(why)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):output=arg.trim_prefix("--out=")
		if arg=="--trace":trace=true
	recording=not output.is_empty() and DisplayServer.get_name()!="headless"
	if recording:DirAccess.make_dir_recursive_absolute(output)
	Game.new_game("story")
	Game.s.gear.rope=4
	Game.s.gear.drill=4
	Game.s.gear.armor=4
	Game.s.gear.oxygen=4
	Game.s.gear.pulse=3
	Game.s.weapon="pulse"
	Game.s.sidearm="blade"
	Game.s.protection={"bit":7,"lamp":3,"mask":3,"rod":3,"shell":3}
	Game.s.site_x=Dive.Caverns.vault_column(Game.s.seed_id,true)
	Game.s.clues=3
	Game.go("base")
	Game.start_dive()
	_mount()
	for k in 3600:
		if d.fauna.boss_active or d.hp<=0:break
		if d.hp<d.hp_max*.48 and Game.s.consumables.med>0:d.use_supply("med")
		var attack:=Vector2.ZERO
		for m in d.fauna.mobs:
			if m.kind!="boss" and m.wake and d.actor.distance_to(m.p)<112 and d.fauna._target_visible(m,m.p):
				attack=(m.p-d.actor).normalized()
				break
		d.advance(STEP,0,true,false,Vector2.DOWN if attack.is_zero_approx() else Vector2.ZERO,attack)
	verify(d.fauna.boss_active,"Entered the gate by drilling from the actual landing site")
	if d.fauna.boss_active:await _breach()
	d.free()
	await Sound.shutdown()
	print("BREACH · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(failed or errors>0))


func _resume()->void:
	var m:Dictionary=d.fauna.guardian
	var p:Vector2=m.p
	var tip:Vector2=d.fauna.wyrm.tip
	var target:Vector2=m.target
	var joints:PackedVector2Array=d.fauna.wyrm.vents.duplicate()
	d.sync_save()
	var data:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	verify(Game.storage._valid(data),"Campaign accepts the tunnel and route snapshot")
	d.free()
	Game.s=data
	_mount()
	m=d.fauna.guardian
	verify(d.fauna.boss_active and m.get("roving",false),"Roving encounter survives reload")
	verify(m.p.is_equal_approx(p) and m.target.is_equal_approx(target) and d.fauna.wyrm.tip.is_equal_approx(tip),"An airborne strike retains its head, drill and target")
	verify(joints.size()==d.fauna.wyrm.vents.size(),"Equal number of hurt groups")
	for i in mini(joints.size(),d.fauna.wyrm.vents.size()):
		verify(joints[i].distance_to(d.fauna.wyrm.vents[i])<.1,"Every armour group follows its original track")


func _breach()->void:
	stem="worm"
	if recording:
		_open_stream()
		if failed:return
	var breach:=false
	var outside:=false
	var filed:=false
	var ending:=-1
	var center:Vector2=d.center_of(d.cave.vault)+Vector2.DOWN*10
	var peak:=0.0
	var passes:=0
	var previous:=""
	var terrain:int=d.cave._holes.size()
	var track:=0
	for k in 2310:
		if ending>=0:
			if k-ending>=87:break
			d.advance(STEP)
		else:
			var m:Dictionary=d.fauna.guardian
			if m.is_empty():break
			var x:float=d.actor.x-center.x
			var y:float=center.y-d.actor.y
			var side:=1 if m.anchor_x>center.x else -1
			if previous!=m.state and m.state=="strike" and m.pattern=="bore":passes+=1
			previous=m.state
			if trace and k%24==0:
				print(k,"  ",m.state," ",m.pattern," ",m.round," rider ",Vector2(x,y).round()," head ",(m.p-center).round()," HP ",d.hp," / ",m.hp," fuel ",d.jet_fuel)
			if m.state=="strike" and m.pattern=="bore" and not filed and m.timer<m.duration*.76 and not recording:
				_resume()
				filed=true
				m=d.fauna.guardian
			if k==1:track=side
			var sx:=int(track)
			if (passes<2 or (passes==2 and k<409)) and m.state!="resonance":
				var aim:=Vector2.ZERO
				if k>126:aim=d.fauna.assist(Vector2(sx,0))
				var jet:bool=(k>=78 and k<117) or (k>=303 and k<325) or (k>344 and y<40 and k<406)
				if k>=343 and k<407 and absf(x)>240:sx=0
				d.jet_held=jet
				var brake:bool=d.fall_distance>75.0 and d.vel.y>140
				d.advance(STEP,sx,false,brake,Vector2.ZERO,aim,true)
			else:
				d.jet_held=false
				Pilot.run(d,STEP)
			if d.depth>0:peak=maxf(peak,absf(d.actor.x-center.x))
			if peak>192 and d.fauna.boss_active:outside=true
			if d.cave._holes.size()>terrain+4:breach=true
			if d.hp<=0 or Game.s.boss_dead:
				ending=k
				print("Fight finished tick ",k," · HP ",d.hp," · ",d.death_cause)
		if recording and floori(k*FPS/60.0)>=frame_count:await _sample()
	if recording:
		movie.close()
		while OS.is_process_running(encoder.pid):await get_tree().process_frame
		if OS.get_process_exit_code(encoder.pid)!=0:failed=true
		encoder.stderr.close()
		encoder={}
	print("Peak travel ",peak," rock cuts ",d.cave._holes.size()-terrain," runs ",passes," victory ",Game.s.boss_dead)
	verify(breach and passes>=2,"Multiple charges remove real terrain")
	verify(outside,"Crossed the old walls without ending combat")
	var roof:Vector2i=d.cave.gate+Vector2i(5,0)
	verify(d.cave.tile(roof.x,roof.y)=="bedrock","The unbreakable roof is intact")
	verify(Game.s.boss_dead and d.hp>0,"The travelling guardian can be defeated")
