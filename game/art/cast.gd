extends RefCounted
## Animated characters in art pixels. Call during the canvas' _draw(), using
## the feet as anchor. 't' is a continuous clock in seconds. Tool aim is a
## local angle in radians measured clockwise from the facing direction.

const Rig = preload("res://game/art/cast_rig.gd")
const Guests = preload("res://game/art/cast_diners.gd")
const Beasts = preload("res://game/art/cast_beasts.gd")
const ICON_ALIASES := {
	"credits": "coin", "bag": "pack", "sword": "blade", "health": "heart",
	"cup": "achievement", "settings": "options", "wrench": "repair",
	"bowl": "dinner", "shop": "stove", "quest": "journal", "clue": "signal",
}


static func item(c: CanvasItem, p: Vector2, id: String, size: float = 1.0) -> void:
	var key: String = ICON_ALIASES.get(id, id)
	if not Rig.Icons.DATA.has(key):
		key = "star"
	var r := Rig.new(c, p, 1, size)
	r.sprite(key, Vector2(-6, -6))
	r.finish()


static func guest(c: CanvasItem, p: Vector2, t: float, kind: String, facing: int = 1, action: String = "idle", size: float = 1.0) -> void:
	var r := Rig.new(c, p, facing, size)
	Guests.pose(r, t, kind, action)
	r.finish()


static func beast(c: CanvasItem, p: Vector2, t: float, kind: String, facing: int = 1, action: String = "idle", size: float = 1.0) -> void:
	var r := Rig.new(c, p, facing, size)
	Beasts.pose(r, t, kind, action)
	r.finish()


static func chef(c: CanvasItem, p: Vector2, t: float, facing: int = 1, action: String = "idle", gear: String = "drill", size: float = 1.0, aim: float = 0.0) -> void:
	var r := Rig.new(c, p, facing, size)
	var run := action == "walk"
	var climb := action == "climb"
	var dig := action == "dig"
	var hit := action == "hurt"
	var strike := action == "shoot"
	var cook := action == "cook"
	var cycle := t * (10.0 if climb else 13.0)
	var breath := sin(t * 3.2)
	var bob := -absf(sin(cycle)) if run or climb else 0.0
	var hammer := sin(t * 34.0)
	var scoop := sin(t * 8.0)
	var lean := 0.0
	if run:
		lean = 0.12
	elif dig:
		lean = 0.18 + hammer * 0.045
		bob = 1.0 if aim > 0.8 else 0.0
	elif hit:
		r.ink = Color("ff9191")
		lean = -0.22
	elif strike:
		lean = -0.06 if gear == "pulse" else 0.13
	elif cook:
		lean = 0.085 + 0.095 * scoop
	var hip := Transform2D(0, Vector2(0, -5 + bob))
	var torso := Rig.joint(hip, Vector2.ZERO, lean)
	var head := Rig.joint(torso, Vector2(0, -9 + (breath * 0.45 if not dig else 0.0)))
	var center := r.snap(head.origin)
	_chef_leg(r, hip, cycle, 1, action)
	_chef_leg(r, hip, cycle + PI, -1, action)
	var free_arm := Rig.joint(torso, Vector2(3, -3), 0.25)
	var hand := free_arm * Vector2(1, 3)
	if run:
		hand += Vector2(sin(cycle) * 3, -1)
	elif climb:
		hand += Vector2(1, -7 + sin(cycle) * 5)
	elif dig or strike:
		hand += Vector2(2, -2)
	elif cook:
		hand += Vector2(2, -4 + scoop * 2)
	r.limb(free_arm.origin, hand, 2, "o")
	r.sprite("glove", hand - Vector2(2, 2), Color("bfb9bc"))
	if not cook:
		r.sprite("tank", torso * Vector2(-8, -6))
		r.rect(torso * Vector2(-7, -4), 1, 1, "I" if sin(t * 5) > 0 else "V")
	r.sprite("suit", torso * Vector2(-4, -6))
	r.sprite("helmet", center + Vector2(-7, -5))
	# Small reflections and a pliant toque above the fixed faceplate.
	var blink := fposmod(t, 3.7) < 0.12 and t > 0.0
	for x in [1, 4]:
		var eye := center + Vector2(x - (0.5 if r.density == 2 else 0.0), 1)
		if blink or hit:
			r.rect(eye + Vector2(-1, 1), 2, 1, "i")
		else:
			r.rect(eye, 1, 2, "I")
			r.dot(eye, "w")
	var flash := 1 if sin(t * 1.6) > 0.8 else 0
	r.dot(center + Vector2(-2 + flash, -1), "w")
	var hat_lift := -maxf(0.0, breath * 0.75)
	if run:
		hat_lift = minf(0.0, cos(cycle * 2) * 0.67)
	elif dig:
		hat_lift = minf(0.0, -hammer * 0.62)
	r.sprite("toque", center + Vector2(-6 + lean * 6, -10 + hat_lift))
	var shoulder := Rig.joint(torso, Vector2(-3, -3))
	if climb or (gear == "none" and not cook) or hit:
		var wave := -0.15
		if climb:
			wave = PI + 0.38 * cos(cycle)
		elif run:
			wave = sin(cycle) * 0.92
		elif hit:
			wave = 0.92 + 0.13 * sin(t * 9)
		elif action == "jump":
			wave = 1.36 + 0.18 * cos(t * 4)
		var elbow := Rig.joint(shoulder, Vector2.ZERO, wave)
		var wrist := Rig.joint(elbow, Vector2(0, 3), -0.4)
		var palm := wrist * Vector2(0, 2)
		if climb:
			palm.y += 3 * sin(cycle)
			palm.x -= 2
		r.limb(shoulder.origin, wrist.origin, 2, "O", "q")
		r.limb(wrist.origin, palm, 2, "T", "q")
		r.stroke(shoulder.origin, wrist.origin, 1, "T")
		r.sprite("glove", palm - Vector2(2, 2))
	else:
		var arm_angle := 0.6 + breath * 0.07
		var angle := 0.34 + breath * 0.05
		var extension := 3.8
		if run:
			arm_angle += cos(cycle) * 0.26
			angle += sin(cycle) * 0.13
		if gear == "blade":
			angle -= 0.72
		if dig:
			angle = aim + hammer * 0.035
			extension += 0.6 * hammer
			arm_angle = 0.4 + aim * 0.5
		elif strike:
			var recoil := maxf(0.0, sin(t * 18.0))
			var stroke := sin(t * 19.0) * 0.8 if gear == "blade" else -0.15 * recoil
			angle = clampf(aim + stroke, -1.62, 1.93)
			arm_angle = 0.15 + aim * 0.6
			extension += 0.5 if gear == "blade" else -0.82 * recoil
		elif cook:
			arm_angle = 0.2 + 0.23 * scoop
			angle = -0.02 + 0.21 * scoop
		var upper := Rig.joint(shoulder, Vector2.ZERO, arm_angle)
		var elbow := Rig.joint(upper, Vector2(3, 0), -0.65)
		var wrist := Rig.joint(elbow, Vector2(extension, 0), angle - elbow.get_rotation())
		if dig or strike:
			# Clear the faceplate when the pick is raised overhead.
			var raised := smoothstep(0.18, 1.05, -minf(aim, angle))
			wrist.origin.x = lerpf(wrist.origin.x, 8.2, raised)
			wrist.origin.y = lerpf(wrist.origin.y, -10.5, raised)
		r.limb(shoulder.origin, elbow.origin, 3, "O", "q")
		r.limb(elbow.origin, wrist.origin, 3, "T", "q")
		r.stroke(shoulder.origin, elbow.origin, 2, "O")
		r.stroke(shoulder.origin + Vector2.DOWN, elbow.origin, 1, "o")
		r.rect(shoulder.origin + Vector2(-1, -1), 2, 1, "c")
		r.detail(shoulder.origin + Vector2(-1, -0.5), "e")
		r.detail(shoulder.origin + Vector2(-0.5, 0.5), "Y")
		r.detail(elbow.origin, "q")
		_chef_tool(r, t, wrist, gear, action)
		r.sprite("glove", wrist.origin - Vector2(2, 1))
	if hit:
		r.spark(center + Vector2(-8, -7), "Y")
		r.dot(center + Vector2(-10, -5), "A")
	r.finish()


