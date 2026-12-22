extends "res://tests/robot_bake/chef.gd"
## Offline source. The motion layer below the head and the hands above it
## are baked independently so every hat and expression can use every action.

const ORIGIN := Vector2i(61, 101)
const SOCKET := Vector2i(64, 56)
const STEPS:=24
const POSES := ["stand", "walk", "jump", "climb", "cook", "serve", "empty", "aim", "hurt", "wave", "walk_free", "jump_free", "swim", "jet", "fall", "land"]
const COATS := ["citrus", "lagoon", "berry", "mist", "leaf", "gold"]
const HATS := ["fold", "pilot", "beret", "miner"]
const EYES := ["open", "happy", "focus", "wink", "blink"]
const HELD := ["drill", "drill", "drill", "drill", "pulse", "blade", "shoulder", "grip"]

var behind: Image
var neck: Vector2i
var pitch: float
var side_view: bool


func head(profile: bool = false, tilt: float = 0.0) -> void:
	neck = Vector2i(mat.origin.round()) - ORIGIN
	pitch = mat.get_rotation() + tilt
	side_view = profile
	behind = pic
	pic = Image.create(128, 112, false, Image.FORMAT_RGBA8)


func _prepare(coat: int, t: float) -> void:
	palette(INK)
	palette(COLORS)
	seconds = t
	hue = COATS[coat]
	apply_hue()


func face(coat: int, hat_id: int, expression: int, profile: bool) -> void:
	_prepare(coat, 0.35)
	mood = EYES[expression]
	hat = HATS[hat_id]
	crown_rate = 3.0
	begin(SOCKET.x, SOCKET.y)
	super.head(profile)
	end()


