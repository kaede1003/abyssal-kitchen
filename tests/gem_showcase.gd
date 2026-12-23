extends Node
## Gem showcase reel. Every clip mounts the combat-lab fixture (a real
## Expedition with the production weapon, gem, damage and VFX code) and
## lets the auto pilot fire at a row of frozen targets. Captions name the
## weapon and gems. Record deterministically with Godot's movie maker:
##   godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     --write-movie /tmp/gem_showcase/raw.avi res://tests/gem_showcase.tscn
## User args: --only=A-B (clip index range), --shots=dir (save one PNG per clip).
const Trial = preload("res://tests/combat_lab/trial.gd")
const Rules = preload("res://tests/combat_lab/config.gd")
const Arsenal = preload("res://game/world/arsenal.gd")
const Gems = preload("res://game/world/gems.gd")
const UI = preload("res://game/ui/ui.gd")
const FPS := 30
const TICKS_PER_FRAME := 2 # Logic stays at the native 60 Hz.
const CARD_FRAMES := 42
const INTRO_FRAMES := 75
const OUTRO_FRAMES := 60

var clips: Array = []
var index := -1
var trial: Trial
var caption: Control
var clip: Dictionary
var frame_in_clip := 0
var clip_frames := 0
var card_left := 0
var empty_ticks := 0
var intro_left := INTRO_FRAMES
var outro_left := -1
var first := 0
var last := 9999
var shots_dir := ""
var total_frames := 0
var gem_seen := {}


func _ready() -> void:
	Game.test_mode = true
	Game.playing = false
	Game.settings.motion = true
	Sound.set_levels(0, 0, 0)
	if L10n.current != "zh_CN": L10n._activate("zh_CN")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			var span := arg.trim_prefix("--only=").split("-")
			first = int(span[0])
			last = int(span[span.size() - 1])
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots_dir)
	_build_clips()
	last = mini(last, clips.size() - 1)
	for c in clips:
		for g in c.gems: gem_seen[g] = true
	var missing: Array = []
	for g in Gems.all_ids():
		if not gem_seen.has(g): missing.append(g)
	print("GEM_SHOWCASE clips ", clips.size(), " gems covered ", gem_seen.size(), "/", Gems.all_ids().size(), " missing ", missing)
	caption = Control.new()
	caption.size = Vector2(1440, 810)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.z_index = 100
	caption.draw.connect(_paint)
	add_child(caption)
	if first > 0: intro_left = 0
	index = first - 1
	_next_clip()


# ---------------------------------------------------------------- playlist

func _c(chapter: String, weapon: String, gems: Array, extra := {}) -> void:
	var entry := {"chapter": chapter, "weapon": weapon, "gems": gems, "alternate": false,
		"target": "crab", "count": 5, "distance": 4.0, "seconds": 3.0, "hp_pct": 100,
		"air_pct": 100, "kill": 1.0, "jump": false, "cover": false}
	entry.merge(extra, true)
	if weapon == "blade" and not extra.has("distance"): entry.distance = 2.5
	clips.append(entry)


