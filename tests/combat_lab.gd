extends Control
const Batch = preload("res://tests/combat_lab/batch.gd")
const Deck = preload("res://tests/combat_lab/deck.gd")
const Rules = preload("res://tests/combat_lab/config.gd")

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	Game.test_mode = true
	Game.playing = false
	call_deferred("_start")

func _start() -> void:
	var opts := Batch.flags(OS.get_cmdline_user_args())
	if opts.has("error"):
		_error(opts.error)
		return
	if opts.has("--help"):
		print("res://tests/combat_lab.tscn -- [--batch] [--config=file.json] [--seeds=42,43] [--weapons=blade,pulse] [--targets=golem,B014] [--trace] [--no-control] [--out=report.json]")
		get_tree().quit()
		return
	var input := Batch.read_spec(opts)
	if input.has("error"):
		_error(input.error)
		return
	if opts.has("--batch") or DisplayServer.get_name() == "headless":
		var report := Batch.run(self, input.data)
		if not report.has("error") and report.get("schema") != Batch.VERSION:
			_error("无法构建批测报告，请检查工程脚本错误")
			return
		if not report.has("error") and opts.has("--out"):
			var err := Batch.save(opts["--out"], report)
			if err: report = {"error": err}
		if report.has("error"):
			_error(report.error)
			return
		print("COMBAT_LAB_JSON " + JSON.stringify(report))
		get_tree().quit()
		return

	var initial := Deck.initial(input.data)
	if initial.has("error"):
		_error(initial.error)
		return
	if opts.has("--screenshot"): Sound.set_levels(0, 0, 0)
	else: Game.apply_levels()
	var lab := Deck.new()
	lab.size = size
	add_child(lab)
	lab.build(initial.cfg)
	if initial.get("matrix", false): lab.notify("已载入矩阵首轮")
	if opts.has("--screenshot"):
		lab.outlines = opts.has("--outlines")
		if opts.has("--tab"): lab._panel.jump_to(int(opts["--tab"]))
		if opts.has("--frame"):
			for i in int(opts["--frame"]):
				if lab.trial.outcome: break
				lab._tick()
			lab.redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var error := get_viewport().get_texture().get_image().save_png(opts["--screenshot"])
		if error != OK:
			_error("无法保存预览图")
			return
		get_tree().quit()

func _error(message: String) -> void:
	printerr("COMBAT_LAB_ERROR " + JSON.stringify({"error": message}))
	get_tree().quit(2)
