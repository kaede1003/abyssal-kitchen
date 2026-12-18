extends RefCounted
## Shared by the standalone lab and the JSON runner. All dimensions are in
## unscaled world pixels, seconds and 60 Hz ticks, never screen units.
const Arsenal = preload("res://game/world/arsenal.gd")
const FOES := ["crab", "mole", "slime", "bat", "golem"]
const ELITES := {"E026": 26, "E058": 58, "E092": 92}
const PILOTS := ["manual", "hold", "chase", "dodge", "away", "idle"]
const ITEMS := ["med", "air", "bomb"]
const FX := {"numbers": true, "shake": 1.0, "sparks": 1.0, "beam_width": 1.0, "duration": 1.0}
const DEFAULT := {
	"seed": 42, "seconds": 15, "pilot": "manual", "weapon": "pulse", "level": 1,
	"parts": [], "gems": [], "alternate": false, "rounds": -1, "tuning": {}, "armor": 1, "hp_pct": 100, "air_pct": 100,
	"target": "golem", "count": 2, "health": 0, "distance": 5.0, "still": false,
	"cover": false, "speed_scale": 1.0, "damage_scale": 1.0, "attack_speed": 1.0,
	"supplies": {"med": 2, "air": 1, "bomb": 2}, "events": [],
	"med_threshold": 0, "air_threshold": 0, "fx": FX,
}
# Limits and logical UI increments. An integer step also denotes an integer type.
const LIMITS := {
	"seed": [0, 2147483647, 1], "seconds": [1, 300, 1], "level": [1, 4, 1],
	"armor": [1, 4, 1], "rounds": [-1, 54, 1], "hp_pct": [1, 100, 1], "air_pct": [0, 100, 1],
	"count": [1, 5, 1], "health": [0, 1000000, 1], "distance": [1.0, 10.0, .25],
	"speed_scale": [.1, 4.0, .1], "damage_scale": [0.0, 5.0, .1],
	"attack_speed": [.1, 4.0, .1], "med_threshold": [0, 100, 1], "air_threshold": [0, 100, 1]
}
const TUNING := {
	"power": [1, 9999, 1], "cooldown": [.05, 20.0, .01], "reach": [1.0, 650.0, .5],
	"count": [1, 16, 1], "spread": [0.0, PI * .5, .01], "pierce": [0, 15, 1],
	"heal": [0.0, 150.0, .25], "guard": [0.0, .95, .01],
	"chain_distance": [0.0, 300.0, .5], "chain_scale": [.05, 1.0, .01]
}
const VISUAL := {
	"shake": [0.0, 3.0, .1], "sparks": [0.0, 3.0, .1],
	"beam_width": [.15, 4.0, .1], "duration": [.1, 4.0, .1]
}
const LOADOUT := ["name", "weapon", "alternate", "level", "parts", "gems", "tuning", "armor", "supplies", "rounds",
	"med_threshold", "air_threshold", "events", "fx"]
const ARENA := ["name", "target", "count", "health", "distance", "still", "cover",
	"speed_scale", "damage_scale", "attack_speed", "pilot", "seconds", "hp_pct", "air_pct", "events"]
const MAX_RUNS := 512
const MAX_TICKS := 1800000

static func targets() -> Array:
	var result := FOES + ELITES.keys()
	for i in range(1, 17):
		result.append("B%03d" % i)
	return result

static func _number(value: Variant, bounds: Array) -> bool:
	if not (value is float or value is int) or not is_finite(value):
		return false
	return value >= bounds[0] and value <= bounds[1] and (bounds[2] is float or int(value) == value)

static func _unknown(obj: Dictionary, allowed: Array) -> String:
	for key in obj:
		if key not in allowed:
			return "未知字段 %s" % str(key)
	return ""

static func _profile_error(c: Dictionary) -> String:
	var err := _unknown(c, DEFAULT.keys())
	if err: return err
	for key in c:
		var v: Variant = c[key]
		if LIMITS.has(key):
			if not _number(v, LIMITS[key]): return "%s 取值非法" % key
		elif key in ["tuning", "fx", "supplies"]:
			if not v is Dictionary: return "%s 应为对象" % key
			for k in v:
				if key == "fx" and k == "numbers" and v[k] is bool: continue
				var limits: Array = []
				if key == "tuning": limits = TUNING.get(k, [])
				if key == "fx": limits = VISUAL.get(k, [])
				if key == "supplies" and k in ITEMS: limits = [0, 99, 1]
				if limits.is_empty() or not _number(v[k], limits): return "%s.%s 取值非法" % [key, k]
		elif key == "gems":
			if not Arsenal.Gems.valid_pair(v): return "宝石无效，最多两枚且不可重复"
		elif key == "parts":
			if not v is Array or v.size() > 2: return "最多两个配件"
			for item in v:
				if item not in Arsenal.PARTS or v.count(item) != 1: return "配件无效或重复"
		elif key == "events":
			if not v is Array or v.size() > 256: return "events 最多 256 个动作"
			for event in v:
				if (not event is Dictionary or event.size() != 2 or event.get("use") not in ITEMS
						or not _number(event.get("frame"), [1, 18000, 1])):
					return "events 每项需指定 frame 与 use"
		elif key == "weapon" and v not in Arsenal.WEAPONS: return "武器编号无效"
		elif key == "target" and v not in targets(): return "目标编号无效"
		elif key == "pilot" and v not in PILOTS: return "驾驶策略无效"
		elif key in ["still", "cover", "alternate"] and not v is bool: return "%s 应为布尔值" % key
	return ""