func _build_clips() -> void:
	# Chapter 1: trajectory gems, solo.
	var t := "traj"
	_c(t, "pulse", ["twin_fork"])
	_c(t, "pulse", ["tri_fan"], {"target": "slime"})
	_c(t, "lance", ["seeker_eye"], {"target": "golem", "count": 4, "distance": 7.0})
	_c(t, "pulse", ["boomerang_jade"], {"target": "mole"})
	_c(t, "lance", ["ricochet_opal"], {"count": 4, "distance": 6.0})
	_c(t, "lance", ["drill_quartz"], {"target": "golem", "distance": 5.0})
	_c(t, "scatter", ["giant_ruby"], {"distance": 2.5, "target": "slime"})
	_c(t, "pulse", ["rapid_shard"], {"target": "mole"})
	_c(t, "scatter", ["mortar_basalt"], {"distance": 2.5})
	_c(t, "arc", ["sine_serpent"], {"target": "slime"})
	_c(t, "blade", ["orbit_pearl"])
	_c(t, "blade", ["backfire_arrow"], {"target": "mole"})
	_c(t, "lance", ["rocket_flame"], {"distance": 7.0, "count": 4})
	_c(t, "scatter", ["hover_mine"], {"distance": 2.5, "target": "mole"})
	_c(t, "arc", ["beam_prism"], {"target": "golem", "count": 4})
	_c(t, "lance", ["phase_ghost"], {"cover": true, "distance": 6.0, "count": 4, "target": "golem"})
	# Chapter 2: elemental and status gems, solo.
	var e := "elem"
	_c(e, "scatter", ["ember"], {"distance": 2.0, "target": "slime"})
	_c(e, "lance", ["frost"], {"distance": 6.0, "count": 4})
	_c(e, "arc", ["storm"], {"target": "mole"})
	_c(e, "pulse", ["venom_beryl"], {"target": "slime"})
	_c(e, "lance", ["gravity_onyx"], {"distance": 5.0, "target": "golem", "count": 4})
	_c(e, "blade", ["quake_topaz"], {"target": "golem", "count": 3})
	_c(e, "pulse", ["shatter_ice"])
	_c(e, "scatter", ["lava_core"], {"distance": 2.5, "target": "golem", "count": 4})
	_c(e, "arc", ["spore_jade"], {"target": "slime"})
	_c(e, "pulse", ["solar_flare"], {"target": "mole"})
	_c(e, "lance", ["plasma_core"], {"distance": 6.0, "target": "golem", "count": 4})
	_c(e, "arc", ["abyss_curse"], {"target": "mole"})
	_c(e, "scatter", ["oil_amber"], {"distance": 2.5})
	_c(e, "arc", ["static_cage"], {"target": "golem", "count": 4})
	_c(e, "pulse", ["crystal_rose"], {"target": "slime"})
	_c(e, "lance", ["rift"], {"distance": 6.0, "count": 4, "kill": 1.4})
	# Chapter 3: triggers. They modify the gem that follows, so each is
	# shown driving an element or summon payload.
	var g := "trig"
	_c(g, "pulse", ["hit_spark", "storm"], {"target": "mole"})
	_c(g, "scatter", ["kill_bloom", "ember"], {"distance": 2.5, "kill": .55})
	_c(g, "lance", ["bounce_ring", "frost"], {"distance": 6.0, "count": 4})
	_c(g, "arc", ["expire_nova", "crystal_rose"], {"target": "slime"})
	_c(g, "pulse", ["double_cast", "venom_beryl"], {"target": "golem", "count": 4})
	_c(g, "arc", ["triple_crown", "static_cage"], {"target": "mole"})
	_c(g, "pulse", ["echo", "storm"], {"target": "golem", "count": 4})
	_c(g, "scatter", ["crit_surge", "lava_core"], {"distance": 2.5, "target": "slime"})
	_c(g, "blade", ["berserk_heart", "ember"], {"hp_pct": 45, "target": "golem", "count": 3})
	_c(g, "scatter", ["close_anvil", "quake_topaz"], {"distance": 2.0, "target": "mole"})
	_c(g, "lance", ["sniper_lens", "plasma_core"], {"distance": 8.0, "count": 4, "target": "golem"})
	_c(g, "pulse", ["dual_bar", "solar_flare"])
	_c(g, "arc", ["triad_core", "gravity_onyx"], {"target": "golem", "count": 4})
	_c(g, "pulse", ["dash_wing", "shatter_ice"], {"jump": true, "target": "slime"})
	_c(g, "blade", ["parry_crest", "frost"], {"target": "mole", "count": 3})
	_c(g, "arc", ["chain_amp", "storm"], {"target": "mole"})
	# Chapter 4: summons, utility and chef economy gems, solo.
	var o := "eco"
	_c(o, "pulse", ["drone_core"], {"target": "mole"})
	_c(o, "arc", ["firefly_lantern"], {"target": "slime"})
	_c(o, "blade", ["vine"], {"hp_pct": 45, "target": "golem", "count": 3})
	_c(o, "pulse", ["aegis_shield"], {"hp_pct": 50})
	_c(o, "scatter", ["aqua_pearl"], {"distance": 2.5, "air_pct": 40, "target": "slime"})
	_c(o, "lance", ["ore_magnet"], {"distance": 6.0, "count": 4, "kill": .5})
	_c(o, "scatter", ["chef_truffle"], {"distance": 2.5, "kill": .45})
	_c(o, "pulse", ["midas_coin"], {"kill": .45, "target": "mole"})
	_c(o, "lance", ["blast_dynamite"], {"distance": 6.0, "count": 4, "target": "golem"})
	_c(o, "arc", ["sun_flare"], {"target": "slime"})
	_c(o, "lance", ["chrono_glass"], {"distance": 6.0, "count": 4, "target": "golem"})
	_c(o, "pulse", ["holo_decoy"], {"target": "mole"})
	_c(o, "scatter", ["meteor_garnet"], {"distance": 2.5, "target": "golem", "count": 4})
	_c(o, "blade", ["heal_spore"], {"hp_pct": 45, "kill": .45, "count": 3})
	_c(o, "pulse", ["fuel_amber"], {"jump": true, "target": "slime"})
	_c(o, "arc", ["chaos_prism"], {"target": "golem", "count": 4, "seconds": 3.6})
	# Chapter 5: multi-gem builds that fill each weapon's sockets.
	var m := "combo"
	var long := {"seconds": 4.0}
	_c(m, "blade", ["double_cast", "quake_topaz", "meteor_garnet"], long.merged({"target": "golem", "count": 3}))
	_c(m, "blade", ["parry_crest", "frost", "shatter_ice"], long.merged({"count": 3, "target": "mole"}))
	_c(m, "pulse", ["tri_fan", "seeker_eye", "hit_spark", "storm"], long.merged({"target": "mole"}))
	_c(m, "pulse", ["twin_fork", "venom_beryl", "spore_jade", "chain_amp"], long.merged({"target": "slime"}))
	_c(m, "pulse", ["giant_ruby", "plasma_core", "crystal_rose"], long.merged({"alternate": true, "target": "golem", "count": 4}))
	_c(m, "scatter", ["giant_ruby", "oil_amber", "ember"], long.merged({"distance": 2.0, "target": "slime"}))
	_c(m, "scatter", ["mortar_basalt", "lava_core", "meteor_garnet"], long.merged({"alternate": true, "distance": 4.0, "target": "golem", "count": 4}))
	_c(m, "lance", ["phase_ghost", "drill_quartz", "gravity_onyx", "rift"], long.merged({"cover": true, "distance": 6.0, "count": 4, "kill": 1.4}))
	_c(m, "lance", ["sniper_lens", "triad_core", "abyss_curse", "beam_prism"], long.merged({"distance": 8.0, "target": "golem", "count": 4}))
	_c(m, "arc", ["triple_crown", "storm", "static_cage", "firefly_lantern", "chain_amp"], long.merged({"target": "mole"}))
	_c(m, "arc", ["hit_spark", "echo", "crystal_rose", "chrono_glass", "chaos_prism"], long.merged({"alternate": true, "target": "golem", "count": 4}))
	_c(m, "pulse", ["kill_bloom", "midas_coin", "chef_truffle", "heal_spore"], long.merged({"kill": .45, "hp_pct": 60}))


