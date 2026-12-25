extends RefCounted
## B014 strikes the strata under the last footfall. Every vent is locked to
## an actual ledge. Digging away its support disarms it, even after a reload.
const HEIGHT:=56.
const Voice=preload("res://game/world/warden_sound.gd")
const WIDTH:=12.
const FIRE=Color("ff723b")
const GOLD=Color("fff29e")
const COOL=Color("61d3ff")


static func prepare(f,m:Dictionary)->bool:
	if not m.has("gate_pool") or m.round%4!=1:return false
	var d=f.dive
	var at:Vector2i=d.tile_at(d.actor)
	var vents:=[]
	for x in [at.x,at.x-3,at.x+3]:
		if absi(x)>=d.cave.half_width:continue
		for y in range(at.y+1,mini(at.y+8,d.cave.depth+1)):
			if not d.cave.solid(x,y):continue
			# The amber core comes through the floor. A low tunnel roof
			# must not let it strike a second platform or the room above it.
			if not d.cave.solid(x,y-1) and not d.cave.solid(x,y-2) and not d.cave.solid(x,y-3):
				vents.append([x,y])
			break
	if vents.is_empty():return false
	m.faults=vents
	m.pattern="fault"
	m.state="charge"
	m.target=Vector2(vents[0][0]*20+10,vents[0][1]*20-8)
	m.duration=1.18 if m.plates.count(0)<4 else .94
	m.timer=m.duration
	m.brace=false
	m.after=0.
	d.view.quake(1.8)
	Voice.play(14,"windup",m.target,d.actor,-2.)
	return true


static func _intact(cave,cell:Array)->bool:
	var x:=int(cell[0])
	var y:=int(cell[1])
	return cave.solid(x,y) and not cave.solid(x,y-1) and not cave.solid(x,y-2) and not cave.solid(x,y-3)


static func fire(f,m:Dictionary)->void:
	var d=f.dive
	m.state="strike"
	m.duration=.62
	m.timer=m.duration
	var live:=[]
	var hit:=false
	for cell in m.faults:
		if not _intact(d.cave,cell):continue
		live.append(cell)
		var base:=Vector2(cell[0]*20+10,cell[1]*20)
		var gap:Vector2=base-d.actor
		if absf(gap.x)<=WIDTH and gap.y>=0 and gap.y<=HEIGHT and f._visible(base+Vector2.UP,d.actor):
			hit=true
		d.view.burst(base+Vector2.UP*2,FIRE,13,92.)
		d.view.ring(base,GOLD,27,.24)
	m.faults=live
	if live.is_empty():return
	var world=d.cave
	for cell in live:
		var cx:=int(cell[0])
		var cy:=int(cell[1])
		var base:=Vector2(cx*20+10,cy*20)
		var in_vault_floor:bool=cy>=world.vault.y and absi(cx-world.vault.x)<=10
		if not in_vault_floor and cx>-world.half_width and cx<world.half_width and cy>1 and cy<world.depth:
			var kind:String=world.tile(cx,cy)
			if kind in ["rock","stone","sand"] and world.hardness(cx,cy)>=0.0:
				world.dig(cx,cy)
				if d.view!=null and d.view.has_method("spawn_rock_debris"):
					d.view.spawn_rock_debris(base,kind,5)
	d.view.quake(4.7)
	Voice.play(14,"attack",m.target,d.actor)
	if hit and not m.brace:d.hurt(roundf(24*f._difficulty*m.damage_scale),m.target,"断层地刺")


static func draw(_f,c:CanvasItem,w,m:Dictionary,cam:Vector2,_t:float)->void:
	if m.state!="strike":return
	for i in m.faults.size():
		var cell:Array=m.faults[i]
		var p:=Vector2(cell[0]*20+10,cell[1]*20)-cam
		w._spike(c,p,clampf(1.-m.timer/m.duration,0,1),i)
