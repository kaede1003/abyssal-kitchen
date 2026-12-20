extends "res://tests/warden_pursuit.gd"
## Test moving weapons with no other attack in the room. The camera
## observer in warden_combo_movie runs the same logic in Expedition.
const Combo = preload("res://game/world/warden_combo.gd")

class FloorArena extends Basin:
	var invincible:=0.
	var hp_max:=100.
	var grounded:=true
	var impact_lock:=0.
	var firing_duration:=.18
	var firing:=0.
	var firing_weapon:=""
	var aim:=Vector2.RIGHT
	func hurt(amount:float,pos:Vector2,label:String) -> void:
		if invincible<=0.:
			super.hurt(amount,pos,label)
			invincible=.80


func _ready() -> void:
	Game.test_mode=true
	Game.new_scenario("endless",43)
	Sound.set_levels(0,0,0)
	for no:int in [3,8,13]:
		for index in (2 if no==3 else 1):
			for side:int in [-1,1]:
				for action in ["stay","escape","parry","wall","low","reload"]:
					_run(no,index,side,action)
	await Sound.shutdown()
	print("WARDEN COMBO · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))


func _run(no:int,index:int,side:int,action:String) -> void:
	key="B%03d"%no+" %d %d "%[index,side]+action
	var f=Fauna.new()
	var b=Warden.new("B%03d"%no)
	var d:=FloorArena.new()
	f.dive=d
	f.wyrm=b
	var m:Dictionary=f.add("boss",d.vault)
	f.guardian=m
	d.actor=b.origin+Vector2(side*16.,-10.)
	m.p=b.origin+Vector2(-side*84.,-float(Combo.Traversal.SOLE[no]))
	m.gate_pool=m.total
	m.wake=true
	m.combo_count=index
	b.pose(d,m,DT)
	f._prepare(m)
	check(m.has("combo") and m.lanes.is_empty(),"First turn uses only real motion")
	if not m.has("combo"):
		d.finish()
		return
	var start:Vector2=m.p
	var fastest:=0.
	var strike:=false
	var loaded:=false
	var impacts:=[]
	var last:int=0
	var freeze:=0
	if action=="low":d.hp=8.
	if action=="escape":d.actor=b.origin+Vector2(-side*122.,-122.)
	if action=="wall":
		for row in range(d.gate.y+1,d.vault.y+1):d.shell[Vector2i(d.vault.x-side,row)]=true
	if action=="parry":m.brace=true
	while m.state=="charge" or m.timer>0.:
		d.elapsed+=DT
		d.invincible=maxf(0.,d.invincible-DT)
		m.timer=maxf(0.,m.timer-DT)
		if m.state=="charge" and m.timer<=0.:
			check(d.impacts==0,"Harmless wind-up")
			f._strike(m)
			strike=true
		var prev:Vector2=m.p
		b.pose(d,m,DT)
		if m.combo.clock>.16 and m.combo.clock<.27 and m.p.distance_to(prev)<.2:freeze+=1
		fastest=maxf(fastest,prev.distance_to(m.p))
		if d.impacts>last:
			impacts.append([m.combo.active,snappedf(m.combo.clock,.01)])
			last=d.impacts
		if action=="reload" and strike and not loaded and m.fired!=0:
			var before:Vector2=m.p
			var paid:int=m.combo.paid
			var rec:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(f.packed()[0],"",false,true)))
			for item in ["p","target","home","vel"]:rec[item]=Vector2(rec[item][0],rec[item][1])
			f.guardian=rec
			f.mobs[0]=rec
			m=rec
			b.pose(d,m,0.)
			check(m.p.is_equal_approx(before) and m.combo.paid==paid,"Pose and paid edges restored")
			loaded=true
		if d.elapsed>6.:break
	var score:Array=Combo.Pose.SCORES[m.combo.style]
	check(m.fired==(1<<score.size())-1,"Each windup completed")
	check(d.hp>0.,"Low health protection")
	if action in ["stay","reload"]:
		print(key," : ",m.combo.style," hits ",impacts," dash ",fastest," rest ",freeze)
		check(d.impacts>=2,"At least two real contacts past invulnerability")
		check(d.impact_lock>0. and not d.grounded,"Impact and launch")
		if no!=3:check(fastest>8. and freeze>=4 and m.p.distance_to(start)>25.,"Burst, pause, exit")
	elif action in ["escape","wall","parry"]:check(d.impacts==0,"Safe response")
	else:check(d.impacts<=1,"No lethal follow-up")
	d.finish()