# ---------------------------------------------------------------- clip runner

func _config(c: Dictionary) -> Dictionary:
	var cfg := {"seed": 42, "seconds": 300, "pilot": "chase" if c.weapon == "blade" else "hold",
		"weapon": c.weapon, "level": 3, "parts": [], "gems": c.gems.duplicate(),
		"alternate": c.alternate, "target": c.target, "count": c.count, "distance": c.distance,
		"still": true, "cover": c.cover, "hp_pct": c.hp_pct, "air_pct": c.air_pct,
		"supplies": {"med": 0, "air": 0, "bomb": 0}, "rounds": -1,
		"fx": {"numbers": true, "shake": 1.0, "sparks": 1.4, "beam_width": 1.15, "duration": 1.25}}
	var gun := Rules.profile(Rules.resolve(cfg))
	var pellets: float = gun.count if c.weapon == "scatter" and not c.alternate else 1.0
	var dps: float = gun.power * pellets / maxf(.05, gun.cooldown)
	if c.weapon == "lance": dps *= .62
	if c.weapon == "arc": dps *= 1.4
	cfg.health = clampi(roundi(dps * 1.05 * float(c.kill)), 8, 5000)
	return cfg


func _next_clip() -> void:
	if is_instance_valid(trial):
		remove_child(trial)
		trial.free()
	index += 1
	if index > last:
		outro_left = OUTRO_FRAMES
		return
	var previous: String = clip.get("chapter", "")
	clip = clips[index]
	var cfg := _config(clip)
	var err := Rules.validate(cfg.merged({"gems": []}))
	if err: push_error("Clip %d invalid: %s" % [index, err])
	trial = Trial.new()
	trial.configure(cfg)
	add_child(trial)
	move_child(trial, 0)
	if not trial.cfg.gems == clip.gems or Gems.installed(Game.s, clip.weapon) != clip.gems:
		push_error("Clip %d gems not socketed: %s" % [index, Gems.installed(Game.s, clip.weapon)])
	frame_in_clip = 0
	empty_ticks = 0
	clip_frames = roundi(float(clip.seconds) * FPS)
	card_left = CARD_FRAMES if clip.chapter != previous else 0
	print("CLIP %02d %s %s %s hp %d" % [index, clip.weapon, "alt" if clip.alternate else "", clip.gems, cfg.health])


