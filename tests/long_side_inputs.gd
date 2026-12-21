extends RefCounted
## Campaign seed 42, landing district. Operate intact room mechanisms
## before opening the chest and explicitly calling the local den boss.
const Dens=preload("res://game/world/deep_hunt.gd")
const DT:=1./60.


static func tour(pilot,first:=0,last_den:=3)->bool:
	var locations:=Dens.routes(Game.s)
	if not pilot._check(Game.s.world.district==0 and locations.size()==3,"Three landing-district dens"):return false
	var order:=[0,1,2]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--den-order="):
			var list:=arg.trim_prefix("--den-order=")
			if not pilot._check(list in ["012","021","120","102","201","210"],"Visit order"):return false
			order=[int(list[0]),int(list[1]),int(list[2])]
	for i:int in order.slice(first,last_den):
		var den:Dictionary=locations[i].duplicate()
		var day:int=Game.s.day
		var wins:int=Game.s.stats.get("den_victories",0)
		# A hall chest stands twelve tiles past the entrance, itself
		# three tiles from a regular camp stop.
		den.x=roundi((den.x-15.*signi(den.x))/20.)*20
		den.chase=true
		if not await pilot._sortie(181+i,den) or not await pilot._dinner() or not pilot._save():return false
		if not pilot._check(Game.s.day==day+1 and Game.s.stats.den_victories==wins+1 and
				Game.s.world.hunt_marks.get(den.id)==day,"Keep one trophy through service"):return false
	return true


static func _steer(dx:float)->int:
	return signi(roundi(dx)) if absf(dx)>4. else 0


static func _enter(pilot,d,r:Dictionary,site:Dictionary)->bool:
	var end:Vector2=d.center_of(r.entry)
	var shaft:float=20.*site.x+10.
	var in_hall:=false
	for tick in 5400:
		# A previously visited inlay hall remains a real destination.
		# A coffer looted on an earlier day does not teleport the hunter.
		if r.state.looted and r.state.open and d.actor.distance_to(d.center_of(r.chest))<=30.:return true
		if d.hp<=0 or not d.card.is_empty():break
		var roamer:Dictionary=d.fauna.free_guard.active
		if roamer.get("field_chasing",false) and tick%8==0:
			pilot._press(d,KEY_4)
		if d.hp<d.hp_max*.5 and Game.s.consumables.med>0:d.use_supply("med")
		var x:float=(d.actor.x-end.x)*r.dir
		var y:float=d.actor.y-end.y
		if tick%240==0:print("APPROACH ",tick," ",d.actor," Δ ",Vector2(x,y)," HP ",d.hp," ",r.state," drill ",d.drill_cell)
		if y < -12. and not in_hall:
			var steer:=_steer(shaft-d.actor.x)
			d.advance(DT,steer,true,false,Vector2.DOWN)
			continue
		in_hall=true
		if y>18.:
			d.advance(DT,0,false,true)
			continue
		var goal:=11
		if not r.state.open:
			match r.mode:
				"weight":goal=1
				"step":goal=4
				"lamps":goal=7 if not r.state.lamps.is_empty() else 2
		var move:int=_steer(goal*20.-x)*r.dir
		if tick%10==0 and move==0:pilot._press(d,KEY_E)
		var mine:=Vector2.ZERO
		if move!=0:
			var cell:Vector2i=d.tile_at(d.actor)+Vector2i(move,0)
			if d.cave.solid(cell.x,cell.y):mine=Vector2(move,0.)
		d.jet_held=x < -39. and y>-.5 and not d.grounded
		d.advance(DT,move,d.wet() and not d.jet_held,false,mine)
		d.jet_held=false
	return false


