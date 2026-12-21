extends RefCounted
const MIN_DEPTH:=80
## Distance from the broken seal in world units. The individual sense can
## wake a guardian sooner, but no tool, fluid or special gear is required.
const DEPTH := [0, 42, 77, 81, 44, 54, 74, 53, 62, 82, 58, 65, 76, 63, 70, 78, 66]
const SENSE := [
	"", "灯母听得见枪声", "背龟守住两翼", "沙后感知钻动",
	"果王盯着牵引绳", "石龙感知坠落", "帆主追逐水花",
	"伞君察觉喷气", "鹿皇守着镜面", "鲸会追踪入水声",
	"蝶后听得见挥刃", "双生封锁两侧", "摆渡人守着毒水",
	"雷鸟感应喷气", "吞掘者感知钻动", "母炉感应热流", "守夜钟听得见疾行",
]


# The seal is the switch. Excavating it both releases the pillars and
# removes the gate. An old, already opened chamber can predate the latch
# save field. A flooded or buried opening still counts as an open gate.
static func opened(d,depth:int)->bool:
	var gate:Vector2i=d.cave.gate
	if depth<MIN_DEPTH or gate.y<MIN_DEPTH:return false
	if not d.cave.physics.released and not d.cave.sluice.old_room:return false
	return d.cave.tile(gate.x,gate.y)!="gate"


static func sensed(d, m: Dictionary) -> bool:
	var no := int(str(m.get("warden", "B014")).substr(1))
	var relative: Vector2 = d.actor - d.center_of(d.cave.gate)
	if relative.y >= DEPTH[no]:
		return true
	match no:
		1: return d.firing > 0. and d.firing_weapon != "blade"
		2: return absf(relative.x) > 39.
		3, 14: return d.drill_part > 0.
		4: return d.climbing
		5: return d.vel.y > 145.
		6, 9: return d.exposure == "water"
		7, 13: return d.suspended
		8: return relative.x * (m.p.x - d.actor.x) > 0. and absf(relative.x) > 20.
		10: return d.firing > 0. and d.firing_weapon == "blade"
		11: return absf(relative.x) > 26.
		12: return d.exposure == "swamp"
		15: return d.suspended or d.exposure == "lava"
		16: return d.vel.length_squared() >= 95. * 95.
	return false