func pose(coat: int, action: String, frame: int) -> void:
	var t := float(frame)/STEPS
	_prepare(coat, t)
	if action in ["stand", "walk", "jump", "cook", "serve"]:
		draw_pose(action, t)
		return
	var beat := t * TAU
	var swing := sin(beat)
	var bob := 1.05 * swing
	begin(ORIGIN.x, ORIGIN.y - 65)
	match action:
		"jet", "swim", "fall":
			# In air the knees trail the hip via 2-bone IK. Underwater a scissor kick
			# opposes the arm stroke. The glove holds a folded drill.
			var glide:=action=="swim"
			var burning:=action=="jet"
			var c:=cos(beat)
			var attitude:=.30 if glide else (.06 if burning else -.09)
			var kick:=13.5 if glide else (4.5 if burning else 7.0)
			var reach:=15.0 if glide else (7.0 if burning else 24.0)
			var f_pitch := 0.38 if glide else (0.32 if burning else 0.24)
			leg_ik(4.0, 37.5, 2.0 + kick * swing, 55.5 + 5.5 * c, true, false, f_pitch)
			leg_ik(-5.0, 38.0, -11.0 - kick * swing, 55.0 - 5.5 * c, false, false, f_pitch)
			begin(1, 1 + bob, attitude + .04 * c)
			pack(-16, 23, false)
			arm(10, 23, 17 + 5 * c, 26 - reach * .3, 23 + 5 * c, 32 - reach + 7 * swing, -1)
			body(true)
			head(true, (-.26 if glide else (-.20 if burning else .20)) + .048 * swing)
			var hand:=Vector2(-15 - 5 * c if glide else -19, 35 - 6 * swing if glide else (40 + 2 * c if burning else 17 + 4 * c))
			drill(hand.x, hand.y, .45 + .11 * c if not burning else .32, true)
			arm(-8, 23, -17 - 4 * c, 28 - 4 * swing, hand.x, hand.y, 1)
			end()
		"land":
			# Smooth impact crouch -> elastic spring recovery to upright neutral (single-shot 0..23)
			var v := frame / float(STEPS - 1)
			var weight := (1.0 - smoothstep(0.08, 1.0, v)) * (0.82 + 0.18 * sin(v * PI))
			var settle := 8.0 * weight
			var stance := lerpf(6.5, 13.0, weight)
			leg_ik(3.5, 38.5 + settle, stance, 64.0, true, false, 0.0)
			leg_ik(-3.5, 38.5 + settle, -stance, 64.0, false, false, 0.0)
			begin(0, settle, weight * 0.11)
			pack(-16, 25, false)
			arm(9, 23, 15.5, 26.5 + settle * 0.2, 17.5, 34.0, -1)
			body(true)
			head(true, 0.10 * weight)
			drill(9.0, 35.0 - weight * 4.5, 0.24 + 0.28 * weight)
			arm(-7, 23, -5.0, 33.0, 9.0, 35.0 - weight * 4.5, 1)
			end()
		"wave":
			begin(0, 0, 0, true)
			tether(-25, 25, 0)
			end()
			leg(-6, 39+bob, -8, 64, false, true)
			leg(6, 39+bob, 8, 64, false, false)
			begin(0, bob)
			pack(11, 25, true)
			body(false)
			arm(12, 23, 20, 29, 26, 19, -1, true)
			head(false, 0.035*swing)
			arm(-12, 23, -17, 32, -14, 38, 1)
			end()
		"climb":
			# The expedition already draws the line down to the rear winch.
			# Keep only the visible segment next to the glove on the sprite.
			leg_ik(4, 38, 11, 56.5 + swing * 5, true, false, 0.18)
			leg_ik(-5, 38, -6, 58.5 - swing * 5, false, false, 0.22)
			pack(-17, 24, false)
			arm(10, 23, 17, 20, 18, 12 + swing * 5, -1)
			body(true)
			head(true, -0.12)
			l("k", [-28,-18,-27,6,-25,23], 4)
			l("g4", [-28,-18,-27,6,-25,23], 2)
			for i in 6:
				var yy := roundi(-16+i*6+fposmod(t*12,6))
				dot("g6", -28 if yy<0 else -26, yy)
			arm(-8, 23, -17, 17, -27, 4-7*swing, 1)
		"aim":
			# Leave the near arm off the atlas. Its joints follow the aim angle.
			tether(-25, 29, 2)
			leg_ik(4, 39, 13.5, 64, true, false, 0.0)
			leg_ik(-4, 39, -13.5, 64, false, false, 0.0)
			begin(1, 2+bob, 0.045)
			pack(-15, 24, false)
			arm(9, 23, 15, 28, 11, 34, -1)
			body(true)
			head(true, -0.03 + 0.03*swing)
			end()
		"hurt":
			leg(-5, 39, -9, 64, false, true)
			leg(6, 39, 11, 64, true, false)
			begin(-5, 1+bob, -0.13)
			pack(-15, 24, false)
			arm(9, 23, 16, 18, 20, 9, -1)
			body(true)
			head(true, -0.06)
			arm(-8, 23, -18, 25, -26, 21, 1)
			spark(-28, -15, "o5", 3)
			spark(-22, -23, "g6", 2)
			end()
		"walk_free":
			# Exact same ground-locked symmetrical 2-step gait as walk, with lively opposing free-arm swings!
			var f_far := walk_foot(t + 0.5)
			var f_near := walk_foot(t)
			var double_beat := beat * 2.0
			var w_bob := -1.1 - 2.2 * cos(double_beat - 0.32)
			var lean := 0.07 + 0.024 * sin(double_beat)
			var arm_drive := cos(beat - 0.15) # Opposes near leg forward/back cleanly
			leg_ik(2.0, 38.0 + w_bob, f_far.x, f_far.y, true, false, f_far.z)
			leg_ik(-2.0, 38.0 + w_bob, f_near.x, f_near.y, false, false, f_near.z)
			begin(1.2, w_bob, lean)
			pack(-16, 25, false)
			# Far arm swings forward when near leg strides forward (opposing far leg)
			var far_ex := 10.5 + 5.5 * arm_drive
			var far_ey := 30.0 - 1.5 * absf(arm_drive)
			var far_hx := 14.5 + 11.5 * arm_drive
			var far_hy := 34.5 - 5.5 * maxf(0.0, arm_drive) - 2.0 * absf(arm_drive)
			arm(9, 23, far_ex, far_ey, far_hx, far_hy, -1)
			body(true)
			head(true, -lean * 0.72 + 0.032 * sin(double_beat - 0.75))
			# Near arm swings opposite to near leg with crisp bent elbow follow-through
			var near_ex := -7.5 - 6.0 * arm_drive
			var near_ey := 31.0 - 1.2 * absf(arm_drive)
			var near_hx := -4.5 - 12.5 * arm_drive
			var near_hy := 36.0 - 5.5 * maxf(0.0, -arm_drive) - 2.2 * absf(arm_drive)
			arm(-7, 23, near_ex, near_ey, near_hx, near_hy, 1)
			end()
		"jump_free":
			var lift := swing * 1.4
			leg_ik(3.0, 38.0 + lift * 0.4, 14.5, 51.5 + lift, true, false, 0.24)
			leg_ik(-3.0, 38.5 + lift * 0.4, -14.5, 61.0 - lift, false, false, 0.36)
			begin(0.5, -1.5 + lift * 0.5, -0.05)
			pack(-17, 23, false)
			arm(9, 23, 19.0, 20.0 - lift * 0.6, 25.0, 12.0 - lift, -1)
			body(true)
			head(true, -0.08 + 0.03 * swing)
			arm(-7, 23, -15.0, 26.0 + lift * 0.4, -20.0, 18.0 + lift * 0.6, 1)
			end()
		_:
			var breath := swing * 1.1
			leg_ik(4.0, 39.0 + breath, 7.0, 64.0, true, false, 0.0)
			leg_ik(-4.0, 39.0 + breath, -6.5, 64.0, false, false, 0.0)
			begin(0, breath)
			pack(-16, 25, false)
			arm(9, 23, 14.5, 30.0 + breath * 0.4, 12.0, 36.5 + breath * 0.5, -1)
			body(true)
			head(true, 0.03 * swing)
			arm(-7, 23, -10.5, 32.0 + breath * 0.4, -6.0, 37.5 + breath * 0.5, 1)
			end()
	end()
	assert(behind != null and stack.is_empty())


