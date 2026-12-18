extends RefCounted
## Enemy silhouettes are also attack tells. The guardian exposes a cyan
## reactor on wind-up; the hot diamond in its chest is the beam origin.

const Rig = preload("res://game/art/cast_rig.gd")
const FAR := Color("b5a5ba")


static func pose(r: Rig, t: float, kind: String, action: String) -> void:
	if action == "hurt":
		r.ink = Color("ff9695")
	match kind:
		"crab":
			_crab(r, t, action)
		"bat":
			_bat(r, t, action)
		"slime":
			_slime(r, t, action)
		"golem":
			_golem(r, t, action)
		"boss":
			_guardian(r, t, action)
		_:
			_crab(r, t, action)
	if action == "hurt":
		r.ink = Color.WHITE
		var size := 2.2 if kind == "boss" else 1.0
		var p := Vector2(-6, -14) * size
		r.spark(p, "l", 2)
		r.dot(p + Vector2(-1, 3), "T")
		r.spark(p + Vector2(3, -2), "c")
	elif action == "windup" and kind != "boss":
		var dt := posmod(floori(t * 13.0), 3)
		r.dot(Vector2(-8 - dt, -8 - dt), "l")
		r.spark(Vector2(7 + dt, -13 + dt), "Y")


static func _crab(r: Rig, t: float, action: String) -> void:
	var walk := action == "walk"
	var ready := action == "windup"
	var strike := action == "strike"
	var hop := sin(t * (11 if walk else 4))
	var dx := -2.0 if ready or action == "hurt" else (2.0 if strike else 0.0)
	var y := -7.0 + (1.0 if ready else hop * 0.6)
	var body := Transform2D(0, Vector2(dx, y))
	for side in [1, -1]:
		for i in 3:
			var phase: float = t * 13 + i * 1.8 + side * 1.2
			var gait := sin(phase) if walk else .16*sin(t*4+i*2)
			var root := Rig.joint(body, Vector2((1 + i) * side, 1), gait * 0.23)
			var knee := Rig.joint(root, Vector2((1 + i * 0.9) * side, 2))
			var tip := Vector2((2 + i * 2.7) * side + gait * 2, -1 - (maxf(cos(phase), 0) * 2 if walk else 0))
			r.stroke(root.origin, knee.origin, 2, "#")
			r.stroke(root.origin, knee.origin, 1, "l")
			r.stroke(knee.origin, tip, 1, "O")
			r.dot(knee.origin + Vector2(0, 1), "T")
			r.dot(tip, "q")
	_crab_claw(r, body, t, 1, ready, strike)
	for side:int in [-1,1]:
		var socket:=body.origin+Vector2(2*side,-3)
		var feeler:=socket+Vector2((4.4+sin(t*5+side))*side,-5.8+cos(t*4+side))
		r.stroke(socket,feeler,1,"o")
		r.detail(feeler,"Y")
		r.detail(feeler+Vector2.UP*.5,"A")
	r.sprite("crab_body", body.origin + Vector2(-6, -6))
	if ready:
		r.stroke(body.origin+Vector2(-4,-5),body.origin+Vector2(-2,-4),1,"A")
		r.stroke(body.origin+Vector2(4,-5),body.origin+Vector2(2,-4),1,"A")
	# Two bright seams slide across the wet chitin as the shell bobs.
	var reflection:=body.origin+Vector2(-3+sin(t*5)*1.5,-2)
	r.detail(reflection,"w")
	r.detail(reflection+Vector2(.5,0),"c")
	r.detail(reflection+Vector2(3,.5),"A")
	_crab_claw(r, body, t, -1, ready, strike)


