extends RefCounted
## Restaurant rigs. Each limb follows the chest; face details are local to
## the neck. Floating and crawling diners use their own bell and shell rigs.

const Rig = preload("res://game/art/cast_rig.gd")
# Head origin relative to neck, shoulder color, cuff color and leg color.
const DRESS := {
	"moss": [Vector2(-8, -11), "M", "G", "m"],
	"mole": [Vector2(-7, -13), "U", "V", "o"],
	"lamp": [Vector2(-8, -12), "J", "C", "j"],
	"merchant": [Vector2(-8, -13), "r", "O", "p"],
	"pilot": [Vector2(-8, -13), "b", "X", "u"],
	"guard": [Vector2(-8, -14), "d", "b", "n"],
	"cook": [Vector2(-7, -11), "s", "w", "O"],
	"robot": [Vector2(-7, -10), "g", "s", "u"],
}
# Paired eyes within each head tile. Masks and special eyes are separate.
const EYES := {
	"moss": [7, 12, 5, "k"],
	"mole": [7, 11, 8, "#"],
	"pilot": [7, 11, 8, "k"],
	"merchant": [6, 11, 8, "A"],
	"cook": [5, 10, 6, "k"],
	"robot": [6, 11, 5, "i"],
	"jelly": [7, 11, 9, "p"],
}


static func pose(r: Rig, t: float, kind: String, action: String) -> void:
	var walk := action == "walk"
	var angry := action == "mad"
	var eat := action == "eat"
	var seated := action == "sit" or eat
	var cycle := t * 11
	var bite := smoothstep(-0.65, 0.86, sin(t * 6.7)) if eat else 0.0
	var bob := sin(t * 3.2) * 0.46
	if walk:
		bob = -absf(cos(cycle)) * 1.1
	elif angry:
		bob = -maxf(0.0, sin(t * 17)) * 1.8
	elif seated:
		bob += 2
	var sway := -0.08 + sin(t * 3.2) * 0.07
	if eat:
		sway = 0.09 + 0.08 * bite
	elif walk:
		sway = 0.11
	elif angry:
		sway = 0.2 + 0.14 * cos(t * 17)
	var pelvis := Transform2D(sway * 0.55, Vector2(0, -4 + bob))
	var chest := Rig.joint(pelvis, Vector2(0, -3), sway * 0.45)
	var neck := Rig.joint(chest, Vector2(0, -2 + bite * 0.6))
	var blink := fposmod(t + float(kind.length()) * 0.36, 3.9) < 0.13 or bite > 0.78
	if kind == "slug":
		_slug(r, t, chest, blink, walk, angry)
	elif kind == "jelly":
		_jelly(r, t, chest, blink, walk, angry)
	else:
		if not DRESS.has(kind):
			kind = "moss"
		var dress: Array = DRESS[kind]
		var width := 6 if kind == "guard" else 5
		if kind == "cook":
			_tail(r, pelvis, t)
		if kind == "merchant":
			r.sprite("merchant_pack", pelvis * Vector2(-10, -8))
		if kind == "robot":
			_wheel(r, pelvis, cycle, walk)
		else:
			for side in [1, -1]:
				_leg(r, pelvis, side, cycle, walk, seated, dress[3])
		_arm(r, chest, width, t, 1, action, dress)
		r.sprite(kind + "_body", chest.origin + Vector2(-width, -5))
		var forehead: Vector2 = r.snap(neck.origin) + dress[0]
		r.sprite(kind + "_head", forehead)
		_details(r, forehead, kind, t, blink, angry)
		_arm(r, chest, width, t, -1, action, dress)
	if eat:
		_utensils(r, chest, t, bite, kind)
	if action == "cook":
		_wok(r, chest, t)
	if angry:
		# A small comic stress mark remains outside the eyes, even on the robot.
		r.sprite("anger", chest.origin + Vector2(-12, -16 + roundf(sin(t * 9))))


static func _eyes(r: Rig, at: Vector2, kind: String, blink: bool, angry: bool) -> void:
	var eyes: Array = EYES[kind]
	for i in 2:
		var p := at + Vector2(eyes[i], eyes[2])
		var ink: String = eyes[3]
		if angry:
			r.rect(p, 1, 2, "l" if kind in ["merchant", "robot"] else "#")
			r.stroke(p - Vector2(1, 1 - i), p + Vector2(1, -i), 1, ink)
		elif blink:
			r.rect(p + Vector2(-1, 1), 2, 1, ink)
		else:
			r.rect(p, 1, 2, ink)
			r.detail(p, "g" if ink in ["k", "#", "p"] else "w")
			if kind == "robot":
				r.dot(p, "X")


