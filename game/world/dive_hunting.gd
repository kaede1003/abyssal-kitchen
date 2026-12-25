extends RefCounted
## Short committed attacks. The same sampled route is used by the warning,
## the hostile body and the hit test. No steering after a creature winds up.
const Tricks=preload("res://game/world/beast_tricks.gd")
const INK := Color("181126")
const ALARM := Color("ff7250")
const LIGHT := Color("ffe7b4")
const LEAPS := ["pounce", "scuttle", "dive", "rush", "echo", "heave", "pinch", "resin", "slag"]
const CLOCK := {"elite":0,"attack_speed":1.0, "speed_scale":1.0, "damage_scale":1.0, "tier":0,
	"pullback":0.0, "cast_x":0.0, "cast_y":0.0, "arc":0.0, "struck":false,
	"track_x":0.0, "track_y":0.0, "alert":0.0, "flank":1, "maneuver":0.0, "cadence":0, "step_hit":false}


static func initialize(m: Dictionary, depth: int, half_width: int) -> void:
	var new_unit := not m.has("tier")
	m.merge(CLOCK)
	if not new_unit or m.kind=="boss": return
	var lane := clampf((absf(m.p.x/20.0)-22.0)/maxf(1,half_width-22),0,1)
	var band := clampi(floori((m.p.y/20.0+3)/maxf(18,depth/6.0)+lane),0,5)
	m.tier = band
	m.attack_speed = 1.0+band*0.073
	m.speed_scale = 1.0+band*0.09
	m.damage_scale = 1.0+band*0.085
	m.flank = -1 if posmod(roundi(m.p.x/20.0),2) else 1


static func reach(m: Dictionary, base: float) -> float:
	match m.kind:
		"crab": return (48.0+8*m.tier) if m.tier>0 else base
		"mole": return (56.0+6*m.tier) if m.echo>0.0 or m.tier>0 else base
		"slime": return 56.0+9*m.tier
		"bat": return 114 if m.cadence%2==1 and m.tier>0 else 66.0+8*m.tier
		"golem": return base+10*m.tier
	return base


static func remember(f,m: Dictionary,seen: bool,dt: float) -> void:
	m.alert = maxf(0.0,m.alert-dt)
	m.pullback = maxf(0.0,m.pullback-dt)
	m.maneuver += dt
	if seen:
		m.track_x = f.dive.actor.x
		m.track_y = f.dive.actor.y
		m.alert = 0.85+0.30*m.tier


static func _curve(a: Vector2,b: Vector2,arc: float,u: float) -> Vector2:
	return a.lerp(b,u)-Vector2(0,4*arc*u*(1-u))


static func mark(f,m: Dictionary) -> bool:
	if Tricks.mark(f,m):return true
	if m.kind=="golem": return false
	var d=f.dive
	var start: Vector2 = m.p
	var aim: Vector2 = d.actor
	var jump := 0.0
	var pattern := "bite"
	var period := float(m.duration)
	var limit := 48.0
	match m.kind:
		"crab":
			if m.tier < 2 and m.round%2==1 and start.distance_to(aim)<26: return false
			pattern = "scuttle"
			aim.y = start.y
			aim.x += 10.0*m.facing
			period = 0.62
			limit = 58+6*m.tier
		"mole":
			pattern = "rush"
			period = 0.60
			aim.y = clampf(aim.y,start.y-14.0,start.y+12.0)
			jump = 6.0
			limit = 62.0+4*m.tier
		"bat":
			pattern = "dive"
			period = 0.62
			limit = 83.0
			aim += Vector2(d.vel).limit_length(76.0)*(0.09+0.036*m.tier)
			aim += start.direction_to(aim)*(8 + 2*m.tier)
		"slime":
			pattern = "pounce"
			jump = 15 + 5*m.tier
			period = 0.70
			limit = 67.0+7*m.tier
			aim += Vector2(d.vel.x,0).limit_length(83.0)*m.tier*0.071
			if d.cave.fluid_at(m.p)=="swamp": period *= 0.81
		_: return false
	aim = start + (aim-start).limit_length(limit)
	var end := start
	var height := jump
	# Look for a low arc under a ceiling. A lunge stops at missing ground,
	# a settled boulder or a liquid the creature will not run into.
	for turn in 3:
		var valid := start
		var failed := false
		for step in range(1,25):
			var p := _curve(start,aim,height,step/24.0)
			if not f._free(p) or (pattern=="scuttle" and f._free(p+Vector2(0,6))):
				failed = true
				break
			valid=p
		if not failed:
			end = aim
			break
		if turn<2 and height>0:
			height = height*0.45 if turn==0 else 0.0
			continue
		end = valid
		height = 0
		break
	if end.distance_to(start)<7:
		return false
	m.pattern = pattern
	m.target = end
	m.cast_x = start.x
	m.cast_y = start.y
	m.arc = height
	m.struck = false
	m.duration = maxf(0.34,period/m.attack_speed)
	m.timer = m.duration
	m.round += 1
	m.vel = Vector2.ZERO
	if m.tier>=2: d.view.burst(start,ALARM,3,16)
	return true