static func _chef_leg(r: Rig, hip: Transform2D, cycle: float, side: int, action: String) -> void:
	var moving := action == "walk" or action == "climb"
	var swing := sin(cycle) if moving else 0.0
	var up := maxf(0.0, cos(cycle)) if moving else 0.0
	if action == "jump":
		up = 0.9 if side < 0 else 0.0
		swing = -side * 0.65
	var thigh := Rig.joint(hip, Vector2(side * 2, 0), swing * 0.72 - 0.25)
	var shin := Rig.joint(thigh, Vector2(0, 2), up * 0.7 + 0.5)
	var foot := shin * Vector2(0, 2)
	foot.y = -1.0 - up * (4.0 if action == "climb" else 2.0)
	var tint := Color.WHITE if side < 0 else Color("d6c5c8")
	r.stroke(thigh.origin, shin.origin, 3, "#")
	r.limb(shin.origin, foot - Vector2(0, 1), 1, "T")
	r.sprite("boot", foot - Vector2(2, 3), tint)


static func _chef_tool(r: Rig, t: float, hand: Transform2D, gear: String, action: String) -> void:
	if action == "cook":
		r.hinge("wok", hand, Vector2(1, 1))
		var flip := maxf(0.0, -sin(t * 8.0))
		for i in 3:
			var chunk := hand * Vector2(5 + i * 2, -0.5 - flip * (3 + i * 2))
			r.rect(chunk, 2, 2, ["l", "G", "T"][i])
			r.dot(chunk, "A" if i != 1 else "F")
		for i in 2:
			var u := fposmod(t * 1.7 + i * 0.5, 1.0)
			r.dot(hand.origin + Vector2(11 + sin(8 * u), -1 - 9 * u), "c")
	elif gear == "pulse":
		r.hinge("pulse_tool", hand, Vector2(2, 3))
		if action == "shoot":
			r.spark(hand * Vector2(11, 0), "i", 2 if sin(t * 18.0) > 0 else 1)
			r.dot(hand * Vector2(14, 1), "I")
	elif gear == "blade":
		r.hinge("blade_tool", hand, Vector2(0, 3))
		if action == "shoot":
			var side := signf(cos(t * 19.0))
			for i in 6:
				var end := hand * Vector2(13, -1).rotated(-i * 0.1 * side)
				r.dot(end, "A" if i < 3 else "T")
	else:
		r.hinge("drill_tool", hand, Vector2(2, 4))
		if action == "dig":
			var spin := posmod(floori(t * 24.0), 3)
			r.rect(hand * Vector2(3 + spin, -1), 1, 2, "X")
			r.dot(hand * Vector2(7 + spin, 0), "c")
			r.spark(hand * Vector2(10, 0), "Y", 1 if spin != 1 else 0)
