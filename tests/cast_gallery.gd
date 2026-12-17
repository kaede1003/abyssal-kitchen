extends Node2D
## Run with godot res://tests/cast_gallery.tscn to inspect every pose.
const Cast = preload("res://game/art/cast.gd")
const Icons = preload("res://game/art/cast_icons.gd")
const CHEF := ["idle", "walk", "jump", "climb", "dig", "shoot", "shoot", "hurt", "cook"]
const GUESTS := ["moss", "mole", "slug", "lamp", "jelly", "merchant", "pilot", "guard", "cook", "robot"]
const GUEST_ACTIONS := ["idle", "walk", "sit", "eat", "mad"]
const BEASTS := ["crab", "bat", "slime", "golem", "boss"]
const BEAST_ACTIONS := ["idle", "walk", "windup", "strike", "hurt"]

var age := 0.0
var mode := 0
var frozen := false
var facing := 1


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--gallery="):
			mode = int(arg.get_slice("=", 1))
		if arg.begins_with("--cast-time="):
			age = float(arg.get_slice("=", 1))
			frozen = true
		if arg == "--mirror":
			facing = -1
		if arg.begins_with("--write-cast="):
			await RenderingServer.frame_post_draw
			var path := arg.trim_prefix("--write-cast=")
			var err := get_viewport().get_texture().get_image().save_png(path)
			get_tree().quit(err)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				frozen = not frozen
			KEY_LEFT:
				mode = posmod(mode - 1, 3)
			KEY_RIGHT:
				mode = posmod(mode + 1, 3)
			KEY_F:
				facing = -facing
			KEY_ESCAPE:
				get_tree().quit()


func _process(delta: float) -> void:
	if not frozen:
		age += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 480, 270), Color("172339"))
	match mode:
		0:
			var ids := Icons.DATA.keys()
			for i in ids.size():
				var center := Vector2(22 + (i % 11) * 43, 22 + floorf(i / 11.0) * 40)
				draw_rect(Rect2(center - Vector2(18, 18), Vector2(36, 36)), Color("263651") if i % 2 else Color("475c75"))
				Cast.item(self, center, ids[i], 2.0)
			for i in CHEF.size():
				var gear := "blade" if i == 5 else ("pulse" if i == 6 else "drill")
				Cast.chef(self, Vector2(20 + i * 52, 260), age, facing, CHEF[i], gear, 2.0)
		1:
			for row in GUEST_ACTIONS.size():
				for col in GUESTS.size():
					var p := Vector2(21 + 48 * col, 50 + 54 * row)
					draw_rect(Rect2(p + Vector2(-15, -2), Vector2(30, 3)), Color("0e1629"))
					Cast.guest(self, p, age, GUESTS[col], facing, GUEST_ACTIONS[row], 1.75)
		2:
			for row in BEAST_ACTIONS.size():
				for col in BEASTS.size():
					var p := Vector2(40 + 89 * col, 49 + 54 * row)
					draw_rect(Rect2(p + Vector2(-15, -2), Vector2(30, 3)), Color("0e1629"))
					Cast.beast(self, p, age, BEASTS[col], facing, BEAST_ACTIONS[row], 1.15 if col == 4 else 2.0)