func tool(coat: int, index: int) -> void:
	_prepare(coat, index / 20.0)
	begin(SOCKET.x, SOCKET.y)
	match HELD[index]:
		"drill":
			spinning = true
			drill(0,0,0)
		"pulse":
			_caster()
		"blade":
			_sabre()
		"shoulder":
			shoulder(0,0,false)
		"grip":
			p("d1",[-5,-1,-3,-4,2,-4,5,-1,5,3,2,5,-3,5,-5,2],"k")
			p("e3",[-4,-1,-2,-3,0,-3,3,-1,3,2,-3,3])
			l("e6",[-3,0,-2,-2,1,-2])
			b("d1",0,-1,4,1)
			b("d1",0,1,4,1)
			l("cu2",[-2,3,1,3])
	end()


func _caster() -> void:
	# The optical axis sits six native pixels above the grip.
	p("d2",[-12,-10,-9,-13,9,-13,13,-11,32,-11,33,-3,9,-2,6,4,3,6,-3,6,-4,-1,-11,-3],"k")
	p("d3",[-10,-10,3,-12,11,-11,14,-8,10,-4,-7,-4])
	p("o3",[-10,-10,-6,-13,6,-13,9,-11,4,-9,-7,-9,-8,-6,-11,-6],"k1")
	l("o6",[-7,-12,4,-12,7,-11])
	p("t2",[10,-10,32,-10,33,-5,31,-3,10,-3,12,-6],"t0")
	b("t4",13,-9,20,5)
	b("t6",14,-8,18,2)
	b("w",16,-8,11,1)
	for x in [10,18,27]:
		b("d1",x,-11,3,9)
		b("cu4",x+1,-10,1,7)
	b("d1",31,-12,6,11)
	b("d4",33,-11,3,10)
	b("t6",35,-9,3,5)
	b("w",36,-8,2,3)
	b("t5",2,-15,6,2)
	b("t7",3,-15,3,1)
	b("cu3",-7,-8,4,4)
	dot("cu6",-6,-7)
	l("d5",[4,0,10,-5,26,-4])


func _sabre() -> void:
	p("l2",[-10,-5,7,-7,10,-3,5,2,-11,5,-14,2],"k")
	l("cu5",[-9,-3,5,-4])
	l("cu3",[-8,3,5,1])
	p("o1",[6,-11,31,-11,47,-15,55,-20,53,-13,47,-7,37,-3,9,-1],"k1")
	p("o4",[8,-9,34,-10,48,-14,53,-18,51,-13,46,-8,37,-5,9,-3])
	p("g5",[11,-8,30,-9,45,-12,52,-17,48,-11,37,-6,10,-4])
	l("w",[13,-7,29,-8,43,-11,51,-15],2)
	l("o6",[21,-4,39,-6,43,-8])
	p("cu3",[2,-13,6,-17,10,-12,12,-3,10,6,5,8,6,3,4,-6],"k")
	l("g6",[5,-15,8,-11,10,0,8,5])
	o("d2",7,-5,4,4,"k")
	o("o4",7,-5,3,3)
	o("g6",7,-5,1,1)