static func _crab_claw(r: Rig, body: Transform2D, t: float, side: int, ready: bool, strike: bool) -> void:
	var a := -0.25 + sin(t * 5 + side) * 0.18
	if ready:
		a = -0.95+.06*sin(t*31+side)
	elif strike:
		a = 0.16+.19*cos(t*9.0)
	var joint := Rig.joint(body, Vector2(3 * side, 1), 0.15 * side)
	var claw := Rig.joint(joint, Vector2(4 * side, -1), a * side)
	var pinch := Rig.joint(claw, Vector2(side * 1.5, -5 if ready else -2))
	if strike:
		pinch.origin = body.origin + Vector2(9 if side > 0 else 4, -2)
	r.limb(joint.origin, claw.origin, 2, "R", "l")
	r.limb(claw.origin, pinch.origin, 2, "l", "T")
	r.stroke(joint.origin, claw.origin, 1, "l")
	r.detail(claw.origin, "T")
	r.detail(claw.origin - Vector2(0.5, 0.5), "L")
	r.hinge("crab_claw", pinch, Vector2(4, 5), side > 0)
	if strike and side > 0:
		r.stroke(pinch.origin + Vector2(0, -5), pinch.origin + Vector2(4, -3), 1, "c")


static func _bat(r: Rig, t: float, action: String) -> void:
	var fly := action == "walk"
	var ready := action == "windup"
	var attack := action == "strike"
	var beat := sin(t * (17 if fly or ready else 10))
	var lean := -0.1 if ready else (0.18 if attack else 0.0)
	var lift := -1 if ready else (1 if attack else 0)
	var chest := Transform2D(lean, Vector2(0, -8 + 1.3 * beat + lift))
	for side in [1, -1]:
		var flap := -0.22 + 0.64 * beat
		if attack:
			flap = -0.12
		if ready:
			flap = -0.87
		var shoulder := Rig.joint(chest, Vector2(3 * side, 0), flap * side)
		var elbow := Rig.joint(shoulder, Vector2(5 * side, -1), (.26+.4*cos(t*(17 if fly or ready else 10))) * side)
		var tip := elbow * Vector2(5 * side, 1)
		# Fill every column between the spars, so no holes can appear
		# at the limits of the upstroke or downstroke.
		var span := maxi(2, roundi(absf(shoulder.origin.x - tip.x)))
		var center := clampi(roundi(absf(shoulder.origin.x - elbow.origin.x)), 1, span - 1)
		for i in range(span, -1, -1):
			var y := lerpf(shoulder.origin.y, elbow.origin.y, float(i) / center) if i <= center else lerpf(elbow.origin.y, tip.y, float(i - center) / (span - center))
			var edge := Vector2(shoulder.origin.x + side * i, y)
			var depth := 7 - roundi(float(i) * 4.5 / span) + (1 if i % 3 == 0 else 0)
			r.rect(edge, 1, depth, "#")
			r.rect(edge + Vector2.DOWN, 1, maxi(1, depth - 2), "P" if i % 3 == 0 else "x")
			r.dot(edge + Vector2.DOWN, "H")
			r.detail(edge+Vector2(0,depth-1.5),"P")
			if (i+1)%3==0:
				r.stroke(edge+Vector2(0,1.5),edge+Vector2(side*.5,depth-1),1,"P")
				r.detail(edge+Vector2(.5,2),"H")
		r.stroke(shoulder.origin, elbow.origin, 1, "C")
		r.stroke(elbow.origin, tip, 1, "B")
		r.dot(elbow.origin, "X")
		r.dot(elbow.origin + Vector2.UP, "C")
		r.detail(elbow.origin+Vector2(.5,0),"w")
		r.detail(tip+Vector2(0,1),"X")
		var hook:=elbow.origin+Vector2(.5*side,-1)
		r.detail(hook,"I")
		r.detail(hook+Vector2(0,-.5),"C")
		# The tendons brighten as the membranes pull taut.
		if beat>-.3 or ready:
			r.detail(elbow.origin+Vector2(.5*side,1),"E")
			r.detail(elbow.origin+Vector2(side,1.5),"H")
			r.detail(elbow.origin+Vector2(side,2),"H")
		r.stroke(chest.origin + Vector2(side, 3), chest.origin + Vector2(side * 2, 5), 1, "Y")
	r.sprite("bat_body", chest.origin + Vector2(-5, -6))
	if ready:
		r.rect(chest.origin + Vector2(-3, -1), 2, 2, "c")
		r.rect(chest.origin + Vector2(2, -1), 2, 2, "c")
	if attack:
		r.rect(chest.origin + Vector2(-1, 1), 3, 2, "R")
		r.dot(chest.origin + Vector2(0, 1), "l")