static func _details(r: Rig, at: Vector2, kind: String, t: float, blink: bool, angry: bool) -> void:
	if EYES.has(kind):
		_eyes(r, at, kind, blink, angry)
	match kind:
		"moss":
			var leaf := Transform2D(0.18 * sin(t * 3.6), at + Vector2(5, 2))
			r.hinge("moss_leaf", leaf, Vector2(5, 7))
			r.rect(at + Vector2(3, 3), 2, 2, "Z")
			r.dot(at + Vector2(3, 3), "S")
		"mole":
			if cos(t * 3) > 0.75:
				r.spark(at + Vector2(10, 5), "A")
		"lamp":
			var p := at + Vector2(6, 2)
			if blink:
				r.rect(p + Vector2(1, 3), 5, 1, "A")
			else:
				r.sprite("lamp_eye", p)
				if angry:
					r.stroke(p + Vector2(0, 0), p + Vector2(5, 3), 2, "j")
			var antenna := Transform2D(-0.59 + 0.13 * sin(t * 3.6), at + Vector2(9, 0))
			var apex := Rig.joint(antenna, Vector2(5, 0), 0.89)
			var lure := apex * Vector2(4, 1)
			r.stroke(antenna.origin, apex.origin, 1, "C")
			r.stroke(apex.origin, lure, 1, "B")
			r.sprite("lure", lure - Vector2(2, 2))
			if sin(t * 4.5) > 0.72:
				r.spark(lure - Vector2(1, 1), "A")
		"merchant":
			var jewel := at + Vector2(8, 3)
			if sin(t * 3.4) > 0.85:
				r.spark(jewel, "i")
			for x in [2, 14]:
				var ear := at + Vector2(x, 8)
				var end := ear + Vector2(roundf(sin(t * 3.3)), 3)
				r.stroke(ear, end, 1, "Y")
				r.dot(end, "i")
		"pilot":
			if sin(t * 3.1) > 0.6:
				r.dot(at + Vector2(4, 5), "w")
		"guard":
			var n := roundf(0.75 * sin(t * 2.5))
			r.dot(at + Vector2(5 + n, 8), "B")
			r.dot(at + Vector2(10 + n, 8), "B")
		"cook":
			r.sprite("toque", at + Vector2(1, -4))
			r.rect(at + Vector2(0, 9), 3, 1, "e")
			r.rect(at + Vector2(11, 9), 3, 1, "e")
		"robot":
			var antenna := Transform2D(0.25 * sin(t * 4), at + Vector2(4, 0))
			var tip := antenna * Vector2(0, -3)
			r.limb(antenna.origin, tip, 1, "b")
			r.rect(tip - Vector2(1, 1), 3, 3, "#")
			r.rect(tip - Vector2(1, 1), 2, 2, "Y" if cos(t * 4) > 0.5 else "l")


static func _leg(r: Rig, pelvis: Transform2D, side: int, cycle: float, walk: bool, seated: bool, shade: String) -> void:
	var swing := side * sin(cycle) if walk else 0.0
	var lift := maxf(0, side * cos(cycle)) if walk else 0.0
	var hip := Rig.joint(pelvis, Vector2(side * 2, 0), swing * 0.8 - 0.2)
	var knee := Rig.joint(hip, Vector2(0, 2), lift)
	var foot := knee * Vector2(0, 2)
	foot.y = -maxf(0.0, lift * 2.0)
	if seated:
		foot.x += 2
	r.limb(hip.origin, foot - Vector2(0, 2), 1, shade)
	r.sprite("shoe", foot - Vector2(2, 4), Color("bdabab") if side > 0 else Color.WHITE)


static func _arm(r: Rig, chest: Transform2D, width: int, t: float, side: int, action: String, dress: Array) -> void:
	var a := -0.19 * side + sin(t * 3.5) * 0.08
	var b := 0.2 * side
	match action:
		"walk":
			a = side * sin(t * 11) * 0.8
			b = -0.52
		"sit", "eat", "cook":
			a = -0.75
			b = -0.95
		"mad":
			a = -side * (1.9 + sin(t * 17.0) * 0.35)
			b = -side * 0.8
	var shoulder := Rig.joint(chest, Vector2(side * (width - 1), 0), a)
	var elbow := Rig.joint(shoulder, Vector2(0, 2), b)
	var wrist := elbow * Vector2(0, 1.25 if action == "idle" else 2)
	var color: String = dress[1]
	var rim: String = dress[2]
	r.limb(shoulder.origin, elbow.origin, 2, color, rim)
	r.stroke(elbow.origin, wrist, 2, color)
	r.detail(shoulder.origin + Vector2(-0.5, -0.5), "s")
	r.detail(elbow.origin + Vector2(-0.5, 0.0), rim)
	r.sprite("grip", wrist - Vector2(2, 2), Color("b5acc2") if side > 0 else Color.WHITE)


