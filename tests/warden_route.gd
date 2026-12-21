extends "res://tests/depth_events.gd"
## Controlled U-turns isolate cornering from weapon and ore balance. The
## voyage scene covers travel by player input on untouched generated caves.
const Route=preload("res://game/world/warden_route.gd")
const DEPTH:=80
const CENTER:=Vector2i(6,DEPTH+5)
var chamber:={"origin":Vector2i(0,DEPTH+1),"dir":1,"micro":false}
var f
var g


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.new_game("endless",43)
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":3}
	Game.s.gear.rope=4
	Game.go("base")
	check(Game.start_dive(),"Expedition")
	mount()
	f=d.fauna
	g=f.free_guard
	d.seen.fill(1)
	# This fixed camera measures pursuit, not damage from standing still.
	d.invincible=1.
	# A simulated deep hall keeps the same controlled U-bend for each rig.
	d.cave.sites.rooms.append(chamber)
	_maze()
	_scouting()
	_rock_contact()
	_interrupted_strike()
	_strike_pose()
	for n in range(1,17):_pursuit(n)
	_cutoff()
	_escape()
	_tremor()
	d.free()
	await Sound.shutdown()
	print("WARDEN ROUTE · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func _tile(x:int,y:int,kind:String)->void:
	d.cave._grid[y*d.cave.width+x+d.cave.half_width]=kind


func _maze()->void:
	for x in range(-2,16):
		for y in range(1,12):
			# Even an unbreakable roof must not trap a winding-up shell.
			var passage:=x in range(0,13) and (y in [2,9] or (x==12 and y in range(3,9)))
			_tile(x,DEPTH+y,"air" if passage else ("bedrock" if y==1 else "rock"))
	_player(0,DEPTH+2)


func _player(x:int,y:int)->void:
	d.rope.center=d.center_of(Vector2i(x,y))
	d._update_position()


func _step()->void:
	d.elapsed+=DT
	g.tick(f,DT,false)


func _place(n:int)->Dictionary:
	_maze()
	if not g.active.is_empty():g._leave(f)
	Game.s.tide_shell=3
	Game.s.tide_target=n
	key(KEY_4)
	if not check(not g.active.is_empty(),"Call at a deep ruin B%03d"%n):return {}
	var m:Dictionary=g.active
	check(g.count()==2 and m.called and m.warden=="B%03d"%n,"Spend exactly one conch")
	check(not m.wake and m.field_delay>=1. and m.p.distance_to(d.actor)>=80.,"Safe arrival")
	check(d.tile_at(m.home).y>=80 and m.home.distance_to(d.center_of(CENTER))<=12*d.TILE,
		"Spawn on the deep side of the ruin")
	var floor_y:float=(DEPTH+3)*d.TILE
	check(m.field_y==floor_y and m.field_floor==floor_y,"Terrain surface, not a virtual platform")
	for i in 240:
		_step()
		if m.state=="charge":break
	check(m.state=="charge" and m.wake,"Visible target permits charge")
	return m


func _roundtrip(m:Dictionary)->Dictionary:
	var data:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(f.packed().back(),"",false,true)))
	for k in ["p","vel","target","home"]:data[k]=Vector2(data[k][0],data[k][1])
	f.mobs.erase(m)
	g.active={}
	check(g.restore(f,data),"Restore travelling body")
	f.mobs.append(data)
	check(data.field_path==m.field_path and data.p==m.p and data.wake,"Restore route without changing position")
	return data


func _rock_contact()->void:
	var travel=g.Traversal
	var boss:Dictionary={"p":d.center_of(Vector2i(4,10)),"facing":-1,"field_boss":true}
	for id in range(1,17):
		for x in range(-2,11):
			for y in range(1,13):_tile(x,y,"air" if y==10 else "rock")
		var mined:int=Game.s.stats.get("mined",0)
		_tile(3,9,"gate")
		_tile(4,8,"site_chest")
		_tile(5,9,"bedrock")
		boss.erase("crush_rest")
		var wall:String=d.cave.tile(4,9)
		check(travel.breach(d,boss,id,DT),"Obstruction starts an action")
		check(d.cave.tile(4,9)==wall and boss.crush.broken==0,"Survey is non-destructive")
		while boss.has("crush"):
			var stroke:Dictionary=boss.crush
			travel.breach(d,boss,id,DT)
			if stroke.clock<stroke.hit-.001:
				check(d.cave.tile(4,9)==wall and stroke.broken==0,"No rock breaks during windup")
		check(d.cave.tile(4,9)=="air","Headroom opened at contact B%03d"%id)
		check(d.cave.tile(4,11)=="rock" and d.cave.tile(-2,9)=="rock","No pit or distant excavation")
		check(d.cave.tile(4,8)=="site_chest" and d.cave.tile(3,9)=="gate" and d.cave.tile(5,9)=="bedrock","Protected tiles")
		check(Game.s.stats.get("mined",0)==mined,"No mining credit")
	d.cave.sync_save()
	check(d.cave._holes.has(str(9*d.cave.width+4+d.cave.half_width)),"Break persists in tunnel data")