static func speed(f, m: Dictionary, delta: Vector2, pace: float) -> Vector2:
	var thrust := Vector2(delta.normalized().x*pace,0)
	if m.state in ["charge","stun","strike","soaked","warm"]: return thrust
	if m.pullback>0 and m.kind in ["bat","mole","crab"]:
		var side := -signf(delta.x) if absf(delta.x)>1.0 else float(m.flank)
		thrust.x = side*(49+6*m.tier)
		if m.kind=="bat": thrust.y=-52
	elif m.kind=="bat" and m.wake:
		# Gain altitude and bank sideways between committed dives.
		var away := clampf((m.cool-0.18)*2.6,0,1)
		var offset := Vector2(27*m.flank, -31)*away
		var route := (delta+offset).normalized()*(pace+15.0)
		thrust = route
		thrust.y += sin(m.maneuver*5.8+m.home.x)*9
		if not f._free(m.p+Vector2(signf(thrust.x)*4,0)): thrust.x=0
		if not f._free(m.p+Vector2(0,signf(thrust.y)*4)): thrust.y=-thrust.y*0.6
	elif m.kind=="golem" and not m.cracked and delta.length()<49 and m.cool>0.25:
		thrust.x = -signf(delta.x)*19.0
	# Do not drive off a deep lethal pit (>= 5 tiles drop) or into an exposed lava channel.
	if m.ground and absf(thrust.x)>0.01 and m.kind in ["crab","mole","golem"]:
		var test: Vector2 = m.p+Vector2(signf(thrust.x)*10,11)
		if (m.kind!="golem" and f.dive.cave.fluid_at(test)=="lava") or (_deep_pit_or_lava(f,test,m.kind=="golem") and delta.y<10):
			thrust.x = 0.0
	return thrust*float(m.speed_scale)


static func _deep_pit_or_lava(f, test: Vector2, is_golem: bool) -> bool:
	var cell: Vector2i = f.dive.tile_at(test)
	var drop := 0
	for dy in range(0, 6):
		var p_check := Vector2(test.x, float((cell.y + dy) * 20 + 10))
		if not is_golem and f.dive.cave.fluid_at(p_check) == "lava":
			return true
		if f.dive.cave.solid(cell.x, cell.y + dy):
			return false
		drop += 1
	return drop >= 5


static func start(f, m: Dictionary) -> void:
	if Tricks.COLORS.has(m.pattern):
		Tricks.begin(f,m)
		return
	m.state="strike"
	m.duration=clampf((0.44 if m.pattern=="pounce" else 0.25)/m.speed_scale,0.14,0.65)
	m.timer=m.duration
	m.struck=false
	m.vel=Vector2.ZERO
	f.dive.view.burst(m.p,Color("ffad63"),6,42)
	Sound.fx("swing",clampf((m.p.x-f.dive.actor.x)/225.0,-1,1))


static func step(f,m: Dictionary,dt: float) -> void:
	if Tricks.COLORS.has(m.pattern):
		Tricks.step(f,m,dt)
		return
	var d=f.dive
	m.timer=maxf(0.0,m.timer-dt)
	var u:=clampf(1.0-m.timer/m.duration,0,1)
	var goal:=_curve(Vector2(m.cast_x,m.cast_y),m.target,m.arc,u)
	var initial: Vector2=m.p
	var n:=maxi(1,ceili(initial.distance_to(goal)/2.7))
	var landed: bool=m.timer<=0.0
	for i in range(1,n+1):
		var next:=initial.lerp(goal,float(i)/n)
		if not f._free(next):
			landed=true
			break
		m.p=next
		var distance: float=d.actor.distance_to(m.p)
		var radius: float=14.5 if m.pattern!="pounce" or not landed else 22.0+2*m.tier
		if not m.struck and distance<=radius and f._visible(m.p,d.actor):
			m.struck=true
			d.hurt(roundf(f.STATS[m.kind][2]*f._difficulty*m.damage_scale),m.p,"遭遇"+str(f.STATS[m.kind][0]))
	if landed:
		if m.pattern=="pounce":
			d.view.ring(m.p,Color("a0ef7a"),22+2*m.tier,0.32)
			d.view.burst(m.p,Color("a0ef7a"),9,55)
		m.state="idle"
		m.cool=maxf(0.34,(0.68 if m.struck else 0.54)/m.attack_speed)
		m.pullback=0.35 if m.kind=="bat" else 0.22
		m.flank=-int(m.flank)
		m.vel=Vector2.ZERO
		m.ground=not f._free(m.p+Vector2.DOWN*1.0)


static func warning(c: CanvasItem, m: Dictionary, cam: Vector2, t: float) -> void:
	# Attack anticipation is expressed via MonsterLive2D skeletal wind-up poses (`前摇动作`),
	# never via procedural dashed lunge paths, countdown rings, or ground target reticles.
	if m.state == "charge":
		return
	if Tricks.COLORS.has(m.pattern):
		Tricks.paint(c, m, cam, t)
		return
	var start := Vector2(m.cast_x, m.cast_y) - cam
	var end: Vector2 = m.target - cam
	var progress := clampf(1.0 - m.timer / maxf(0.01, m.duration), 0.0, 1.0)
	var last := start
	for i in range(1, 13):
		var tip := _curve(start, end, m.arc, progress * i / 12.0)
		if i > 3:
			c.draw_line(last, tip, Color(LIGHT, 0.34 * (float(i) / 12.0) * (1.0 - progress * 0.4)), 3.6)
		last = tip
