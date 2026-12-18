extends Control
## DPI-independent overlay. The chamber below is rendered into its own
## 1440x810 viewport so in-world light and hit coordinates remain unchanged.
const S = preload("res://tests/combat_lab/skin.gd")
const Dial = S.Dial
const Cast = S.Cast
const UI = S.UI
const STAGE := Rect2(24, 90, 960, 540)
const STATUS := {"clear": "清场", "dead": "机体损毁", "timeout": "时间到"}
var desk

func _draw() -> void:
	if not is_instance_valid(desk.trial): return
	var d = desk.trial
	if desk.outlines: _colliders(d)
	var hp: float = d.hp
	var oxygen: float = d.oxygen
	# Unified backplates keep readings visible against the sky or black rock.
	Dial.backing(self, Rect2(41, 106, 243, 77), 15)
	Dial.heart(self, Vector2(64, 130))
	Dial.oxygen(self, Vector2(64, 159))
	Dial.glass(self, Vector2(87, 130), 123, hp / d.hp_max, S.RED)
	Dial.glass(self, Vector2(87, 159), 123, oxygen / d.air_max, S.MINT)
	S.text(self, 213, 137, str(ceili(hp)), 19, S.WHITE, 55, UI.CENTER)
	S.text(self, 213, 166, str(ceili(oxygen)), 19, S.WHITE, 55, UI.CENTER)
	_target(d)
	Dial.backing(self, Rect2(41, 551, 304, 62), 16)
	Cast.item(self, Vector2(73, 581), d.cfg.weapon, 3.3)
	var counter:=Game.Arsenal.Magazines.counter(Game.s,d.cfg.weapon)
	if not counter.is_empty():
		Dial.backing(self,Rect2(41,502,155,44),14)
		S.text(self,52,531,counter,19,S.MINT,131,UI.CENTER)
	var ratio: float = 1.0 - d.strike_cooldown / maxf(.001, d.strike_interval)
	Dial.capsule(self, Vector2(73, 603), 38, 3, S.BLUE)
	if ratio > 0: Dial.capsule(self, Vector2(54 + 19 * ratio, 603), 38 * ratio, 3, S.MINT)
	draw_line(Vector2(107, 563), Vector2(107, 600), Color("95bfd254"), 1)
	for i in S.Rules.ITEMS.size():
		var id: String = S.Rules.ITEMS[i]
		Cast.item(self, Vector2(134 + i * 75, 582), id, 2.75)
		S.text(self, 152 + i * 75, 589, str(Game.s.consumables[id]), 19, S.WHITE)
	var status := _status(d)
	Dial.backing(self, Rect2(704, 558, 261, 55), 15)
	var tint := S.RED if d.outcome == "dead" else (S.GOLD if desk.paused or desk.dirty else S.MINT)
	draw_circle(Vector2(727, 585), 5, tint, true, -1, true)
	S.text(self, 741, 592, status, 19, tint)
	S.text(self, 818, 593, "%.2f / %d s" % [d.frame / 60.0, d.cfg.seconds], 19, S.WHITE, 132, UI.RIGHT)
	if desk.message:
		Dial.backing(self, Rect2(214, 195, 580, 49), 13)
		S.text(self, 224, 226, desk.message, 18, S.GOLD, 560, UI.CENTER)
	_metrics(d)


func _status(d) -> String:
	if desk.dirty: return "待应用"
	if d.outcome: return STATUS[d.outcome]
	if desk.paused: return "就绪" if d.frame == 0 else "暂停"
	return "运行中"


