extends Node2D
## Review the actual runtime rigs. Left/right browse, Space pauses, F mirrors.
## godot --resolution 1920x1080 res://tests/cast_plates.tscn -- --cast-out=/path

const Cast = preload("res://game/art/cast.gd")
const FONT = preload("res://game/assets/fonts/NotoSC-Bold.otf")
const PAGES := ["01-chef", "02-diners", "03-beasts", "04-inventory", "05-tools"]
const CREAM := Color("fff1d5")
const AMBER := Color("ffc363")
const MINT := Color("6ee6c2")
const BLUE := Color("79cffa")
const SALMON := Color("ff8876")
const LINE := Color("35435e")
const DINERS := [
	["mole", "矿工阿砾"], ["moss", "叶尾小青"], ["slug", "慢慢"],
	["pilot", "飞行员啾啾"], ["jelly", "水母露露"], ["lamp", "夜航灯鱼"],
	["robot", "邮差七号"], ["merchant", "灰帽商人"], ["guard", "保安"], ["cook", "厨师"],
]
const FOOD := [
	["招牌料理", AMBER, ["soup", "灯菇汤"], ["grill", "炙烤岩蟹"], ["skewer", "星椒蟹串"], ["rice", "银鳗釜饭"], ["feast", "地心盛宴"], ["bread", "应急烤饼"]],
	["厨房原料", MINT, ["cap", "灯菇"], ["meat", "蟹肉"], ["spice", "星椒"], ["eel", "银鳗"], ["yeast", "星酵"]],
	["地下发现", BLUE, ["stone", "岩板"], ["ore", "铜矿"], ["crystal", "蓝晶"], ["relic", "遗物"], ["chip", "模组"], ["core", "地心焰"]],
	["随行物资", SALMON, ["med", "医疗包"], ["air", "氧气罐"], ["bomb", "爆破弹"], ["coin", "星币"], ["fuel", "燃料"]],
]
const TOOLS := [
	["勘探装备", AMBER, ["drill", "冲击钻"], ["blade", "热能刃"], ["pulse", "脉冲枪"], ["pack", "折叠背包"], ["armor", "勘探服"], ["rope", "牵引绳"], ["oxygen", "氧气瓶"]],
	["餐厅经营", MINT, ["hangar", "机库"], ["stove", "炉灶"], ["seats", "餐位"], ["guard", "保安"], ["cook", "厨师"], ["dinner", "开餐"], ["shuttle", "接驳艇"]],
	["状态提示", BLUE, ["heart", "生命"], ["bell", "提醒"], ["signal", "信号"], ["star", "声望"], ["ship", "飞船"], ["achievement", "成就"], ["sun", "白天"], ["moon", "夜晚"]],
	["操作导航", SALMON, ["map", "地图"], ["compass", "导航"], ["journal", "日志"], ["repair", "维修"], ["arrow", "前进"], ["speaker", "音量"], ["options", "设置"]],
]

var page := 0
var time := 0.0
var paused := false
var direction := 1


func _ready() -> void:
	get_window().content_scale_size = Vector2i(1920, 1080)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--plate="):
			page = clampi(int(argument.get_slice("=", 1)), 0, PAGES.size() - 1)
		if argument.begins_with("--cast-out="):
			paused = true
			var target := argument.trim_prefix("--cast-out=")
			if DirAccess.make_dir_recursive_absolute(target) != OK:
				push_error("Cannot create the chosen plate output directory")
				get_tree().quit(1)
				return
			for i in PAGES.size():
				page = i
				queue_redraw()
				await RenderingServer.frame_post_draw
				var picture := get_viewport().get_texture().get_image()
				if picture.get_size() != Vector2i(1920, 1080) or picture.save_png(target.path_join(PAGES[i] + ".png")) != OK:
					get_tree().quit(1)
					return
			get_tree().quit()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				paused = not paused
			KEY_LEFT:
				page = posmod(page - 1, PAGES.size())
			KEY_RIGHT:
				page = posmod(page + 1, PAGES.size())
			KEY_F:
				direction = -direction
			KEY_ESCAPE:
				get_tree().quit()
		queue_redraw()


func _process(delta: float) -> void:
	if not paused:
		time += delta
		if page < 3:
			queue_redraw()


func _text(value: String, x: float, y: float, size := 34, color := CREAM) -> void:
	draw_string(FONT, Vector2(x - 250, y), value, HORIZONTAL_ALIGNMENT_CENTER, 500, size, color)


func _rule(y: int, start := 60, width := 1800) -> void:
	draw_rect(Rect2(start, y, width, 2), LINE)