static func _fight(pilot,d,r:Dictionary,origin:Vector2)->void:
	var m:Dictionary=d.fauna.dens.active
	var turn:=0
	var down:=false
	var aim:Vector2=d.actor.direction_to(m.p)
	match m.hunt:
		"ram":
			if m.phase in ["dazed","wind"]:
				var to:float=m.den_x+r.dir*56
				if m.round==1 and m.phase=="wind":to=origin.x
				turn=_steer(to-d.actor.x)
			if m.phase=="wind" and m.timer<.14 and d.grounded:pilot._press(d,KEY_SPACE)
			if m.phase=="recoil" and m.timer<.24 and d.grounded:pilot._press(d,KEY_SPACE)
			d.jet_held=(m.phase=="wind" and m.timer<.13) or (m.phase=="rush" and m.timer>1.24)
		"bell":
			var to:float=m.p.x+r.dir*(14 if m.phase=="flow" and m.weak else 75)
			turn=_steer(to-d.actor.x)
		"moth":
			turn=_steer(origin.x-d.actor.x)
			if not m.weak:
				var high:bool=m.plates_den[0]<=0
				if high and d.grounded:pilot._press(d,KEY_SPACE)
				aim=d.actor.direction_to(Dens.Fight.crystal(m,int(high)))
				if high and d.actor.y>m.floor_y-19:aim=Vector2.ZERO
			var dodge:bool=m.phase=="cast" and m.timer<.26
			down=m.weak and not dodge
			if dodge and d.grounded:pilot._press(d,KEY_SPACE)
			d.jet_held=dodge and m.weak
	d.advance(DT,turn,down,false,Vector2.ZERO,aim)
	d.jet_held=false


static func _clear_intruder(pilot,d)->bool:
	# A wild guardian can arrive between the exit of the switch room and
	# opening the seal. Respect its full warning delay and the usual escape
	# confirmation. If it stays in the room, defend the chest with the gun.
	var guard=d.fauna.free_guard
	if guard.active.is_empty():return true
	var anchor:Vector2=d.actor
	print("INTRUDER ",guard.active.warden," by ",anchor)
	for tick in 2400:
		if d.hp<=0 or not d.card.is_empty():return false
		if guard.active.is_empty():return true
		var m:Dictionary=guard.active
		if m.get("field_chasing",false) and tick%8==0:
			pilot._press(d,KEY_4)
			if guard.active.is_empty():return true
		if d.hp<d.hp_max*.5 and Game.s.consumables.med>0:d.use_supply("med")
		var shot:=Vector2.ZERO
		if m.wake and d.strike_cooldown<=DT and d.fauna._visible(d.actor,m.p):
			shot=d.actor.direction_to(m.p)
		d.advance(DT,_steer(anchor.x-d.actor.x),false,false,Vector2.ZERO,shot)
	return false


static func play(pilot,d,site:Dictionary)->bool:
	var r:Dictionary=d.hearth.rooms[site.room]
	print("DEN ",site.id," ",r.id," ",r.entry," dir ",r.dir," mode ",r.mode," route ",r.state)
	if not pilot._check(_enter(pilot,d,r,site),"Open "+r.id):return false
	for i in 20:d.advance(DT)
	if not pilot._check(_clear_intruder(pilot,d),"Clear the wild guardian before calling "+site.id):return false
	var origin:Vector2=d.actor
	print("CALL ",d.fauna.free_guard.active.get("warden","clear")," ",r.state," ",d.fauna.dens.tip(d.fauna,Vector2.INF))
	pilot._press(d,KEY_N)
	if not pilot._check(d.fauna.hunting(),"Call "+site.id+" at "+str(origin)):return false
	var m:Dictionary=d.fauna.dens.active
	if not pilot._check(m.hunt==site.id and m.hp==m.total,"Full health "+site.id):return false
	var start:float=d.elapsed
	for i in 4800:
		if not d.fauna.hunting() or d.hp<=0:break
		if i%90==0:print("FIGHT ",i," ",m.phase," ",m.hp," ",m.plates_den," HP ",d.hp," xy ",d.actor," enemy ",m.p)
		if d.hp<d.hp_max*.5 and Game.s.consumables.med>0:d.use_supply("med")
		_fight(pilot,d,r,origin)
	if not pilot._check(m.hp==0 and Game.s.world.get("hunt_marks",{}).has(site.id) and d.hp>0,"Trophy for "+site.id):return false
	print("TROPHY ",site.id," ",m.total," / ",m.hp," shaft ",start," fight ",d.elapsed-start," HP ",d.hp)
	for i in 84:d.advance(DT)
	return true