static func _wheel(r: Rig, pelvis: Transform2D, cycle: float, walk: bool) -> void:
	var center := Vector2(pelvis.origin.x, -2)
	r.rect(center - Vector2(4, 2), 9, 4, "#")
	r.rect(center - Vector2(3, 1), 7, 2, "d")
	for i in 3:
		var dx := 2 * i - 3 + (floori(cycle) % 2 if walk else 0)
		r.rect(center + Vector2(dx, -1), 1, 2, "b")


static func _tail(r: Rig, pelvis: Transform2D, t: float) -> void:
	var tail := Rig.joint(pelvis, Vector2(-3, 0), 0.15 + 0.22 * sin(t * 4.2))
	var curl := Rig.joint(tail, Vector2(-5, 0), 1.05 + 0.29 * sin(t * 4.2 - 0.5))
	var tip := curl * Vector2(-5, 0)
	r.limb(tail.origin, curl.origin, 2, "T", "O")
	r.limb(curl.origin, tip, 2, "T", "o")
	r.rect(tip - Vector2.ONE, 2, 2, "c")


static func _wok(r: Rig, chest: Transform2D, t: float) -> void:
	var toss := sin(t * 6.0)
	var pan := Rig.joint(chest, Vector2(2, toss), 0.2 * toss)
	r.hinge("wok", pan, Vector2(0, 0))
	for i in 3:
		var food := pan * Vector2(6 + i * 2, -1 + minf(0, toss) * (3 + i))
		r.rect(food, 2, 2, ["G", "T", "l"][i])
	r.sprite("grip", pan.origin - Vector2(1, 1))


static func _utensils(r: Rig, chest: Transform2D, t: float, bite: float, kind: String) -> void:
	var jaw := chest * Vector2(4, -5 if kind != "slug" else -2)
	var hand := chest * Vector2(2 + 2 * bite, 2 - 4 * bite)
	var tip := jaw + Vector2(7 - 5 * bite, 5 - 5 * bite)
	r.stroke(chest.origin + Vector2(-2, 1), hand, 2, "g" if kind == "robot" else "t")
	r.stroke(hand, tip, 1, "e")
	r.stroke(hand + Vector2(0, -2), tip - Vector2(0, 1), 1, "c")
	if sin(t * 6.7) < 0.83:
		r.rect(tip - Vector2(1, 2), 3, 2, "l")
		r.dot(tip - Vector2(1, 2), "A")
	r.sprite("grip", hand - Vector2(2, 2))


static func _slug(r: Rig, t: float, chest: Transform2D, blink: bool, walk: bool, angry: bool) -> void:
	var crawl := sin(t * 7) * 1.4 if walk else sin(t * 3) * 0.35
	var head := Rig.joint(chest, Vector2(4 + crawl, -2))
	r.sprite("slug_shell", chest.origin + Vector2(-10 - crawl, -7))
	r.sprite("slug_base", Vector2(-10 + crawl, -6))
	for side in [-1, 1]:
		var stem := Rig.joint(head, Vector2(side * 3, -3), side * 0.13 + sin(t * 3.4 + side * 0.68) * 0.13)
		var eye := stem * Vector2(0, -5)
		r.limb(stem.origin, eye, 1, "f")
		r.sprite("slug_eye", eye - Vector2(2, 3))
		if blink:
			r.rect(eye + Vector2(-1, -1), 3, 2, "c")
			r.rect(eye + Vector2(-1, 0), 3, 1, "k")
		if angry:
			r.stroke(eye + Vector2(-1, -1 - side), eye + Vector2(1, -1 + side), 1, "z")
	r.sprite("slug_head", head.origin + Vector2(-6, -4))


static func _jelly(r: Rig, t: float, chest: Transform2D, blink: bool, walk: bool, angry: bool) -> void:
	var pulse := t * (7.0 if walk else 4.0)
	var bell := Rig.joint(chest, Vector2(0, -2 + sin(pulse) * 1.35))
	for i in 4:
		var sway := sin(pulse * 0.85 + i * 1.6)
		var tip := Rig.joint(bell, Vector2(i * 3 - 4, -1), sway * 0.58 + (0.6 if walk else 0.0))
		var curl := Rig.joint(tip, Vector2(0, 4), cos(pulse + i * 1.6) * 0.65)
		var end := curl * Vector2(0, 3 if i % 2 == 0 else 2)
		r.limb(tip.origin, curl.origin, 1, "x")
		r.stroke(curl.origin, end, 1, "H")
		r.dot(end, "i")
	var hood := r.snap(bell.origin) + Vector2(-8, -13)
	r.sprite("jelly_hood", hood)
	_eyes(r, hood, "jelly", blink, angry)
	if cos(pulse * 0.7) > 0.62:
		r.spark(hood + Vector2(5, 4), "E")