func _tick_trial() -> void:
	var t := trial
	t.frame += 1
	if t.fauna.mobs.is_empty():
		empty_ticks += 1
		if empty_ticks >= 26:
			empty_ticks = 0
			t._spawn()
	var keys: Dictionary = t._auto()
	if clip.jump and t.grounded and t.frame % 44 == 10: t._jump_buffer = .14
	t.jet_held = false
	t.advance(1.0 / 60.0, keys.get("steer", 0), false, false, Vector2.ZERO,
		keys.get("shot", Vector2.ZERO), keys.get("assist", false))
	if t.hp <= 1.0: t.hp = t.hp_max * .5
	if t.card == "death": t.card = ""


func _process(_delta: float) -> void:
	total_frames += 1
	if outro_left >= 0:
		outro_left -= 1
		caption.queue_redraw()
		if outro_left <= 0:
			print("GEM_SHOWCASE done frames ", total_frames, " seconds ", snappedf(total_frames / float(FPS), .01))
			get_tree().quit()
		return
	if intro_left > 0:
		intro_left -= 1
	elif card_left > 0:
		card_left -= 1
	else:
		for i in TICKS_PER_FRAME: _tick_trial()
		frame_in_clip += 1
		if not shots_dir.is_empty() and frame_in_clip == clip_frames * 2 / 3:
			_snap.call_deferred(index)
		if frame_in_clip >= clip_frames:
			_next_clip()
	caption.queue_redraw()


func _snap(i: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join("clip_%02d.png" % i))


# ---------------------------------------------------------------- captions

const INK := Color("0b1626")
const CREAM := Color("fff4dc")
const DIM := Color("b9cfe0")
const CHAPTERS := {
	"traj": ["第 1 章", "弹道形态", "16 枚 · 改变弹丸飞行与形态"],
	"elem": ["第 2 章", "元素异常", "16 枚 · 命中附加元素与异常状态"],
	"trig": ["第 3 章", "触发连携", "16 枚 · 触发宝石驱动其后的效果宝石"],
	"eco": ["第 4 章", "召唤生态", "16 枚 · 召唤、续航与深渊大厨经济"],
	"combo": ["第 5 章", "满孔组合", "按镶嵌顺序从左到右编译整条法术链"],
}