func _shadow(x: int, y: int, w: int, depth := 8) -> void:
	draw_rect(Rect2(x - w * 0.45, y - depth * 0.75, w * 0.9, depth * 1.75), Color("0c1324"))
	draw_rect(Rect2(x - w * 0.5, y - depth * 0.5, w, depth), Color("0c1324"))


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), Color("152138"))
	match page:
		0:
			_explorer()
		1:
			_guests()
		2:
			_fauna()
		3:
			_icons(FOOD)
		4:
			_icons(TOOLS)


func _explorer() -> void:
	draw_rect(Rect2(0, 0, 706, 1080), Color("1d2b43"))
	for x in range(34, 690, 42):
		for y in range(34, 1070, 42):
			draw_rect(Rect2(x, y, 3, 3), Color("364661"))
	_shadow(320, 711, 410, 22)
	Cast.chef(self, Vector2(293, 710), time + 0.14, direction, "idle", "drill", 21)
	_text("飞船主厨", 353, 833, 52)
	for i in 3:
		Cast.item(self, Vector2(223 + i * 130, 935), ["drill", "blade", "pulse"][i], 7)
	var poses := [
		["walk", "none", 0.36, "行走"], ["jump", "none", 0.2, "跳跃"],
		["climb", "none", 0.49, "攀绳"], ["dig", "drill", 0.31, "凿岩"],
		["shoot", "blade", 0.29, "挥刃"], ["shoot", "pulse", 0.4, "射击"],
		["hurt", "none", 0.61, "受击"], ["cook", "none", 0.62, "翻锅"],
	]
	_rule(540, 766, 1094)
	for i in poses.size():
		var pose: Array = poses[i]
		var x: int = 875 + (i % 4) * 290
		var floor_y: int = 382 + floori(i / 4.0) * 460
		var y := floor_y
		var action: String = pose[0]
		if i == 1:
			var u := minf(1.0, fposmod(time + 0.4, 1.2) / 0.8)
			y -= roundi(48.0 * 4.0 * u * (1.0 - u))
			if u == 1.0:
				action = "idle"
		if i == 2:
			y -= 48
		var feet := Vector2(x - (27 if i in [3, 4, 5, 7] else 0), y)
		_shadow(x, floor_y, 154)
		if i == 2:
			draw_rect(Rect2(x - 51, floor_y - 287, 9, 178), AMBER)
			for j in 6:
				var stripe := fposmod(8 + j * 27 + time * 64, 162.0)
				draw_rect(Rect2(x - 51, floor_y - 287 + stripe, 9, 7), CREAM)
		Cast.chef(self, feet, time + float(pose[2]), direction, action, pose[1], 8.0)
		_text(pose[3], x, floor_y + 76, 35)


func _guests() -> void:
	for i in DINERS.size():
		var x := 232 + (i % 5) * 364
		var y := 304 + floori(i / 5.0) * 373
		_shadow(x, y, 189)
		Cast.guest(self, Vector2(x, y), time + 0.38, DINERS[i][0], direction, "idle", 10.0)
		_text(DINERS[i][1], x, y + 71, 35)
	_rule(804)
	var poses := [["walk", "进店"], ["sit", "落座"], ["eat", "用餐"], ["mad", "发火"], ["cook", "帮厨"]]
	for i in poses.size():
		var x := 232 + i * 364
		_shadow(x, 1010, 126)
		Cast.guest(self, Vector2(x, 1010), time + (0.43 if i == 0 else 0.19), ["pilot", "slug", "mole", "moss", "cook"][i], direction, poses[i][0], 6.0)
		_text(poses[i][1], x, 1057, 29, MINT)


func _fauna() -> void:
	var names := [["crab", "岩蟹"], ["bat", "晶翼蝠"], ["slime", "沼团"], ["golem", "熔岩傀儡"]]
	for i in names.size():
		var x := 276 + 456 * i
		_shadow(x, 293, 223)
		Cast.beast(self, Vector2(x, 293), time + 0.36, names[i][0], direction, "idle", 12.0)
		_text(names[i][1], x, 365, 38)
	_rule(419)
	for i in 3:
		var x := 345 + i * 615
		_shadow(x, 920, 390, 18)
		Cast.beast(self, Vector2(x, 920), time + 0.24, "boss", direction, ["idle", "windup", "strike"][i], 10.0)
		_text(["古门守卫", "蓄力", "发射"][i], x, 1008, 40, [CREAM, MINT, AMBER][i])


func _icons(rows: Array) -> void:
	for row in rows.size():
		var entries: Array = rows[row]
		var count := entries.size() - 2
		var color: Color = entries[1]
		var y := 126 + row * 262
		if row:
			_rule(y - 111)
		draw_rect(Rect2(68, y - 14, 9, 37), color)
		_text(entries[0], 177, y + 17, 34, color)
		for i in count:
			var x := roundi(302.0 + (i + 0.5) * (1550.0 / count))
			Cast.item(self, Vector2(x, y - 13), entries[i + 2][0], 12 if count < 7 else 11)
			_text(entries[i + 2][1], x, y + 107, 32)