static func _slime(r: Rig, t: float, action: String) -> void:
	var moving := action == "walk"
	var ready := action == "windup"
	var attack := action == "strike"
	var wave := sin(t * (10 if moving else 3.6))
	var squashed := ready or action == "hurt" or (wave < -0.72 and not attack)
	var hop := maxf(0, wave) * (4.3 if moving else 0.7) + (3 if attack else 0)
	var base := Transform2D(0,Vector2(sin(t*7.1)*.52,-hop))
	for i in 3:
		var u:=fposmod(t*(1.9 if ready else .86)+i*.36,1)
		var p:=base.origin+Vector2(-6.0+i*4+sin(t*7+i),-3-5*u)
		r.stroke(p,base.origin+Vector2(-5+i*4,-2),2,"m")
	var core := Rig.joint(base, Vector2(0, -4 if squashed else -6))
	var bud := Rig.joint(core, Vector2(-3, -2 if squashed else -4), wave * 0.54)
	var drop := bud * Vector2(0, -3)
	r.stroke(bud.origin, drop, 2, "G")
	r.sprite("slime_drop", drop - Vector2(2, 2))
	if squashed:
		r.sprite("slime_flat", base.origin + Vector2(-8, -8))
	else:
		r.sprite("slime_body", base.origin + Vector2(-7, -11))
	for side in [-1, 1]:
		var eye := core.origin + Vector2(1 + side * 3, -1)
		if ready:
			r.stroke(eye + Vector2(-1, side), eye + Vector2(1, -side), 1, "A")
		else:
			r.rect(eye, 2, 2, "#")
			r.dot(eye+Vector2(0,0), "A")
			r.detail(eye,"w")
			r.detail(eye+Vector2(.5,1),"Y")
			r.detail(eye+Vector2(1.5,1.5),"o")
		r.detail(eye+Vector2(side,2.5),"G")
		r.detail(eye+Vector2(.5+side,2.5),"F")
	if not attack:
		r.detail(core.origin+Vector2(1,1),"#")
		r.detail(core.origin+Vector2(1.5,1.5),"#")
		r.detail(core.origin+Vector2(2,1.5),"#")
		r.detail(core.origin+Vector2(2.5,1),"#")
	for i in 3:
		var u:=fposmod(t*.8+i*.37,1)
		var mote:=base.origin+Vector2(-5+i*5+sin(u*6),-1-u*(3 if squashed else 6))
		r.detail(mote,"F")
		r.detail(mote+Vector2(.5,.5),"a")
	if attack:
		r.rect(core.origin + Vector2(-1, 1), 4, 2, "m")
		r.rect(core.origin + Vector2(0, 1), 2, 1, "F")


static func _golem(r: Rig, t: float, action: String) -> void:
	var walk := action == "walk"
	var ready := action == "windup"
	var strike := action == "strike"
	var cycle: float = t * (9.3 if walk else 3.4)
	var shift := 2 if strike else (-1 if ready else 0)
	var bob := sin(cycle) * 0.62 if not ready else 1.0
	var chest := Transform2D(shift * 0.08, Vector2(shift, -7 + bob))
	for side in [1, -1]:
		var foot := Vector2(side * (3 + (sin(cycle) * 2 if walk else 0.0)), -3 - (maxf(cos(cycle) * side, 0.0) * 2 if walk else 0.0))
		r.limb(chest * Vector2(side * 2, 2), foot, 2, "g", "b")
		r.sprite("golem_boot", foot + Vector2(-3, -2))
	_golem_arm(r, chest, cycle, 1, ready, strike)
	r.sprite("golem_body", chest.origin + Vector2(-5, -4))
	var crown:=chest.origin+Vector2(-6+sin(cycle-.5)*.54,-10+sin(cycle+.42)*.82)
	for i in 3:
		var loc:=crown+Vector2(1+i*4,-1.2+sin(cycle*2+i)*1.24)
		r.rect(loc,2,2,"d")
		r.detail(loc+Vector2(.5,.5),"T" if ready else "b")
	r.sprite("golem_head",crown)
	# The fissure above the eyes vents before the arms swing forward.
	var ember:=crown+Vector2(5.0,3.5)
	for i in 5:
		var q:=ember+Vector2(i*.5,-i*.5)
		r.detail(q,"w" if ready else "A" if (i+floori(cycle*2))%4==0 else "T")
	if ready or strike:
		for j in 2:
			var u:=fposmod(t*2.8+.47*j,1)
			r.detail(ember+Vector2(2+sin(5*u),-2-u*5),"T" if u>.5 else "c")
	_golem_arm(r, chest, cycle, -1, ready, strike)
	if ready:
		r.spark(chest.origin + Vector2(1, 1), "A")