func _tone(chapter: String) -> Color:
	return Gems.CAT_COLORS.get(chapter, Color("ff9ee8"))


func _text(c: CanvasItem, pos: Vector2, s: String, fs: int, col: Color, width := -1.0,
		align := HORIZONTAL_ALIGNMENT_LEFT, outline := 5) -> void:
	c.draw_string_outline(UI.FONT, pos.round(), s, align, width, fs, outline, Color(0.02, 0.04, 0.09, .9 * col.a))
	c.draw_string(UI.FONT, pos.round(), s, align, width, fs, col)


func _width(s: String, fs: int) -> float:
	return UI.FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


func _panel(c: CanvasItem, r: Rect2, tone: Color, alpha := .86) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK, alpha)
	box.border_color = Color(tone, .85)
	box.set_border_width_all(2)
	box.set_corner_radius_all(14)
	box.shadow_color = Color(0, 0, 0, .35)
	box.shadow_size = 8
	c.draw_style_box(box, r)


func _weapon_name(c: Dictionary) -> String:
	var name: String = Arsenal.LABELS[c.weapon]
	if c.alternate: name += "·" + Arsenal.MODES[c.weapon]
	return name


func _paint() -> void:
	var c := caption
	if intro_left > 0 or outro_left >= 0:
		_title(c, outro_left >= 0)
		return
	if clip.is_empty(): return
	var tone := _tone(clip.chapter)
	var chap: Array = CHAPTERS[clip.chapter]
	# Header band.
	_panel(c, Rect2(200, 10, 1040, 96), tone)
	var gems: Array = clip.gems
	var weapon := _weapon_name(clip)
	var fs := 31 if gems.size() <= 3 else 27
	var icon := 36.0
	var parts_w := _width(weapon, fs) + _width("  ＋  ", fs)
	for i in gems.size():
		parts_w += icon + 6 + _width(Gems.label(gems[i]), fs)
		if i < gems.size() - 1: parts_w += _width("  →  ", fs - 6)
	var x := 720.0 - parts_w * .5
	var y := 54.0
	_text(c, Vector2(x, y), weapon, fs, Arsenal.TINT[clip.weapon].lightened(.25))
	x += _width(weapon, fs)
	_text(c, Vector2(x, y), "  ＋  ", fs, DIM)
	x += _width("  ＋  ", fs)
	for i in gems.size():
		var id: String = gems[i]
		Gems.icon(c, Vector2(x + icon * .5, y - fs * .36), id, icon)
		x += icon + 6
		_text(c, Vector2(x, y), Gems.label(id), fs, Gems.tint(id).lightened(.35))
		x += _width(Gems.label(id), fs)
		if i < gems.size() - 1:
			_text(c, Vector2(x, y - 2), "  →  ", fs - 6, DIM)
			x += _width("  →  ", fs - 6)
	var sub := ""
	if gems.size() == 1:
		sub = "%s · %s" % [Gems.short_tag(gems[0]), Gems.description(gems[0])]
	else:
		sub = Gems.combo_summary(gems)
	_text(c, Vector2(220, 91), sub, 20, DIM, 1000, HORIZONTAL_ALIGNMENT_CENTER, 4)
	# Chapter tag (left) and progress (right).
	var in_chapter := 0
	var chapter_total := 0
	for i in clips.size():
		if clips[i].chapter == clip.chapter:
			chapter_total += 1
			if i <= index: in_chapter += 1
	_text(c, Vector2(24, 44), chap[0], 20, Color(tone, .95), 160, HORIZONTAL_ALIGNMENT_CENTER, 4)
	_text(c, Vector2(24, 78), chap[1], 26, CREAM, 160, HORIZONTAL_ALIGNMENT_CENTER, 4)
	_text(c, Vector2(1256, 44), "%02d / %02d" % [in_chapter, chapter_total], 24, CREAM, 160, HORIZONTAL_ALIGNMENT_CENTER, 4)
	_text(c, Vector2(1256, 78), "Lv3 · %d 孔" % Gems.max_slots(clip.weapon), 19, DIM, 160, HORIZONTAL_ALIGNMENT_CENTER, 4)
	# Footer watermark.
	_text(c, Vector2(0, 796), "深渊大厨 Abyssal Kitchen v0.26.0 · 宝石组合展示 · 实机战斗录制", 17, Color(DIM, .75), 1440, HORIZONTAL_ALIGNMENT_CENTER, 4)
	if card_left > 0:
		var fade := clampf(float(card_left) / 10.0, 0.0, 1.0)
		c.draw_rect(Rect2(0, 0, 1440, 810), Color(0.02, 0.04, 0.08, .78 * fade))
		var r := Rect2(370, 300, 700, 200)
		var box := StyleBoxFlat.new()
		box.bg_color = Color(INK, .94 * fade)
		box.border_color = Color(tone, fade)
		box.set_border_width_all(3)
		box.set_corner_radius_all(18)
		c.draw_style_box(box, r)
		_text(c, Vector2(370, 358), chap[0], 28, Color(tone, fade), 700, HORIZONTAL_ALIGNMENT_CENTER)
		_text(c, Vector2(370, 428), chap[1], 54, Color(CREAM, fade), 700, HORIZONTAL_ALIGNMENT_CENTER, 7)
		_text(c, Vector2(370, 474), chap[2], 22, Color(DIM, fade), 700, HORIZONTAL_ALIGNMENT_CENTER)