func _interrupted_strike()->void:
	var travel=g.Traversal
	var m:Dictionary={"p":d.center_of(Vector2i(4,10)),"facing":-1,"field_boss":true}
	for x in range(-2,11):
		for y in range(1,13):_tile(x,y,"rock" if x in [1,2] or y==11 else "air")
	check(travel.breach(d,m,3,DT),"Mantis winds up")
	var r:Dictionary=m.crush
	var contact:Array=r.tiles.front()
	_tile(contact[0],contact[1],"air")
	while m.has("crush"):travel.breach(d,m,3,DT)
	check(r.tiles.size()>1 and r.broken==0 and r.spent==0,"Missing face cannot transmit break or impact")
	_tile(contact[0],contact[1],contact[2])
	m.erase("crush_rest")
	travel.breach(d,m,3,DT)
	while m.has("crush") and not m.crush.spent:travel.breach(d,m,3,DT)
	r=Game.storage._as_ints(JSON.parse_string(JSON.stringify(m.crush,"",false,true)))
	check(r.spent==1 and r.broken==1,"Save at first contact")
	m.crush=r
	_tile(contact[0],contact[1],contact[2])
	while m.has("crush"):travel.breach(d,m,3,DT)
	check(r.spent==3 and r.broken==r.tiles.size(),"Complete the second cut exactly once")
	check(d.cave.solid(contact[0],contact[1]),"Consumed contacts stay spent after loading")


func _strike_pose()->void:
	var art=preload("res://game/world/warden_fracture_art.gd")
	var travel=g.Traversal
	for side in [-1,1]:
		for n in [3,4,8]:
			# Put a wall just at the end of a natural step. Sample the actual
			# solved joints on each side, including the second wrist.
			for x in range(-9,9):
				for y in range(1,13):
					_tile(x,y,"rock" if (x+.5)*side>0 or y>=11 else "air")
			var at:=Vector2(-side*(travel.REACH[n]-.5),220.-travel.SOLE[n])
			var m:Dictionary={"p":at,"hp":100,"total":100,"state":"idle","facing":side}
			var b=preload("res://game/world/dive_wardens.gd").new("B%03d"%n)
			b.face=side
			check(travel.breach(d,m,n,DT),"First contact locks wall")
			travel.pose(b,d,m,DT,at)
			var r:Dictionary=m.crush
			for pass_no in (2 if n==3 else 1):
				r.clock=r.hit+pass_no*r.follow
				var goal:Vector2=art.Pose.impact(r,pass_no==1)
				for t in [.0,.41,1.32,3.47]:
					var edge:Vector2=art._edge(b,m,r,t,pass_no==1)
					var error:=edge.distance_to(goal)
					check(error<16.,"B%03d contact %.1f px at %s near %s"%[n,error,edge,goal])


func _pursuit(n:int)->void:
	var m:=_place(n)
	if m.is_empty():return
	_player(0,DEPTH+9)
	var before:Vector2=m.p
	var far:=0.
	var steps:=0
	var age:=0
	var safe:=true
	for i in 1080:
		_step()
		steps+=1
		if i==0:
			check(m.field_chasing and m.wake and m.state=="idle","Obstruction cancels attack, keeps body")
			check(m.get("lanes",[]).is_empty() and m.tell.is_empty(),"Clear stale warnings")
		if i==20:m=_roundtrip(m)
		if n!=14:check(m.gait.scale==1. and m.gait.span==g.Traversal.SPAN[n],"No squeezing B%03d"%n)
		if g.active.is_empty():break
		if not m.field_chasing:break
		if m.p.distance_to(d.actor)>200.:age+=1
		safe=safe and Route.fits(d,m.p) and before.distance_to(m.p)<8. and d.rope.clear(before,m.p,Route.HALF)
		far=maxf(far,m.p.x)
		before=m.p
	print("FOLLOW B%03d"%n," ",steps," ticks · ",far," reach · ",m.p," goal ",d.actor)
	check(safe,"Continuous swept motion")
	check(far>=247. and age>=18,"Took the long way around the wall beyond combat range")
	check(not g.active.is_empty() and not m.field_chasing and m.wake and m.cool>.4,"Fresh approach before resuming attacks")
	check(d.hint_text not in [g.ESCAPE_TIP,g.ESCAPE_CONFIRM],"No escape prompts in combat")
	if n==14:
		check(m.track.size()>5 and Vector2(m.track.back()[0],m.track.back()[1]).distance_to(m.p)<5.1,"Physical drill trail follows the head")
	if not g.active.is_empty():g._leave(f)