static func _golem_arm(r: Rig, chest: Transform2D, cycle: float, side: int, ready: bool, strike: bool) -> void:
	var swing := sin(cycle+.65*side)*.49-.38
	if ready:
		swing = -2.75+.1*sin(cycle*6.0)
	if strike:
		swing = -0.94 if side > 0 else 0.93
	var shoulder := Rig.joint(chest, Vector2(side * 6, -2), swing * side)
	var fist := Rig.joint(shoulder, Vector2(0, 5+sin(cycle+side*.4)), -swing * side)
	r.limb(shoulder.origin, fist.origin, 2, "d", "b")
	r.rect(shoulder.origin - Vector2.ONE, 2, 1, "g")
	r.detail(shoulder.origin - Vector2.ONE, "s")
	r.detail(shoulder.origin + Vector2(-0.5, 0.5), "T")
	r.sprite("golem_fist", fist.origin - Vector2(3, 3))
	r.detail(fist.origin+Vector2(-2,-1.5),"s")
	r.detail(fist.origin+Vector2(-1.5,-2),"X")
	r.detail(fist.origin+Vector2(-1,-2),"s")
	if ready:
		r.detail(fist.origin+Vector2(.5,.5),"w")
		r.detail(fist.origin+Vector2(1,.5),"I")


static func _guardian(r: Rig, t: float, action: String) -> void:
	var walk := action == "walk"
	var ready := action == "windup"
	var strike := action == "strike"
	var beat := t * (7.0 if walk else 2.8)
	var bob := 0.78 * sin(beat) if not walk else -1.4 * absf(sin(beat))
	var tilt := 0.04 * sin(beat)
	if ready:
		bob = -1.0
		tilt = -0.09
	elif strike:
		bob = 1.0
		tilt = 0.095
	elif action == "hurt":
		tilt = -0.15
	var pelvis := Transform2D(0, Vector2(0, -8 + bob))
	var chest := Rig.joint(pelvis, Vector2(0, -7), tilt)
	var neck := Rig.joint(chest, Vector2(2, -5))
	var reactor := chest * Vector2(2, -2)
	if ready or strike:
		reactor.y = -18
	_boss_shards(r, chest, t, ready, strike)
	for side in [1, -1]:
		var step: float = sin(beat) * side if walk else 0.0
		var hip := Rig.joint(pelvis, Vector2(6 * side, -1), step * 0.44)
		var ankle := hip * Vector2(side, 7)
		ankle.y = -1.0 - (maxf(0, cos(beat) * side) * 3.0 if walk else 0.0)
		r.limb(hip.origin, ankle - Vector2(0, 3), 4, "d", "g")
		r.sprite("boss_leg", ankle + Vector2(-5, -9), FAR if side > 0 else Color.WHITE)
	_boss_arm(r, chest, beat, 1, ready, strike)
	r.sprite("boss_belt", pelvis.origin + Vector2(-9, -5))
	r.sprite("boss_chest", chest.origin - Vector2(10, 9))
	r.sprite("boss_neck", neck.origin - Vector2(9, 5))
	_boss_head(r, neck, t, ready, strike)
	_boss_arm(r, chest, beat, -1, ready, strike)
	# Opening scales expose an ice-blue target, matching the pulse weapon.
	r.sprite("boss_open" if ready else "boss_core", reactor - Vector2(5, 5))
	if ready:
		var radius := 7 - posmod(floori(t * 15), 4)
		for i in 6:
			var ring := reactor + Vector2(radius, 0).rotated(t * 3.0 + i * TAU / 6)
			r.dot(ring, "I")
		r.spark(reactor, "I", 2)
	elif strike:
		r.spark(reactor, "A", 4)
		r.rect(reactor + Vector2(2, -1), 4, 2, "w")