func _title(c: CanvasItem, ending: bool) -> void:
	c.draw_rect(Rect2(0, 0, 1440, 810), Color("070d18"))
	var k := 0
	for cat in ["traj", "elem", "trig", "eco"]:
		var ids: Array = []
		for id in Gems.all_ids():
			if Gems.category(id) == cat: ids.append(id)
		for i in ids.size():
			var p := Vector2(720 - 15 * 44 * .5 + i * 44, 470 + k * 56)
			Gems.icon(c, p, ids[i], 38)
		_text(c, Vector2(720 - 15 * 44 * .5 - 150, 480 + k * 56), Gems.CAT_LABELS[cat], 20, _tone(cat), 120, HORIZONTAL_ALIGNMENT_RIGHT, 4)
		k += 1
	if ending:
		_text(c, Vector2(0, 250), "全部 64 枚宝石 · 5 种武器 · %d 段实机组合" % clips.size(), 40, CREAM, 1440, HORIZONTAL_ALIGNMENT_CENTER, 6)
		_text(c, Vector2(0, 320), "武装台按 R 打开镶嵌台 · 从左到右自由编排法术链", 26, DIM, 1440, HORIZONTAL_ALIGNMENT_CENTER, 4)
	else:
		_text(c, Vector2(0, 200), "深渊大厨 · 宝石组合展示", 58, CREAM, 1440, HORIZONTAL_ALIGNMENT_CENTER, 8)
		_text(c, Vector2(0, 262), "Abyssal Kitchen v0.26.0 · Weapon Gem Showcase", 26, DIM, 1440, HORIZONTAL_ALIGNMENT_CENTER, 4)
		var guns: Array = []
		for w in Arsenal.WEAPONS: guns.append("%s %d孔" % [Arsenal.LABELS[w], Gems.max_slots(w)])
		_text(c, Vector2(0, 330), "  ·  ".join(guns), 26, Color("ffd890"), 1440, HORIZONTAL_ALIGNMENT_CENTER, 4)
		_text(c, Vector2(0, 380), "64 枚宝石逐一实战演示，最后展示满孔组合", 22, DIM, 1440, HORIZONTAL_ALIGNMENT_CENTER, 4)