func _cutoff()->void:
	var m:=_place(14)
	if m.is_empty():return
	_player(0,DEPTH+9)
	_step()
	check(not m.field_path.is_empty(),"Initial path")
	_tile(12,DEPTH+5,"rock")
	for y in range(3,9):_tile(9,DEPTH+y,"air")
	for i in 480:
		_step()
		if not m.field_chasing or g.active.is_empty():break
	check(not m.field_chasing and not g.active.is_empty(),"Redirect after cave-in")
	g._leave(f)
	m=_place(14)
	_player(0,DEPTH+9)
	_tile(12,DEPTH+5,"rock")
	for i in 160:_step()
	check(not g.active.is_empty() and m.field_chasing,"No immediate disappearance")
	for i in 140:_step()
	check(g.active.is_empty() and g.count()==2 and d.hint_text=="岩壁隔断了追击","Unreachable quarry can escape")
	check(d.summon_guard() and g.count()==1,"Ready after blocked route")
	if not g.active.is_empty():g._leave(f)


func _escape()->void:
	var m:=_place(6)
	if m.is_empty():return
	_player(0,DEPTH+9)
	_step()
	key(KEY_4)
	check(not g.active.is_empty() and m.field_escape>0.,"Confirm escape")
	for i in 43:_step()
	check(d.hint_text==g.ESCAPE_CONFIRM and g.hint()==g.ESCAPE_CONFIRM,"No tutorial over confirmation")
	key(KEY_4)
	check(g.active.is_empty() and g.count()==2 and Game.s.stats.get("kills",0)==0,"Escape without spend or reward")
	check(d.summon_guard() and g.count()==1,"Immediate resummon after escape")
	var prior:Dictionary=g.active.duplicate(true)
	_player(0,59)
	_step()
	check(g.active.is_empty(),"Climbing into the shallows ends pursuit")
	check(not g.restore(f,prior),"A saved chase cannot follow the diver into the shallows")
	_player(0,DEPTH+2)
	prior.called=false
	check(not g.restore(f,prior),"An obsolete random encounter stays retired")


func _tremor()->void:
	var m:=_place(1)
	if m.is_empty():return
	# A forced displacement does not count as input. One deliberate tile
	# does. Hold the pilot there and isolate the pulse from weapon damage.
	var elapsed:float=m.brace_time
	_player(1,DEPTH+2)
	f.gate_drive=false
	_step()
	check(m.brace_time>elapsed,"Knockback cannot evade the tremor")
	_player(0,DEPTH+2)
	_step()
	f.gate_drive=true
	d.rope.center.x+=d.TILE-1
	_step()
	check(m.brace_time>elapsed,"A step shorter than one tile preserves the warning")
	_player(1,DEPTH+2)
	_step()
	check(m.brace_time==0. and m.brace_x==d.actor.x,"Active movement restarts the warning")
	d.invincible=0.
	var hp:float=d.hp
	for i in 251:g._tremor(f,m,DT)
	check(d.hp==hp and m.brace_time>4.,"A stationary pilot gets the full warning")
	for i in 2:g._tremor(f,m,DT)
	check(d.hp<hp and m.brace_time<.1,"Held input alone cannot avoid the 4.2 s impact")
	g._leave(f)


func _refused(label:String)->void:
	var before:int=g.count()
	key(KEY_4)
	check(g.active.is_empty() and g.count()==before and d.hint_text==g.SHRINE_HINT,label)


func _scouting()->void:
	Game.s.mode="story"
	for i in 80:
		d.elapsed=16.+21*i
		_step()
	check(g.active.is_empty(),"First day protected")
	Game.s.mode="endless"
	for tile:Vector2i in [Vector2i(0,2),Vector2i(0,DEPTH+2),d.cave.gate+Vector2i.UP,Vector2i(0,d.cave.depth-3)]:
		for x in range(tile.x,tile.x+8):_tile(x,tile.y,"air")
		_player(tile.x,tile.y)
		for i in 80:
			d.elapsed=16.+21*i
			_step()
		check(g.active.is_empty(),"No spontaneous encounter at "+str(tile))
	Game.s.tide_shell=3
	_player(0,2)
	_refused("Shallow summons do not spend a conch")
	_player(6,79)
	_refused("Pilot must reach the depth threshold even beside the hall")
	_player(0,DEPTH+2)
	chamber.micro=true
	_refused("Miniature shrines cannot summon")
	chamber.micro=false
	chamber.origin.y=73
	_refused("A shallow hall cannot resonate into a deeper tunnel")
	chamber.origin.y=DEPTH+1
	_player(6,DEPTH+15)
	_refused("Deep open ground beyond the hall is not a summoning point")
	# At exactly nine tiles the pilot resonates, but the only possible
	# spawns in the visible outward gallery lie beyond twelve tiles.
	for x in range(-10,5):
		for y in range(CENTER.y-5,CENTER.y+6):
			_tile(x,y,"air" if y==CENTER.y and x<=-3 else "rock")
	_player(-3,CENTER.y)
	check(g.shrine(d).is_finite() and not d.summon_guard() and g.count()==3,
		"Out-of-range spawns are rejected without spending")