func _target(d) -> void:
	var remain: int = d.remaining()
	var is_ldr: bool = d.cfg.target not in S.Rules.FOES
	var label := S.target_name(d.cfg.target)
	if not is_ldr and d.cfg.count > 1: label += "  ×%d" % d.fauna.mobs.size()
	var plates: bool = d.foe.has("plates")
	Dial.backing(self, Rect2(644, 106, 321, 101 if plates else 77), 15)
	S.text(self, 661, 137, label, 19, S.WHITE)
	S.text(self, 796, 137, "%d / %d" % [remain, d.initial_target], 17 if d.initial_target > 9999 else 19,
		S.GOLD, 154, UI.RIGHT)
	var locked: bool = d.foe.get("ward", 0) == 1
	Dial.glass(self, Vector2(662, 159), 286, float(remain) / d.initial_target, S.GOLD if locked else S.RED)
	if plates:
		for i in d.foe.plates.size():
			var left: int = d.foe.plates[i]
			var pos := Vector2(679 + 49 * i, 184)
			Dial.capsule(self, pos, 39, 7, Color("34445a"))
			if left > 0: Dial.capsule(self, pos, 39 * float(left) / d.foe.plate_hp, 7, S.MINT)


func _colliders(d) -> void:
	var origin: Vector2 = STAGE.position + (d.actor - d.view.cam) * 2
	var gun: Dictionary = d.weapon_stats()
	var axis: Vector2 = d.aim
	var distance: float = gun.reach * 2
	draw_circle(origin, 5, S.WHITE, false, 1.5, true)
	for i in range(0, int(distance), 13):
		var a := origin + i * axis
		var b := origin + minf(distance, i + 7) * axis
		if not STAGE.has_point(b): break
		draw_line(a, b, Color("ffffffac"), 1.5, true)
	for m in d.fauna.mobs:
		var tagged := {}
		var good: Array = d.fauna._preferred_targets(m, gun.ranged)
		for part in d.fauna._targets(m, gun.ranged):
			var target := Vector2(part.x, part.y)
			var p: Vector2 = STAGE.position + (target - d.view.cam) * 2
			var damageable: bool = part in good and d.fauna._target_visible(m, target) and m.get("ward", 0) != 1
			var tint := S.MINT if damageable else S.GOLD
			draw_circle(p, part.z * 2, Color(tint, .07), true, -1, true)
			draw_circle(p, part.z * 2, Color(tint, .89), false, 1.6, true)
			if m.has("plates"):
				var k: int = d.fauna.wyrm.section(target)
				if k >= 0 and not tagged.has(k):
					tagged[k] = true
					S.text(self, p.x - 12, p.y + 5, str(k + 1), 14, S.WHITE, 24, UI.CENTER)


func _metrics(d) -> void:
	var m = d.meter
	var titles := ["总伤害", "平均秒伤", "命中 / 开火", "机体受损", "断甲" if d.foe.has("plates") else "击倒"]
	var values := [str(m.dealt), "%.1f" % (m.dealt * 60.0 / maxi(1, d.frame)),
		"%d / %d" % [m.landed, m.shots], "%.1f" % d.taken,
		("%d / 6" % m.broken) if d.foe.has("plates") else ("%d / %d" % [m.kills, d.cfg.count])]
	var colors := [S.GOLD, S.MINT, S.WHITE, S.RED, S.WHITE]
	for i in 5:
		var x := 47 + i * 157
		S.text(self, x, 683, titles[i], 17, S.DIM)
		var n := 28 if str(values[i]).length() < 8 else 22
		S.text(self, x, 723, values[i], n, colors[i])
		if i < 4:
			draw_line(Vector2(x + 135, 668), Vector2(x + 135, 726), S.LINE)
	draw_line(Vector2(47, 739), Vector2(959, 739), S.LINE)
	var s: String
	if desk.pin.is_empty():
		s = "初次命中   %s       修复   %.1f       敌方出招   %d       模拟帧   %d" % [
			"—" if m.first_hit < 0 else "%.2f s" % (m.first_hit / 60.0), d.healed, m.strikes, d.frame]
	else:
		var a: Dictionary = desk.pin.metrics
		var id: String = desk.pin.config.weapon
		s = "%s    %s Lv.%d       %.1f 秒伤       %.2f s       受损 %.1f       命中 %.0f%%" % [
			"对照" if desk.same_arena() else "不同场景", S.Rules.Arsenal.LABELS[id], desk.pin.config.level, a.dps, a.seconds, a.hp_lost, a.hit_rate * 100]
	S.text(self, 47, 770, s, 17, S.DIM)
