extends RefCounted
## No game objects or chart. Read the brass telltales and the player's
## own instruments. Solve the two coupled dials from their painted hands.
var star_turns:=Vector2i.ZERO
var calibrated:=false
var station_x:float
var started:=false
var previous_hp:=0.
var cooldown:=0
var last_dir:=1
var hit_dir:=1


func _read(face:int)->void:
	var left:=((face>>4)&3)-(face&3)
	var right:=((face>>6)&3)-((face>>2)&3)
	# Applying the gearing twice restores both readings, modulo a turn.
	star_turns=Vector2i(posmod(left+2*right,4),posmod(right+2*left,4))
	calibrated=true


func _walk(o:Dictionary,x:int,y:int,drill:=true)->Dictionary:
	if x!=0:last_dir=x
	var move:={"steer":x}
	if y<0:
		if absf(o.x-station_x)<9.:return {"reel":true}
		move.jet=o.jet>0 and o.vy> -55.
		move.jump=o.jet<.05 and o.grounded
	elif y>0:move.down=true
	if drill and x:
		move.mine=Vector2(x,0)
		if cooldown>0 and not o.solid.get(Vector2i(x,0),false) and o.sign.phase not in ["back","home"]:
			move.shot=move.mine
			move.erase("mine")
	return move


func _moons(o:Dictionary,compass:Vector2i)->Dictionary:
	if o.sign.phase=="home":
		if o.sign.use:
			var facing:=1 if o.choice else -1
			return {"use":true} if o.face==facing else {"steer":facing}
		return _walk(o,compass.x,compass.y)
	if o.sign.has("stars"):_read(o.sign.stars)
	if not calibrated:return _walk(o,compass.x,compass.y)
	var side:=-1 if star_turns.x else 1
	if o.sign.aim.x==side and o.sign.use:return {"use":true}
	if compass.y<0 and absf(o.x-station_x)<10.:return {"reel":true}
	return _walk(o,side,compass.y)


func _train(o:Dictionary,arrow:Vector2i)->Dictionary:
	var aimed:int=o.sign.aim.x
	match o.sign.phase:
		"dispatch","signal":
			var way:=aimed if aimed else (1 if o.choice else -1)
			var direction:=Vector2(way,0)
			if arrow.x or arrow.y:
				var move:=_walk(o,arrow.x,arrow.y)
				if arrow.x==0 and o.solid.get(Vector2i(way,0),false):
					move.mine=direction
				return move
			if o.solid.get(Vector2i(way,0),false):
				return {"mine":direction,"jet":not o.grounded and o.jet>0 and o.vy> -10.}
			return {"shot":direction}
		"brake","track","deliver":
			if o.sign.use:return {"use":true}
			var move:=_walk(o,arrow.x,arrow.y,false)
			move.mine=Vector2(aimed,0)
			return move
		"back","lift","switch":
			if o.sign.use:return {"use":true}
			if arrow.x and absf(o.x-station_x)>6.:return _walk(o,arrow.x,0)
			return _walk(o,0,arrow.y,false)
	return {}


func step(o:Dictionary)->Dictionary:
	if not started:
		started=true
		station_x=floorf(o.x/20.)*20.+10.
		previous_hp=o.hp
	if o.hp<previous_hp-1.:
		if cooldown>0:hit_dir=-hit_dir
		else:hit_dir=last_dir if last_dir!=0 else o.face
		cooldown=140 if o.goal==107 else 40
	previous_hp=o.hp
	if cooldown>0:cooldown-=1
	var compass:Vector2i=o.sign.get("compass",Vector2i.ZERO)
	match o.goal:
		206:return _moons(o,compass)
		207:return _train(o,compass)
		107:
			if o.sign.phase=="carry":
				if compass.x:return _walk(o,compass.x,0,false)
				return {"reel":true}
			if cooldown>0:
				var slot:int=(cooldown/18)%6
				var dirs:=[Vector2(hit_dir,0.0),Vector2(-hit_dir,0.0),Vector2(hit_dir,0.32),Vector2(-hit_dir,0.32),Vector2(hit_dir,-0.32),Vector2(-hit_dir,-0.32)]
				return {"shot":(dirs[slot] as Vector2).normalized()}
			if o.sign.use:return {"use":true}
			return _walk(o,compass.x,compass.y)
		118:
			if o.sign.use:
				var f:int=o.sign.stars
				var side:=-1 if (f&3)!=((f>>4)&3) else 1
				if o.sign.aim.x or o.face==side:return {"use":true}
				return {"steer":side}
			return _walk(o,compass.x,compass.y)
	return {}