static func merged(base: Dictionary, patch: Dictionary) -> Dictionary:
	var result := base.duplicate(true)
	for k in patch:
		if k == "name": continue
		if k in ["supplies", "fx", "tuning"]:
			result[k].merge(patch[k], true)
		else:
			result[k] = patch[k]
	return result

static func resolve(c: Dictionary) -> Dictionary:
	var result := merged(DEFAULT, c)
	for k in LIMITS:
		if LIMITS[k][2] is int: result[k] = int(result[k])
	for k in result.tuning:
		if TUNING[k][2] is int: result.tuning[k] = int(result.tuning[k])
	for k in ITEMS: result.supplies[k] = int(result.supplies[k])
	if result.target not in FOES: result.count = 1
	return result.duplicate(true)

static func validate(c: Dictionary) -> String:
	var err := _profile_error(c)
	if err: return err
	var cfg := resolve(c)
	if cfg.alternate and cfg.weapon not in Arsenal.MODES:return "仅脉冲枪、霰星铳和引雷器有副模式"
	if cfg.weapon=="lance" and cfg.rounds>27:return "贯星矛最多携带 27 发"
	if cfg.target == "B014" and cfg.health > 0 and cfg.health < 7: return "B014 需要至少 7 点生命或 0（默认）"
	if cfg.cover and cfg.distance < 3.5: return "掩体至少需要 3.5 格间距"
	for event in cfg.events:
		if event.frame > cfg.seconds * 60: return "道具使用帧超出本轮时长"
	return ""

static func profile(c: Dictionary) -> Dictionary:
	var state := {}
	Arsenal.fit(state, c.weapon, c.parts, c.level)
	Arsenal.Gems.fixture(state,c.weapon,c.get("gems",[]))
	return Arsenal.profile(state, c.weapon, c.tuning, c.get("alternate",false))

static func _axis_error(axis: Variant, allowed: Array) -> String:
	if not axis is Array or axis.is_empty() or axis.size() > MAX_RUNS:
		return "需要 1 到 %d 项" % MAX_RUNS
	for item in axis:
		if not item is Dictionary: return "每项应为对象"
		var err := _unknown(item, allowed)
		if err: return err
		var row: Dictionary = item.duplicate()
		if row.has("name"):
			if not row.name is String or row.name.length() > 80: return "名称需为短文本"
			row.erase("name")
		err = _profile_error(row)
		if err: return err
	return ""

## Batch files are a Cartesian product with a paired stationary control.
## No partial run on validation failure; this matters for automated searches.
static func plan(spec: Dictionary) -> Dictionary:
	var err := _unknown(spec, ["base", "builds", "scenarios", "seeds", "control", "trace"])
	if err: return {"error": err}
	var base: Variant = spec.get("base", {})
	if not base is Dictionary: return {"error": "base 应为对象"}
	err = _profile_error(base)
	if err: return {"error": "base " + err}
	var builds: Variant = spec.get("builds", [{}])
	var arenas: Variant = spec.get("scenarios", [{}])
	var seeds: Variant = spec.get("seeds", [base.get("seed", 42)])
	err = _axis_error(builds, LOADOUT)
	if err: return {"error": "builds " + err}
	err = _axis_error(arenas, ARENA)
	if err: return {"error": "scenarios " + err}
	if not seeds is Array or seeds.is_empty(): return {"error": "seeds 应为非空数组"}
	if not spec.get("control", true) is bool or not spec.get("trace", false) is bool:
		return {"error": "control/trace 应为布尔值"}
	var n := 2 if spec.get("control", true) else 1
	if seeds.size() * builds.size() * arenas.size() * n > MAX_RUNS:
		return {"error": "含对照组至多 %d 轮，请拆分配置" % MAX_RUNS}
	var runs := []
	var ticks := 0
	for seed_id in seeds:
		if not _number(seed_id, LIMITS.seed): return {"error": "seed 超出范围"}
		for ai in arenas.size():
			for bi in builds.size():
				var cfg := merged(merged(merged(DEFAULT, base), arenas[ai]), builds[bi])
				cfg.seed = int(seed_id)
				if not base.has("pilot") and not arenas[ai].has("pilot"): cfg.pilot = "chase"
				if cfg.pilot == "manual": return {"error": "批测中请用自动策略或 idle"}
				err = validate(cfg)
				if err: return {"error": "scenarios[%d] builds[%d] %s" % [ai, bi, err]}
				for idx in n:
					var entry := resolve(cfg)
					if idx == 1:
						entry.still = true
						entry.pilot = "hold"
					ticks += entry.seconds * 60
					if ticks > MAX_TICKS: return {"error": "预计超过 %d 帧，请拆分配置" % MAX_TICKS}
					runs.append({"build": bi, "scenario": ai, "build_name": builds[bi].get("name", cfg.weapon),
						"scenario_name": arenas[ai].get("name", cfg.target), "control": idx == 1,
						"config": entry})
	return {"runs": runs, "trace": spec.get("trace", false)}
