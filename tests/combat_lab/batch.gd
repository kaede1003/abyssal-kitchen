extends RefCounted
const Rules = preload("res://tests/combat_lab/config.gd")
const Trial = preload("res://tests/combat_lab/trial.gd")
const VERSION := "combat-lab/1"

static func parse_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file: return {"error": "无法读取 %s" % path}
	if file.get_length() > 2 * 1024 * 1024: return {"error": "配置超过 2 MiB"}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return {"error": "JSON 第 %d 行 %s" % [parser.get_error_line(), parser.get_error_message()]}
	if not parser.data is Dictionary: return {"error": "配置根节点应为对象"}
	return {"data": parser.data}

static func save(path: String, data: Dictionary) -> String:
	if not path.to_lower().ends_with(".json"):
		return "只写入 .json 文件"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file: return "无法写入 %s" % path
	file.store_string(JSON.stringify(data, "\t") + "\n")
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return "" if ok else "写入失败 %s" % path

static func flags(args: PackedStringArray) -> Dictionary:
	var opts := {}
	for arg in args:
		var pair := arg.split("=", true, 1)
		var switch: String = pair[0]
		if switch in opts: return {"error": "参数重复 %s" % switch}
		if switch in ["--batch", "--trace", "--no-control", "--help", "--outlines"]:
			if pair.size() != 1: return {"error": "开关无需值 %s" % switch}
			opts[switch] = true
		elif switch in ["--config", "--out", "--seeds", "--weapons", "--targets", "--screenshot", "--frame", "--tab"]:
			if pair.size() != 2 or pair[1].is_empty(): return {"error": "%s 缺少值" % switch}
			if switch in ["--frame", "--tab"]:
				var limit := 3 if switch == "--tab" else 18000
				if not pair[1].is_valid_int() or int(pair[1]) < 0 or int(pair[1]) > limit:
					return {"error": "%s 取值非法" % switch}
			opts[switch] = pair[1]
		else:
			return {"error": "未知参数 %s" % switch}
	if opts.has("--out") and opts.get("--config", "") != "":
		var a := ProjectSettings.globalize_path(opts["--out"]).simplify_path()
		var b := ProjectSettings.globalize_path(opts["--config"]).simplify_path()
		if a == b: return {"error": "输入与输出应使用不同文件"}
	return opts

static func read_spec(opts: Dictionary) -> Dictionary:
	var data := {}
	if opts.has("--config"):
		var result := parse_file(opts["--config"])
		if result.has("error"): return result
		data = result.data
		# A single resolved row can be replayed as a flat config.
		if not data.is_empty() and not data.has("base") and Rules.DEFAULT.has(data.keys()[0]):
			data = {"base": data}
	if opts.has("--trace"): data.trace = true
	if opts.has("--no-control"): data.control = false
	if opts.has("--seeds"):
		data.seeds = []
		for value in opts["--seeds"].split(","):
			if not value.is_valid_int(): return {"error": "seed 应为整数"}
			data.seeds.append(value.to_int())
	if opts.has("--weapons"):
		data.builds = []
		for weapon in opts["--weapons"].split(","): data.builds.append({"weapon": weapon})
	if opts.has("--targets"):
		data.scenarios = []
		for target in opts["--targets"].split(","): data.scenarios.append({"target": target})
	return {"data": data}

static func operate(parent: Node, cfg: Dictionary, trace := false) -> Dictionary:
	var scene := Trial.new()
	scene.configure(cfg, trace)
	scene.visible = false
	parent.add_child(scene)
	for _index in scene.cfg.seconds * 60:
		scene.step()
		if scene.outcome: break
	var result := scene.result()
	parent.remove_child(scene)
	scene.free()
	return result

static func _summary(runs: Array) -> Array:
	var groups := {}
	for row in runs:
		var key := "%d/%d/%d" % [row.scenario, row.build, int(row.control)]
		if not groups.has(key):
			groups[key] = {"scenario": row.scenario, "build": row.build, "control": row.control,
				"n": 0, "clears": 0, "deaths": 0, "mean_dps": 0.0,
				"mean_ttk_on_clear": 0.0, "mean_hp_lost": 0.0, "mean_plates": 0.0}
		var g: Dictionary = groups[key]
		var r: Dictionary = row.metrics
		g.n += 1
		g.mean_dps += r.dps
		g.mean_hp_lost += r.hp_lost
		g.mean_plates += r.broken_plates
		if r.outcome == "clear":
			g.clears += 1
			g.mean_ttk_on_clear += r.ttk
		if r.outcome == "dead": g.deaths += 1
	for g in groups.values():
		for k in ["mean_dps", "mean_hp_lost", "mean_plates"]:
			g[k] = snappedf(g[k] / g.n, .001)
		g.mean_ttk_on_clear = snappedf(g.mean_ttk_on_clear / g.clears, .001) if g.clears > 0 else null
	return groups.values()

static func run(parent: Node, spec: Dictionary) -> Dictionary:
	var plan := Rules.plan(spec)
	if plan.has("error"): return plan
	Sound.set_levels(0, 0, 0)
	for row in plan.runs:
		row.metrics = operate(parent, row.config, plan.trace)
		var r: Dictionary = row.metrics
		if r.get("outcome", "running") == "running" or r.damage + r.target_left != r.target_start:
			return {"error": "战斗异常中断或生命变化未记全，拒绝输出无效结果"}
	return {"schema": VERSION, "hz": 60, "runs": plan.runs, "summary": _summary(plan.runs)}