static func _boss_shards(r: Rig, chest: Transform2D, t: float, ready: bool, strike: bool) -> void:
	for i in 4:
		var dir := 1 if i < 2 else -1
		var orb := Rig.joint(chest, Vector2((12 + (i % 2) * 4) * dir, -9 + (i % 2) * 6), t * 0.44 * dir)
		var drift := 2.0 * cos(t * 2.6 + i * 2.0)
		orb.origin += Vector2(drift, drift * 0.48)
		if ready:
			orb.origin.y -= 7
		r.hinge("boss_chip", orb, Vector2(3, 3), false, FAR)
	for i in 8:
		var u := fposmod(t * (1.36 if strike else 0.61) + i * 0.43, 1.0)
		var offset := Vector2(sin(i * 3.71) * 18, -6 - u * 18)
		if ready:
			offset *= 1.0 - u * 0.32
		var color := ("i" if i % 2 == 0 else "C") if ready else ("Y" if i % 2 == 0 else "l")
		r.rect(chest.origin + offset, 1, 2 if i % 3 == 0 else 1, color)


static func _boss_head(r: Rig, neck: Transform2D, t: float, ready: bool, strike: bool) -> void:
	var nod := -1.0 if ready else (1.0 if strike else 0.5 * sin(t * 2.8 + 0.7))
	var mask := Rig.joint(neck, Vector2(0, nod))
	var corner := r.snap(mask.origin) - Vector2(11, 15)
	for side in [1, -1]:
		var angle := 0.12 if not ready else 0.36
		var horn := Rig.joint(mask, Vector2(side * 8, -10), -side * angle)
		r.hinge("boss_horn", horn, Vector2(8, 8), side > 0)
	r.sprite("boss_mask", corner)
	if ready:
		r.rect(corner + Vector2(8, 10), 2, 1, "i")
		r.rect(corner + Vector2(13, 10), 2, 1, "i")
	if strike:
		r.stroke(corner + Vector2(6, 9), corner + Vector2(18, 9), 1, "Y")
		r.spark(corner + Vector2(15, 9), "c")


static func _boss_arm(r: Rig, chest: Transform2D, beat: float, side: int, ready: bool, strike: bool) -> void:
	var a := -0.38 + sin(beat + side) * 0.17
	var b := 0.44
	if ready:
		a = -1.85
		b = -0.75
	elif strike:
		a = -0.65 if side > 0 else 0.17
		b = 0.68
	var shoulder := Rig.joint(chest, Vector2(12 * side, -3), side * a)
	var elbow := Rig.joint(shoulder, Vector2(0, 6), side * b)
	var palm := Rig.joint(elbow, Vector2(0, 4), -side * (a + b) * 0.86)
	var shade := FAR if side > 0 else Color.WHITE
	r.limb(shoulder.origin, elbow.origin, 5, "d", "g")
	r.limb(elbow.origin, palm.origin, 5, "n", "o")
	r.hinge("boss_shoulder", Transform2D(0, shoulder.origin), Vector2(6, 5), side > 0, shade)
	r.hinge("boss_fist", palm, Vector2(6, 6), side > 0, shade)
	if strike:
		var smash := palm.origin + Vector2(0, 4)
		for i in 3:
			r.stroke(smash + Vector2(-4 + i * 4, -1), smash + Vector2(-4 + i * 4, 3), 1, "T")
