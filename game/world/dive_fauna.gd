extends RefCounted
## Enemy decisions and combat resolution are independent from animation.
## All attacks telegraph a locked target, then damage exactly once.

const Dens=preload("res://game/world/forge_chapter_dens.gd")
const Elites = preload("res://game/world/dive_elites.gd")
const Borer = preload("res://game/world/dive_borer.gd")
const Chain = preload("res://game/art/wyrm_chain.gd")
const Native=preload("res://game/world/planet_fauna.gd")
const Hound=preload("res://game/world/shadow_hound.gd")
const Hunt = preload("res://game/world/dive_hunting.gd")
const Shell = preload("res://game/world/dive_resonance.gd")
const Endurance = preload("res://game/world/gate_endurance.gd")
const Counter = preload("res://game/world/gate_counter.gd")
const Awakening = preload("res://game/world/gate_awakening.gd")
const Remnants = preload("res://game/world/dive_requiem.gd")
const Wyrm = preload("res://game/art/wyrm.gd")
const Wardens = preload("res://game/world/dive_wardens.gd")
const Skills = preload("res://game/world/warden_skills.gd")
const Voice = preload("res://game/world/warden_sound.gd")
const FreeGuard = preload("res://game/world/free_guard.gd")
const BeastArt = preload("res://game/world/dive_beast_art.gd")
const Ecology = preload("res://game/world/dive_ecology.gd")
const MidBosses = preload("res://game/world/stratum_midbosses.gd")
const MonsterLive2D = preload("res://game/art/monster_live2d.gd")
const MOB_FOOT_Y := 7.01
const BODY_WIDTH_RATIO := {
	"crab": 0.56,
	"mole": 0.50,
	"golem": 0.50,
	"hound": 0.52,
	"slime": 0.46,
	"bat": 0.54,
	"moth": 0.54,
	"gecko": 0.52,
	"tortoise": 0.62,
	"jelly": 0.48,
	"chronomoth": 0.56,
	"arachnid": 0.58,
}
const STATS := {
	# Name, health, damage, move speed, strike range, reach to aggro, charge.
	"crab":  ["岩蟹", 24, 13, 48.0, 30.0, 124.0, 0.40],
	"mole":  ["掘金鼹", 38, 15, 54.0, 32.0, 128.0, 0.42],
	"bat":   ["晶翼蝠", 18, 12, 70.0, 38.0, 156.0, 0.35],
	"slime": ["沼团", 36, 16, 44.0, 34.0, 132.0, 0.46],
	"golem": ["熔岩傀儡", 58, 21, 36.0, 138.0, 170.0, 0.72],
	"sun_tail":["日轮蝎",35,11,0.0,120.0,137.0,.88],
	"fruit_ape":["投果猿",36,11,0.0,110.0,124.0,.74],
	"skater":["刀靴企鹅",34,8,0.0,106.0,109.0,.74],
	"hound": ["咬影犬", 181, 18, 38.0, 78.0, 129.0, .94],
	"hunt":  ["遗迹巢兽", 164, 24, 0.0, 0.0, 0.0, 0.0],
	"tortoise": ["巨型苔背龟", 210, 14, 18.0, 92.0, 156.0, 0.95],
	"jelly": ["月潮伞母", 320, 18, 28.0, 128.0, 172.0, 0.90],
	"chronomoth": ["双秒蝶后", 440, 23, 42.0, 138.0, 184.0, 0.85],
	"arachnid": ["雷霆机枢蜘蛛", 580, 28, 24.0, 146.0, 180.0, 0.95],
	"boss":  ["断层吞掘者", 410, 24, 0.0, 318.0, 318.0, 1.30],
}
const LOOT := {"sun_tail":"D025","fruit_ape":"D039","skater":"D078","hound":"D108", "mole": "chip", "crab": "meat", "bat": "meat", "slime": "spice", "golem": "crystal", "tortoise": "crystal", "jelly": "pearls", "chronomoth": "chip", "arachnid": "carapace", "boss": "core"}
const BLADE_REACH := 36.0
const PULSE_REACH := 197.0
const QUAKES := [-52.0, 0.0, 52.0]
const SENSOR := Vector2(0.5, 0.5)
const BOSS_RADIUS := 25.0
const BOSS_HALF_HEIGHT := 27.0
var dive
var mobs: Array = []
var combat := false
var boss_active := false
var gate_drive:=false
var volley_period:=0.
var volley_rank:=0
var _armor_tip:=-1.
var guardian: Dictionary = {}
var wyrm = Wyrm.new()
var _difficulty := 1.0
var _continental := false
var _map_depth := 80
var _edge := 48
var aftermath = Remnants.new()
var dens:=Dens.new()
var keepers:=preload("res://game/world/ruin_keepers.gd").new()
var free_guard := FreeGuard.new()
var boss_o2 = preload("res://game/world/boss_oxygen.gd").new()
var rhythm = preload("res://game/world/combat_rhythm.gd").new()
var midbosses := MidBosses.new()


func call_hunt(point:=Vector2.INF)->bool:
	if not free_guard.active.is_empty():return false
	return dens.summon(self,point)


func hunting()->bool:
	return dens.running()


func paint_hunts(c:CanvasItem,cam:Vector2,t:float)->void:
	dens.paint(self,c,cam,t)
	keepers.paint_dust(c,cam)
	midbosses.paint_world(self,c,cam,t)


func clear_aftermath() -> void:
	aftermath.events.clear()
	keepers.dust.clear()
	aftermath.gates.cues.clear()
	aftermath.remains.bodies.clear()
	aftermath.focus=0.0
	midbosses.clear_transient()


func boss_name() -> String:
	return wyrm.title() if wyrm is Wardens else STATS.boss[0]


func gate_hint() -> String:
	if not guardian.has("gate_pool"): return "古门开启"
	var no := int(str(guardian.get("warden", "B014")).substr(1))
	return L10n.t(Awakening.SENSE[no]) + " · " + L10n.t("深入或击中守卫开战")


func boss_hint() -> String:
	if guardian.get("press_age",0.) >= Endurance.WARNING:
		if guardian.get("press_crack", false):
			return "地压加剧，第二次坍塌会致命。主动移出红环可解除。"
		return "地压将至，离开红环。命中后主动换位可补氧、修复机体。"
	if not guardian.is_empty() and guardian.get("ward",0)==1:
		return "共鸣护甲 · 震爆前横移或收绳，离开红圈。光圈变青时反震会击碎护甲。"
	if midbosses.sanctum_phase == 2:
		return "二阶段 · 低重力星镜共鸣：射击或贴近两侧星镜反射首领光波，造成重度架势崩解。"
	if midbosses.sanctum_phase == 3:
		return "三阶段 · 地心焰过载：攻速加快，两侧氧泉全开供氧，抓住破绽终结守卫！"
	if guardian.has("gate_pool"):
		var note:="打断发光节甲后击头。横冲前上喷或收绳。"
		if guardian.get("pattern","")=="fault" and guardian.state=="charge":
			note="地刺即将破土。收绳避开，或钻掉脚下标记的岩台。"
		if wyrm is Wardens:
			note=Wardens.Pursuit.hint(guardian)
			if note.is_empty():note=Wardens.ADVICE[wyrm.no]+Wardens.District.advice()
		return note+"\n蓄力时完成反制可制造破绽。击中后换位能补氧修复。\n共鸣时离圈破盾。连续两次地压会致命。"
	if wyrm is Wardens:
		return wyrm.advice()+"\n半血共鸣时离开红圈，反震破甲。"
	var amount:=0
	if not guardian.is_empty(): amount=guardian.get("plates",[]).count(0)
	return "已击破 %d 节护甲  ·  瞄准发光铆钉，断甲后击头。\n横向突袭时上喷或收绳，避开共鸣红圈破盾。"%amount


func paint(canvas: CanvasItem, feet: Vector2, t: float, m: Dictionary, action: String) -> void:
	if m.has("keeper"):
		keepers.paint(self,canvas,m,feet,t)
		return
	if m.has("familiar"):
		Skills.paint(self,canvas,m,t)
		return
	if m.has("field_boss"):
		if free_guard.body and m.field_lost==0.:free_guard.body.draw(self,canvas,t,m)
		return
	if m.get("hunt")=="forge":
		Dens.BellArt.paint(self,canvas,m,t)
		return
	if m.kind == "boss":
		wyrm.draw(self, canvas, t, m)
		Shell.paint(self,canvas,m,t)
		if not m.has("field_boss"):
			midbosses.sanctum_phase_draw(self, canvas, dive.view.cam, t, m)
		return
	if m.kind=="hound":
		Hound.draw(self,canvas,m,feet,t)
		return
	if m.kind in Native.KINDS:
		Native.draw(self,canvas,m,feet,t)
		return
	BeastArt.paint(self, canvas, feet, t, m, action)


func setup(screen, saved: Array, restoring: bool) -> void:
	dive = screen
	boss_o2.reset(hash(Vector3i(dive.cave.seed_id, int(Game.s.day), 77321)))
	midbosses.reset()
	keepers.setup(dive)
	free_guard.setup(self)
	rhythm.restore(Game.s.get("dive",{}).get("rhythm",{}))
	_continental = dive.cave.continental
	_map_depth = dive.cave.depth
	_edge = dive.cave.half_width
	var key := str(Game.s.get("warden", "B014"))
	if Wardens.supported(key):
		wyrm = Wardens.new(key)
	_difficulty = 1.0 + 0.075 * mini(6, maxi(0, int(Game.s.visited) - 1))
	if restoring:
		for data in saved:
			var m: Dictionary = data.duplicate()
			for field in ["p", "vel", "target", "home"]:
				m[field] = Vector2(data[field][0], data[field][1])
			Ecology.initialize(m)
			Hunt.initialize(m,_map_depth,_edge)
			if Elites.cleared(Game.s.world,m.elite): continue
			if MidBosses.is_midboss(m):
				midbosses.initialize(m)
				if MidBosses.cleared(Game.s.world, str(m.kind)): continue
			if m.has("field_boss"):
				if free_guard.restore(self,m):mobs.append(m)
				continue
			# A stale snapshot cannot resurrect this district's cleared gate.
			if m.kind=="boss" and Game.s.boss_dead:continue
			mobs.append(m)
			if m.kind == "boss":
				Wyrm.initialize(m)
				if wyrm is Wardens:
					wyrm.configure(m)
				else:
					Chain.setup(m)
				Shell.initialize(m)
				Endurance.install(dive,m,true)
				wyrm.pose(dive, m, 0.0)
				guardian = m
				boss_active = _engaged()
		Elites.populate(self)
		midbosses.populate(self)
		dens.setup(self)
		return
	for spawn in dive.cave.spawns:
		add(spawn.kind, Vector2i(spawn.x, spawn.y))
	Ecology.populate(self)
	Elites.populate(self)
	midbosses.populate(self)
	dens.setup(self)
	if not Game.s.boss_dead:
		guardian = add("boss", dive.cave.vault)
		guardian.hp = guardian.total
		if wyrm is Wyrm:
			guardian.erase("plates")
			guardian.erase("skull_hp")
			guardian.erase("posed")
			Chain.setup(guardian, {})
		guardian.ward = 0
		guardian.ward_flip = false
		Endurance.install(dive, guardian, false)
		wyrm.pose(dive, guardian, 0.0)


func packed() -> Array:
	var result := []
	for m in mobs:
		if m.has("familiar") and m.hp<=0:continue
		var data: Dictionary = m.duplicate(true)
		for field in ["p", "vel", "target", "home"]:
			data[field] = [m[field].x, m[field].y]
		result.append(data)
	return result


const CONTINENTAL_MOB_HP_BASE := 1.85
const BOSS_HP_STRATUM_MULT := 1.48
const BOSS_ATK_SCALE_SLOPE := 0.45


static func stratum_scale(depth_m: float) -> float:
	if depth_m < 300.0:
		return 1.0
	if depth_m < 700.0:
		return 1.55
	if depth_m < 1200.0:
		return 2.35
	if depth_m < 1600.0:
		return 3.35
	return 4.5


func add(kind: String, cell: Vector2i) -> Dictionary:
	var profile: Array = STATS[kind]
	# Both physical depth and the fraction of the continuous planet already
	# traversed count. Distant side caves pose an additional graded risk.
	var depth := maxf(0.0,cell.y-8.0)*(0.68/72.0+0.32/maxf(1.0,_map_depth-8.0))
	var reach := clampf((absi(cell.x)-22.0)/maxf(1.0,_edge-22.0),0.0,1.0)
	var remote := maxf(0.0,depth-1.0)+reach*0.44
	var endurance := _difficulty*(1.0+0.30*remote+depth*(0.09 if kind=="boss" else 0.52))
	var s_mult := 1.0
	if _continental:
		s_mult = stratum_scale(float(cell.y) * 5.0)
		if kind == "boss":
			endurance = _difficulty * s_mult * BOSS_HP_STRATUM_MULT
		else:
			endurance = _difficulty * s_mult * CONTINENTAL_MOB_HP_BASE * (1.0 + reach * 0.14)
	var health := roundi(float(profile[1]) * endurance)
	# The open shaft is five tiles across. Leave a clean landing area
	# between it and the guardian so both silhouettes read on entry.
	var point: Vector2 = dive.center_of(cell) + Vector2(0, 3)
	if kind == "boss":
		point += Vector2(82 * signi(cell.x), 7.0 - BOSS_HALF_HEIGHT)
	var m := {
		"kind": kind, "hp": health, "total": health, "p": point, "home": point,
		"vel": Vector2.ZERO, "target": point, "facing": 1 if cell.x < 0 else -1,
		"state": "idle", "timer": 0.0, "cool": 0.0, "hurt": 0.0, "ground": true,
		"pattern": "bite", "round": 0, "duration": 0.0, "wake": false,
	}
	Hunt.initialize(m,_map_depth,_edge)
	if _continental:
		if kind == "boss":
			m.damage_scale = 1.0 + BOSS_ATK_SCALE_SLOPE * (s_mult - 1.0)
		else:
			m.damage_scale = s_mult * (1.0 + reach * 0.08)
			var pressure := smoothstep(12.0, 115.0, float(cell.y))
			m.speed_scale *= 1.0 + 0.16 * pressure
			m.attack_speed *= 1.0 + 0.12 * pressure
		m.attack_speed *= 1.0 + 0.08 * reach
		m.speed_scale *= 1.0 + 0.10 * reach
	else:
		m.damage_scale*=1.0+0.20*remote+depth*(0.09 if kind=="boss" else 0.24)
		m.attack_speed*=1.0+0.10*remote
		m.speed_scale*=1.0+0.13*remote
	Ecology.initialize(m)
	if kind == "boss":
		Wyrm.initialize(m)
		if wyrm is Wardens:
			wyrm.configure(m)
			m.total = wyrm.health(endurance)
			m.hp = m.total
		else:
			Chain.setup(m)
		Shell.initialize(m)
		wyrm.pose(dive, m, 0.0)
	mobs.append(m)
	return m


func hitbox(m: Dictionary) -> Dictionary:
	var kind := str(m.get("kind", ""))
	if kind == "boss":
		var r := BOSS_RADIUS
		var center := Vector2(m.p)
		return {
			"center": center,
			"rect": Rect2(center - Vector2(r, BOSS_HALF_HEIGHT), Vector2(r * 2.0, BOSS_HALF_HEIGHT * 2.0)),
			"rx": r,
			"ry": BOSS_HALF_HEIGHT,
			"r": maxf(r, BOSS_HALF_HEIGHT),
		}
	var is_elite := int(m.get("elite", 0)) > 0
	var tier := int(m.get("tier", 0))
	var is_rare := bool(m.has("pack_id"))
	var vis_h := MonsterLive2D.world_height(kind, is_elite, 1.0, tier, is_rare)
	var feet_y: float = float(m.p.y) + 7.0
	var w_ratio := float(BODY_WIDTH_RATIO.get(kind, 0.46))
	var rx := maxf(12.0, vis_h * w_ratio)
	var ry := maxf(12.0, vis_h * 0.50)
	var center := Vector2(float(m.p.x), feet_y - vis_h * 0.48)
	return {
		"center": center,
		"rect": Rect2(center - Vector2(rx, ry), Vector2(rx * 2.0, ry * 2.0)),
		"rx": rx,
		"ry": ry,
		"r": maxf(rx, ry),
	}


func _visible(origin: Vector2, target: Vector2) -> bool:
	return dive.rope.clear(origin, target, SENSOR)


# Curved flight traces, detonation rays and whip links have their own
# physical origin. All of them still require a known, visible target.
func _target_visible(m: Dictionary, center: Vector2, origin := Vector2.INF) -> bool:
	return _target_exposed(m,center) and _visible(origin if origin.is_finite() else dive.actor,center)


func _point_exposed(m: Dictionary, center: Vector2) -> bool:
	if not center.is_finite() or m.hp<=0:
		return false
	var cell:Vector2i=dive.tile_at(center)
	if dive.cave.solid(cell.x,cell.y):
		return false
	if m.has("field_boss"):
		if not m.wake:return false
	elif m.kind=="boss" and not _inside(): return false
	if "cam" in dive.view and not Rect2(dive.view.cam,Vector2(480,270)).has_point(center):
		return false
	if dive.has_method("surveyed") and not dive.surveyed(cell): return false
	if (m.kind!="boss" or m.get("roving",false)) and "sight" in dive and cell.y>=0:
		var index:int=cell.y*dive.cave.width+cell.x+dive.cave.half_width
		if index>=0 and index<dive.sight.visible.size() and dive.sight.visible[index]==0:
			return false
	return true


func _target_exposed(m: Dictionary, center: Vector2) -> bool:
	if _point_exposed(m, center):
		return true
	if m.kind != "boss" and not m.has("hunt") and not center.is_equal_approx(m.p):
		return _point_exposed(m, m.p)
	return false


func _targets(m: Dictionary, ranged: bool, direct:=true) -> Array[Vector3]:
	var valid: Array[Vector3]=[]
	if m.has("hunt"):return dens.target_parts(m)
	if m.kind=="hound" and m.state=="tunnel":return valid
	if MidBosses.is_midboss(m):
		return midbosses.targets(self, m)
	if m.kind != "boss":
		var hb := hitbox(m)
		valid.append(Vector3(hb.center.x, hb.center.y, hb.r))
		return valid
	if not m.has("field_boss") and not _inside(): return valid
	var driver = free_guard.body if m.has("field_boss") else wyrm
	for circle in driver.targets(m,dive.actor,ranged):
		var at:=Vector2(circle.x,circle.y)
		if _target_exposed(m,at) and (not direct or _visible(dive.actor,at)):
			valid.append(circle)
	return valid


func _preferred_targets(m: Dictionary, ranged: bool) -> Array[Vector3]:
	var targets:=_targets(m,ranged)
	if m.kind!="boss" or not m.has("plates") or m.plates.count(0)==Chain.COUNT:
		return targets
	var exposed:Array[Vector3]=[]
	var helmet:Array[Vector3]=[]
	var plates:Array[Vector3]=[]
	var driver = free_guard.body if m.has("field_boss") else wyrm
	for part in targets:
		if driver.section(Vector2(part.x,part.y))<0:helmet.append(part)
		else:plates.append(part)
	for part in plates:
		var tip:=Vector2(part.x,part.y)
		var blocked:=false
		for piece in helmet:
			var head:=Vector2(piece.x,piece.y)
			var crossing:=Geometry2D.get_closest_point_to_segment(head,dive.actor,tip)
			if crossing.distance_squared_to(head)<piece.z*piece.z:
				blocked=true
				break
		if not blocked: exposed.append(part)
	# A wild drill can surface head-first in a narrow shaft. Its muzzle
	# transmits a reduced hit to the foremost ring.
	if exposed.is_empty() and m.has("field_boss"):return helmet
	return exposed


func _closest_body(m:Dictionary,p:Vector2,radius:float) -> Vector2:
	if not m.has("hunt") and not MidBosses.is_midboss(m) and (m.kind!="boss" or not m.has("plates")):
		if m.kind != "boss":
			var hb := hitbox(m)
			var c: Vector2 = hb.center
			var r: float = float(hb.r)
			if p.distance_to(c) - r <= radius:
				if _visible(p, c):
					return c
				if _visible(p, m.p):
					return m.p
		elif p.distance_squared_to(m.p)<=radius*radius and _visible(p,m.p):
			return m.p
		return Vector2.INF
	var nearest:=Vector2.INF
	var best:=INF
	for circle in _targets(m,true):
		var spot:=Vector2(circle.x,circle.y)
		var gap:=p.distance_to(spot)-circle.z
		if gap<best and gap<=radius and (_visible(p,spot) or (m.kind != "boss" and not m.has("hunt") and _visible(p, m.p))):
			nearest=spot
			best=gap
	return nearest


func assist(fallback: Vector2) -> Vector2:
	var direction := fallback
	var stats: Dictionary = dive.weapon_stats()
	var ranged: bool = stats.ranged
	var reach: float = stats.reach
	var best := reach + BOSS_RADIUS
	for m in mobs:
		var hb: Dictionary = hitbox(m) if (m.kind != "boss" and not m.has("hunt")) else {}
		var broad: float = reach + (32.0 if m.has("hunt") else float(hb.get("r", 8.0)) + 16.0)
		var ref_p: Vector2 = hb.get("center", m.p)
		if m.kind != "boss" and dive.actor.distance_squared_to(ref_p) > broad*broad:
			continue
		for point in _preferred_targets(m,ranged):
			var p := Vector2(point.x, point.y)
			if m.kind!="boss" and not (_target_visible(m,p) or (not m.has("hunt") and _target_visible(m, m.p))):
				continue
			var delta: Vector2 = p - dive.actor
			var distance := delta.length()
			if distance <= best and distance <= reach + point.z:
				best = distance
				direction = delta.normalized() if distance > 0.01 else fallback
	return direction


func _trace(p: Vector2, direction: Vector2, distance: float) -> Vector2:
	if direction.is_zero_approx():
		return p
	var ray := direction.normalized()
	for step in range(1, ceili(distance), 2):
		var tile: Vector2i = dive.tile_at(p + ray * step)
		if dive.cave.solid(tile.x, tile.y):
			return p + ray * (step - 1)
	return p + ray * distance


func attack(direction: Vector2, ranged: bool, assisted: bool) -> void:
	midbosses.on_player_attack(self, direction, ranged)
	preload("res://game/world/weapon_fire.gd").attack(self,direction,ranged,assisted)


func explode(origin := Vector2.INF) -> void:
	var at_origin: Vector2 = origin if origin.is_finite() else dive.actor
	if "flora" in dive and dive.flora:
		dive.flora.blast(dive, at_origin, 58.0)
	for i in range(mobs.size() - 1, -1, -1):
		var m: Dictionary = mobs[i]
		var at := _closest_body(m, at_origin, 58.0)
		if at.is_finite():
			_damage(m, 44, false, false, false, at)


func _inside() -> bool:
	if Game.s.boss_dead or int(Game.s.clues)<3:return false
	var cell: Vector2i = dive.tile_at(dive.actor)
	var gate: Vector2i = dive.cave.gate
	if dive.cave.tile(gate.x, gate.y) == "gate":return false
	# Check the latch before the chase exception. The original compact
	# basin and combat lab have no deep gate.
	if _continental and dive.combat_tuning.is_empty() and not Awakening.opened(dive,cell.y):return false
	if Borer.awake(self):return true
	var engaged_now: bool = not guardian.is_empty() and (bool(guardian.get("wake", false)) or bool(guardian.get("provoked", false)))
	if engaged_now:
		return cell.y >= gate.y - 4 and cell.y <= dive.cave.vault.y + 4 and absi(cell.x - gate.x) <= 15
	return cell.y >= gate.y - 1 and cell.y <= dive.cave.vault.y + 2 and absi(cell.x - gate.x) <= 11


# A pilot can stop just through the broken seal and scout. The first
# hostile contact wakes the room from there, otherwise descent does.
# Returning to the lip cannot disarm an attack already in progress.
func _engaged() -> bool:
	if guardian.is_empty() or not _inside(): return false
	if not guardian.has("gate_pool") or guardian.wake or guardian.get("provoked", false):
		return true
	return Awakening.sensed(dive, guardian)


func rock_hit(cell: Vector2i, kind: String, speed: float) -> void:
	# The grid reports a moving block once per crossed tile. A short guard
	# keeps a single falling column from charging for the same hit twice.
	if speed < 5.0:
		return
	var center: Vector2 = dive.center_of(cell)
	var dense := kind == "dense"
	var power := roundi(clampf(speed, 0.0, 270.0) * (0.135 if dense else 0.095)) + (25 if dense else 7)
	for i in range(mobs.size() - 1, -1, -1):
		var m: Dictionary = mobs[i]
		var boss: bool = m.kind == "boss"
		if m.has("hunt") or m.rock_guard > 0.0 or (boss and not _inside()):
			continue
		if boss and m.has("plates"):
			var spot:=_closest_body(m,center,13)
			if spot.is_finite():
				m.rock_guard=0.25
				_damage(m,power,false,true,false,spot)
			continue
		var offset: Vector2 = (m.p - center).abs()
		if offset.x >= (34.5 if boss else 15.9) or offset.y >= (36.5 if boss else 16.9):
			continue
		m.rock_guard = 0.25
		if not boss:
			m.stun = 0.92 if dense else 0.50
			m.state = "stun"
			m.vel = Vector2.ZERO
			m.cool = maxf(m.cool, m.stun + 0.35)
		_damage(m, power, false, true)


# Apply once per resolved attack at the firing weapon's rank, including
# its gem effects. Neither a hand swap nor pellet count can bypass armour.
# Bombs, falling rocks and non-weapon puzzle hits have no weapon rank.
func _pierce(m:Dictionary,amount:int,gate:bool)->int:
	if volley_rank<=0 or not dive.cave.continental or not dive.combat_tuning.is_empty():return amount
	if volley_rank==1 and dive.elapsed>_armor_tip and Game.settings.hints:
		_armor_tip=dive.elapsed+16.
		dive.hud.float_text(m.p+Vector2.UP*26,L10n.t("重甲  ·  升级武器提高穿透"),Color("ffc06a"))
	var scale:int=([0,32,65,90,100] if gate else [0,26,58,85,100])[volley_rank]
	return maxi(1,roundi(amount*scale*.01))


func _damage(m: Dictionary, amount: int, pulse: bool, impact := false, blade := false,
		contact: Vector2 = Vector2.INF, contact_origin := Vector2.INF) -> void:
	if int(m.hp)<=0 or amount<=0:return
	if not impact and "mechanisms" in dive and dive.mechanisms != null:
		var mult := float(dive.mechanisms.overcharge_mult()) * float(dive.mechanisms.sanctum_damage_mult(dive))
		if mult > 1.001:
			amount = maxi(1, roundi(float(amount) * mult))
	if m.has("hunt"):
		if blade and not impact and m.hunt == "forge" and dens.parry_echo(self, m, contact):
			return
		dens.damage(self,m,_pierce(m,amount,false),contact,contact_origin)
		return
	if m.kind=="hound" and m.state=="tunnel" and not impact:return
	var boss: bool = m.kind == "boss"
	var field := m.has("field_boss")
	if field and (not m.wake or not is_same(m,free_guard.active)):return
	if boss and not field and not _inside():
		dive.hint("结界阻挡了攻击", 1.4)
		return
	var at:Vector2=contact if contact.is_finite() else m.p
	var driver = free_guard.body if field else wyrm
	var regional := boss and driver is Wardens
	var section:=Chain.OFF
	if boss and not regional:
		if not contact.is_finite() or not _target_visible(m,contact,contact_origin): return
		section=driver.section(contact)
		if section==Chain.OFF or (section>=0 and m.plates[section]<=0):return
		if m.has("gate_pool") and not m.wake: m.provoked = true
		if field and section==Chain.SKULL and m.plates.count(0)<Chain.COUNT:
			for i in Chain.COUNT:
				if m.plates[i]>0:
					section=i
					amount=maxi(1,roundi(amount*.48))
					break
		if section==Chain.SKULL and m.plates.count(0)<Chain.COUNT:
			if m.ward_flash<=0:
				m.ward_flash=0.33
				dive.view.burst(at,Color("ffbc5e"),6,40)
				dive.hud.float_text(at+Vector2(0,-12),"颅甲格挡",Color("ffc06a"))
				Voice.play(14,"impact",at,dive.actor,-7.,"armor")
			return
	if regional:
		if m.has("gate_pool") and not m.wake: m.provoked = true
		if driver.reflect(self, m, pulse): return
	var opening: bool = boss and m.get("opening", 0.) > 0.
	var riposte: bool = (opening or (regional and m.counter > 0.0)) and (blade or pulse)
	var weak: bool = boss and pulse and (m.state == "charge" or opening)
	var exposed: bool = not boss and not impact and (m.exposed > 0.0 or m.get("cracked", false))
	var parry: bool = boss and blade and m.state == "charge"
	if parry and m.timer <= 0.46 and not m.brace:
		m.brace = true
		Sound.fx("riposte")
		dive.view.ring(dive.actor, Color("83ffef"), 24, 0.41)
		dive.hud.float_text(dive.actor - Vector2(0, 12), "格挡", Color("83ffef"))
		dive.trigger_hitstop(0.062)
	var value := amount * (3 if weak else (2 if exposed or parry or riposte else 1))
	var is_midboss := not boss and MidBosses.is_midboss(m)
	var mb_crit := false
	var mb_prefix := ""
	if is_midboss:
		var mb_res := midbosses.on_hit(self, m, amount, pulse, impact, blade, at)
		value = int(mb_res.get("damage", amount))
		mb_crit = bool(mb_res.get("crit", false))
		mb_prefix = str(mb_res.get("prefix", ""))
	if pulse and not boss and not impact and not is_midboss:
		value=Elites.Hunt.guard(self,m,value,at,contact_origin)
		if m.elite:value=Elites.Forms.guard(self,m,value,at,contact_origin)
	if not boss and m.elite and not impact and not is_midboss:
		value=Elites.Anchor.guard(dive,m,value)
		if value<=0:return
		if _continental and dive.combat_tuning.is_empty():
			var elite_armor := 0.52 if int(m.elite) <= 30 else (0.40 if int(m.elite) <= 65 else 0.30)
			value = maxi(1, roundi(float(value) * elite_armor))
	if weak and m.pattern=="bore" and not opening:value=roundi(amount*1.35)
	if boss:
		if not field:value=Endurance.temper(m,value,pulse or blade,impact,volley_period)
		value=_pierce(m,value,not field)
	var plate_just_broke := false
	if boss and regional:
		value=Shell.constrain(self,m,value,at)
		if value<=0:return
	elif boss:
		if section>=0:
			value=mini(value,int(m.plates[section]))
			m.plates[section]-=value
			m.flares[section]=0.19
			if m.plates[section]<=0:
				plate_just_broke = true
				m.shed[section]=Chain.SPLIT_TIME
				if not field:aftermath.begin(self,m,section)
				var count:int=m.plates.count(0)
				dive.trigger_hitstop(0.062)
				dive.hud.float_text(at+Vector2.UP*18,"断甲" if count<6 else "颅甲暴露",Color("ffedaf"))
				if count==Chain.COUNT and m.ward==0:
					m.ward=1
					m.ward_wait=0.15
					Game.s.world.guardian_ward=1
					Sound.fx("seal")
		else:
			if m.ward==1:
				Shell.constrain(self,m,value,at)
				return
			value=mini(value,int(m.skull_hp))
			m.skull_hp-=value
		if not field:Game.s.world.guardian_body=Chain.world_state(m)
	m.hp = maxi(0,int(m.hp)-value)
	if boss and m.has("plates"):
		m.hp = int(m.skull_hp)
		for amount_left in m.plates: m.hp+=int(amount_left)
	if boss:
		if not field:Endurance.contact(m,value,not impact and (pulse or blade))
		if m.hp > 0 and value > 0 and not impact and (pulse or blade):
			Counter.hit(self, m)
		if m.has("gate_pool") and value>0 and not impact and (pulse or blade) and dive.support.kit==0:
			dive.support.hit(dive,volley_period,false)
		if not field:Game.s.world.guardian_hp = int(m.hp)
		if value > 0:
			boss_o2.on_boss_damaged(dive, m, value, at, plate_just_broke)
	m.hurt = 0.15
	if not boss:
		Elites.hit(m)
		if m.elite and not m.wake and m.hp>0:aftermath.gates.arrive(m)
		m.wake = true
		m.alert = maxf(float(m.get("alert", 0.0)), 4.5)
		m.track_x = dive.actor.x
		m.track_y = dive.actor.y
		if not impact:
			var kb_mult := 0.25 if is_midboss else 1.0
			m.vel += (m.p - dive.actor).normalized() * (8.0 if pulse else 82.0) * kb_mult
			if m.state == "dig":
				m.stun = 0.68
				m.echo = 0.0
				m.state = "stun"
	# High-impact spark bursts and hitstop on weapon strikes.
	if impact or (not pulse and not blade):
		dive.view.burst(at, Color("ffd098"), 7, 44)
	elif Game.settings.motion:
		var critical := weak or exposed or riposte or parry or mb_crit
		var spark_col := Color("8effec") if (weak or riposte or mb_crit) else Color("ffd66b")
		dive.view.burst(at, spark_col, 16 if (critical or blade) else 10, 62 if critical else 46)
		if critical or blade:
			dive.view.ring(at, spark_col, 18.0, 0.22)
			dive.trigger_hitstop(0.042)
	dive.view.quake(1.5 if (weak or mb_crit) else 0.65)
	var label_offset:=Vector2.UP*8
	if m.elite or is_midboss:
		label_offset=Vector2(26.0*signf(m.p.x-dive.actor.x),-16 if is_midboss else -6)
	var prefix: String = mb_prefix if is_midboss else ("岩击 " if impact else ("击穿 " if weak or exposed or riposte else ""))
	var text_ink:=Color("8effec") if weak or exposed or riposte or mb_crit else Color("fff1d5")
	if boss and dive.hud.has_method("guardian_hit"):
		dive.hud.guardian_hit(at,value,prefix,text_ink)
	else:
		dive.hud.float_text(at+label_offset,prefix+str(value),text_ink)
	if boss:
		if m.hp>0:Voice.play(Voice.number(m),"impact",at,dive.actor,-5. if weak or riposte else -10.,"armor")
	else:Sound.fx("hit", clampf((m.p.x - dive.actor.x) / 225.0, -1.0, 1.0))
	if int(m.hp) <= 0:
		_defeat(m,contact_origin,impact)


func _defeat(m: Dictionary, source:=Vector2.INF, crush:=false) -> void:
	if not mobs.has(m):return
	mobs.erase(m)
	if m.has("keeper"):
		keepers.defeat(self,m)
		return
	if m.has("familiar"):
		Skills.fallen(self,m)
		return
	if m.kind=="boss":Skills.retire(self,m)
	if m.has("field_boss"):
		free_guard.defeat(self,m)
		return
	if m.has("hunt"):
		dens.defeat(self,m)
		return
	if MidBosses.is_midboss(m):
		midbosses.on_defeat(self, m, source, crush)
		return
	Elites.disperse(self,m)
	if m.kind!="boss":
		aftermath.remains.spawn(dive,m,source if source.is_finite() else dive.actor,crush)
	aftermath.begin(self,m)
	if m.kind=="hound":
		Game.s.world.life.taken[Hound.ID]=true
		Game.observe(Hound.ID)
		dive.view.ring(m.p,Color("ff8f84"),28,.38)
	if m.elite:
		Elites.reward(m)
		free_guard.grant(dive)
		dive.view.quake(2.8)
		dive.view.ring(m.p,Color("ffce61"),46,0.58)
		dive.view.burst(m.p,Color("9afeff"),19,106)
		Sound.fx("win")
	if m.kind!="boss" and Game.settings.motion:
		dive.view.burst(m.p, Color("ffd470"), 18, 72)
		dive.view.ring(m.p, Color("ffd470"), 26.0, 0.30)
		dive.trigger_hitstop(0.055)
	Game.inc("kills")
	if m.has("hearth"):
		dive.hearth.fallen(m)
		return
	dive.issue_ammo("elite" if m.kind=="boss" or m.get("elite",0)>0 else "kill",m.p)
	if Game.has_method("record_beast"):
		Game.call("record_beast", m.kind)
	if m.kind == "boss":
		Game.s.boss_dead = true
		guardian = {}
		boss_active = false
		midbosses.sanctum_phase_idle()
		Voice.play(Voice.number(m),"death",m.p,dive.actor)
		Game.achieve("boss")
		Steam.mark_timeline_event(L10n.t("古门守卫击破"), str(m.get("title", "")), "steam_combat", 85)
		dive.hint("获得地心焰", 2.8)
	# A full pack leaves the drop on the cleared tile. This includes the
	# unique core, which remains on the map even after leaving the planet's shaft.
	# The old chamber still has a safe shrine floor. Out in a tunnel the
	# pilot's position is the one place guaranteed reachable on this cable.
	var rest: Vector2 = m.p
	if m.kind=="boss":
		var pos:Vector2i=dive.tile_at(dive.actor)
		var in_chamber:=absi(pos.x-int(dive.cave.vault.x))<=11 and pos.y>=int(dive.cave.gate.y)-1 and pos.y<=int(dive.cave.vault.y)+2
		rest=m.home if in_chamber or not m.get("roving",false) else dive.actor
	var cell: Vector2i = dive.tile_at(rest)
	if dive.cave.solid(cell.x, cell.y):
		rest = dive._nearest_gap(cell)
	if m.kind in Native.KINDS:
		if not Native.last(self,m.kind):return
		var id:String=Native.SPECIES[m.kind]
		Game.s.world.life.taken[id]=true
		Game.observe(id)
	var loot_id: String = LOOT[m.kind]
	if not crush and m.kind != "boss" and not (m.kind in Native.KINDS) and dive.has_method("spawn_drop"):
		dive.spawn_drop(loot_id, 1, rest, Color(dive.ORE_COLORS.get(loot_id, "ffd97d")))
	else:
		dive.award(loot_id, 1, rest)


func tick(dt: float) -> void:
	aftermath.advance(self,dt)
	midbosses.tick_fx(self,dt)
	combat = false
	boss_active = false
	var in_vault := _engaged()
	dens.tick(self,dt,in_vault)
	free_guard.tick(self,dt,in_vault)
	Skills.tick(self,dt,in_vault)
	keepers.check_entry(self,dt)
	for m in mobs:
		if m.has("hunt") or m.has("field_boss") or m.has("familiar"):continue
		# Terrain continues off camera, so the impact guard must expire there too.
		m.rock_guard = maxf(0.0, m.rock_guard - dt)
		if m.has("sand_air"):continue
		var boss: bool = m.kind == "boss"
		var to_player: Vector2 = dive.actor - m.p
		if not boss and (absf(to_player.x) >= 289.0 or absf(to_player.y) >= 186.0):
			continue
		if MidBosses.is_midboss(m):
			midbosses.tick_midboss(self, m, dt, in_vault)
			continue
		if m.elite and m.has("snare"):
			Elites.Anchor.tick(self,m,dt)
			if dive.hp<=0.:return
		m.hurt = maxf(0.0, m.hurt - dt)
		m.cool = maxf(0.0, m.cool - dt)
		if m.has("keeper"):
			keepers.tick(self,m,dt,in_vault)
			continue
		if m.kind=="hound":
			Hound.step(self,m,dt,in_vault)
			continue
		if m.kind in Native.KINDS:
			Native.tick(self,m,dt,in_vault)
			continue
		var stats: Array = STATS[m.kind]
		var distance := to_player.length()
		var depth_aggro := 1.0 + (0.65 * smoothstep(10.0, float(maxi(36, _map_depth - 14)), float(m.p.y / 20.0)) if not boss else 0.0)
		var notice:float=172.0 if m.elite else float(stats[5]) * depth_aggro
		if m.get("rematch",false) and not m.wake and distance>41:
			# A cleared den stays quiet on later days. Projectiles can
			# deliberately wake its occupant without a forced corridor fight.
			m.state="idle"
			if _free(m.p+Vector2.DOWN) and not _has_bridge_floor(m.p, 1.5): _move(m,Vector2.ZERO,dt)
			continue
		var visible: bool = (distance < notice * (1.60 if m.wake else 1.0)
			and _visible(m.p, dive.actor))
		if boss:
			boss_active = in_vault
			if not boss_active:
				midbosses.sanctum_phase_idle()
				if m.wake:Skills.retire(self,m)
				if m.get("roving",false):
					m.roving=false
					m.erase("track")
					m.erase("posed")
					m.round=0
					wyrm.pose(dive,m,0.0)
				m.state = "idle"
				m.wake = false
				m.erase("crush")
				m.erase("provoked")
				m.erase("opening")
				m.erase("tell")
				m.after = 0.0
				if wyrm is Wardens:
					m.lanes = []
					m.counter = 0.0
					m.brace = false
				continue
			Endurance.tick(dive,m,dt)
			if dive.hp<=0.:return
			midbosses.sanctum_phase_tick(self, m, dt)
			if dive.hp<=0.:return
			if m.get("opening", 0.) > 0.:
				m.opening = maxf(0., m.opening - dt)
			if m.ward == 1:
				m.erase("tell")
				m.erase("opening")
			if not m.wake:
				aftermath.gates.arrive(m)
				Sound.fx("roar")
				dive.view.quake(2.6)
				m.cool = 2.20 if wyrm is Wardens else 1.1
				if m.has("gate_pool") and wyrm is Wardens:
					m.track_span = m.cool
				dive.view.burst(m.home, Color("e6964d"), 18, 67)
				dive.view.ring(m.home, Color("75edfc"), 46, 0.53)
			visible = true
			if Shell.tick(self,m,dt):
				m.erase("crush")
				m.wake=true
				combat=true
				wyrm.pose(dive,m,dt)
				continue
			if m.wake and m.has("gate_pool") and wyrm is Wardens and Wardens.Traversal.breach(dive,m,wyrm.no,dt):
				combat=true
				wyrm.pose(dive,m,dt)
				continue
			if wyrm is Wyrm:
				if not m.get("roving",false) and (dive.cave.continental or m.round>=2) and m.state not in ["charge","strike"]:
					Borer.start(self,m)
				if m.get("roving",false):
					m.wake=true
					combat=true
					Borer.tick(self,m,dt)
					continue
		elif Ecology.react(self, m, dt, visible):
			if m.state not in ["dig", "burrow", "flee"]:
				_move(m, to_player, dt)
			continue
		if not boss:
			Hunt.remember(self,m,visible,dt)
			if m.state=="strike" and m.pattern in Hunt.LEAPS:
				var prev_p: Vector2 = m.p
				Hunt.step(self,m,dt)
				if m.kind != "bat" and m.p.y > prev_p.y:
					var cap_drop := _bridge_drop(prev_p, m.p.y - prev_p.y)
					if cap_drop < (m.p.y - prev_p.y) - 0.0001:
						m.p.y = prev_p.y + cap_drop
						m.ground = true
				continue
		if visible:
			if not m.wake and m.elite:
				aftermath.gates.arrive(m)
				dive.hud.float_text(m.p+Vector2.UP*34,Elites.HOMES[m.elite][2],Elites.HONEY)
				Sound.fx("roar")
			m.wake = true
			combat = true
		elif distance > notice * 1.65:
			m.wake = false
		if m.state == "charge" or m.state == "strike":
			m.timer -= dt
			if boss and wyrm is Wardens and m.state == "strike":
				wyrm.resolve(self, m)
			if m.timer <= 0.0:
				if m.state == "charge":
					_strike(m)
				else:
					m.state = "idle"
					m.cool = 1.36 if boss else maxf(0.30, 0.58 - 0.06 * float(m.tier))
					if boss and wyrm is Wardens:
						wyrm.finish(self, m)
		elif visible:
			m.facing = -1 if to_player.x < 0.0 else 1
			var attack_range:float=124.0 if m.elite else Hunt.reach(m,stats[4])
			if m.cool <= 0.0 and distance <= attack_range * (1.0 if boss else 0.96):
				_prepare(m)
			else:
				m.state = "walk" if not boss and distance > float(stats[4]) * 0.65 else "idle"
		elif m.alert>0.0 and not boss:
			to_player=Vector2(m.track_x,m.track_y)-m.p
			m.state="walk" if to_player.length()>14 else "idle"
		else:
			m.state = "idle"
		if boss:
			wyrm.pose(dive, m, dt)
		else:
			_move(m, to_player, dt)


func _prepare(m: Dictionary) -> void:
	m.state = "charge"
	m.target = dive.actor
	m.duration = maxf(0.32,STATS[m.kind][6]/float(m.attack_speed))
	if m.kind!="boss":
		m.pattern="bite"
		if Elites.prepare(self,m):return
		if Hunt.mark(self,m):return
	if m.kind == "boss":
		Wyrm.lock(m)
		if wyrm is Wardens:
			wyrm.prepare(self, m)
			return
		m.pattern = "laser" if int(m.round) % 2 == 0 else "quake"
		m.round = int(m.round) + 1
		if m.hp <= m.total * 0.5:
			m.duration *= 0.75
	elif m.kind == "golem":
		m.pattern = "laser"
	if m.pattern == "laser":
		var direction: Vector2 = m.target - m.p
		if direction.length_squared() < 0.001:
			direction = Vector2.LEFT
		m.target = _trace(m.p, direction, STATS[m.kind][4])
	if m.kind=="boss":Voice.play(14,"windup",m.p,dive.actor,-2.)
	elif m.pattern != "bite":
		Sound.fx("charge")
	m.timer = m.duration


func beam_end(m: Dictionary) -> Vector2:
	# A new obstacle can shorten a committed ray, never stretch or redirect it.
	return _trace(m.p, m.target - m.p, m.p.distance_to(m.target))


func _support_at(tip: Vector2, axis: Vector2) -> Vector2i:
	# _trace strides two pixels and returns one pixel before a sample.
	# At an oblique tangent the tip can already be inside a tile corner.
	# Always stop at the first solid, including nonbreakable cover.
	for delta in [0.0, 1.0, 2.2]:
		var cell: Vector2i = dive.tile_at(tip + axis * delta)
		if not dive.cave.solid(cell.x, cell.y):
			continue
		var center: Vector2i = dive.cave.vault
		if cell.y > dive.cave.gate.y and cell.y <= center.y and absi(cell.x - center.x) < 9:
			if dive.cave.can_break_support(cell.x, cell.y):
				return cell
		break
	return dive.NONE


func _supports(m: Dictionary) -> Array[Vector2i]:
	# Only the marked faces inside the open vault can be struck. The floor,
	# seal, outer shell and prospectable veins never inherit the shock wave.
	var result: Array[Vector2i] = []
	if m.kind != "boss" or not _inside():
		return result
	if wyrm is Wardens:
		return wyrm.supports(self, m)
	var center: Vector2i = dive.cave.vault
	if m.pattern == "laser":
		var cell := _support_at(beam_end(m), (m.target - m.p).normalized())
		if cell != dive.NONE:
			result.append(cell)
	elif m.pattern == "quake":
		for offset in QUAKES:
			var cell: Vector2i = dive.tile_at(m.target + Vector2(offset, 0))
			if absi(cell.x - center.x) >= 9:
				continue
			for y in [center.y, center.y - 1]:
				if dive.cave.can_break_support(cell.x, y):
					result.append(Vector2i(cell.x, y))
					break
	return result


func _strike(m: Dictionary) -> void:
	if m.kind!="boss" and m.pattern in Elites.SKILLS:
		Elites.strike(self,m)
		return
	if m.kind!="boss" and m.pattern in Hunt.LEAPS:
		Hunt.start(self,m)
		return
	if m.kind == "boss" and wyrm is Wardens:
		wyrm.strike(self, m)
		return
	m.state = "strike"
	m.timer = 0.26
	var stats: Array = STATS[m.kind]
	var hit := false
	var danger := Color("ff6754")
	# Resolve cover before breaking the obstacle. A wall protects against
	# the current beam, even when its own fracture exposes the next one.
	var clear := _visible(m.p, dive.actor)
	match m.pattern:
		"laser":
			m.target = beam_end(m)
			var nearest := Geometry2D.get_closest_point_to_segment(dive.actor, m.p, m.target)
			hit = nearest.distance_to(dive.actor) <= 11.0
			if m.kind == "boss":
				m.after = 0.29
			else:
				dive.view.beam(m.p, m.target, danger, 2.0, 0.28)
			dive.view.burst(m.target, danger, 10, 54)
			if m.kind=="boss":Voice.play(14,"attack",m.p,dive.actor)
			else:Sound.fx("blast")
		"quake":
			m.after = 0.56
			for offset in QUAKES:
				var floor_pos := Vector2(m.target.x + offset, wyrm.floor_y(dive) - 1)
				if absf(floor_pos.x - dive.center_of(dive.cave.vault).x) > 168:
					continue
				dive.view.burst(floor_pos, danger, 16, 83)
				if absf(floor_pos.x - dive.actor.x) <= 12.0 and dive.actor.y >= floor_pos.y - 57.0:
					hit = true
			dive.view.quake(2.8)
			Voice.play(14,"impact",m.target,dive.actor)
		_:
			hit = dive.actor.distance_to(m.p) <= float(stats[4])
			dive.view.ring(m.p, danger, stats[4], 0.18)
	if m.kind == "boss":
		for cell in _supports(m):
			dive.break_support(cell)
	if hit and clear and not m.get("brace", false):
		dive.hurt(roundf(float(stats[2]) * _difficulty*m.damage_scale), m.p, "遭遇" + str(stats[0]))


func _free(p: Vector2) -> bool:
	var a: Vector2i = dive.tile_at(p - Vector2(5.99, 6.99))
	var b: Vector2i = dive.tile_at(p + Vector2(5.99, 6.99))
	# The sanctuary wards keep ordinary creatures from dropping through
	# the gate and obscuring its two deliberately telegraphed attacks.
	if b.y >= dive.cave.gate.y and b.y <= dive.cave.vault.y and absi(b.x - dive.cave.gate.x) < 9:
		return false
	return not (dive.cave.solid(a.x, a.y) or dive.cave.solid(b.x, b.y)
		or dive.cave.solid(a.x, b.y) or dive.cave.solid(b.x, a.y))


func _bridge_drop(p: Vector2, drop: float) -> float:
	if dive == null or drop <= 0.0:
		return drop
	var best := drop
	var foot_y := p.y + MOB_FOOT_Y
	# 1. Locked depth safety-grate bridge at field_kit.cap * TILE (never warp monsters below cap)
	if "field_kit" in dive and dive.field_kit != null and dive.cave != null:
		var kit = dive.field_kit
		var combat_empty: bool = (not ("combat_tuning" in dive)) or dive.combat_tuning.is_empty()
		if int(kit.cap) < int(dive.cave.depth) and combat_empty:
			var cap_y := float(kit.cap) * 20.0
			if foot_y <= cap_y + 2.0:
				var gap := maxf(0.0, cap_y - foot_y)
				if gap < best:
					best = gap
	# 2. One-way world bridges, decks, and buoyant platforms via rail()
	if "rope" in dive and dive.rope != null:
		var saved_center: Vector2 = dive.rope.center
		var player_foot_y := 9.0
		var dscript: Variant = dive.get_script()
		if dscript != null and dscript.get_script_constant_map().has("FOOT"):
			player_foot_y = float(dive.FOOT.y)
		dive.rope.center = Vector2(p.x, foot_y - player_foot_y)
		var r := best
		if "mechanisms" in dive and dive.mechanisms != null:
			r = clampf(float(dive.mechanisms.rail(dive, r)), 0.0, r)
		if "lifeboat" in dive and dive.lifeboat != null:
			r = clampf(float(dive.lifeboat.rail(dive, r)), 0.0, r)
		if "depth_events" in dive and dive.depth_events != null:
			r = clampf(float(dive.depth_events.rail(dive, r)), 0.0, r)
		if "saga" in dive and dive.saga != null:
			r = clampf(float(dive.saga.rail(dive, r)), 0.0, r)
		if "wilds" in dive and dive.wilds != null:
			r = clampf(float(dive.wilds.rail(dive, r)), 0.0, r)
		if "reef" in dive and dive.reef != null:
			r = clampf(float(dive.reef.rail(dive, r)), 0.0, r)
		if "convoy" in dive and dive.convoy != null:
			r = clampf(float(dive.convoy.rail(dive, r)), 0.0, r)
		dive.rope.center = saved_center
		best = minf(best, r)
	return best


func _has_bridge_floor(p: Vector2, probe: float = 2.0) -> bool:
	return _bridge_drop(p, probe) < probe - 0.001


func _move(m: Dictionary, to_player: Vector2, dt: float) -> void:
	var speed: float = 25.0 if m.state == "warm" else (STATS[m.kind][3] if m.state == "walk" else 0.0)
	if m.kind == "golem" and m.state == "walk" and dive.cave.fluid_at(m.p + Vector2(0, 5.5)) == "lava":
		speed = 0.0
		m.state = "idle"
	var flying: bool = m.kind == "bat" and m.state not in ["soaked", "stun"]
	var thrust:=Hunt.speed(self,m,to_player,speed)
	# Hunt.speed halts over >=5-tile open pits because it only checks cave.solid().
	# When a safety-grate or one-way bridge spans the pit ahead, allow ground patrol across it!
	if not flying and m.ground and speed > 0.0 and absf(thrust.x) <= 0.001 and m.kind in ["crab", "mole", "golem"] and absf(to_player.x) > 1.0:
		var dir_x := signf(to_player.x)
		var ahead: Vector2 = Vector2(m.p) + Vector2(dir_x * 10.0, 0.0)
		if _has_bridge_floor(ahead, 4.0) and (m.kind == "golem" or dive.cave.fluid_at(ahead + Vector2(0.0, 11.0)) != "lava"):
			thrust.x = dir_x * speed * float(m.speed_scale)
	if m.state=="warm":thrust.x=m.facing*speed
	m.vel.x = move_toward(m.vel.x, thrust.x, 340.0 * dt)
	if flying:
		m.vel.y = move_toward(m.vel.y, thrust.y, 310.0 * dt)
	else:
		m.vel.y = minf(152.0, m.vel.y + 345.0 * dt)
		if m.ground and speed > 0.0 and m.kind == "slime" and to_player.y < 10.0:
			m.vel.y = -101.0
	var x_next: Vector2 = m.p + Vector2(m.vel.x * dt, 0)
	if _free(x_next):
		m.p = x_next
	elif m.kind != "bat" and m.ground and speed > 0.0:
		m.vel.y = -124.0
	var dy: float = m.vel.y * dt
	var step_y: float = _bridge_drop(m.p, dy) if (not flying and dy > 0.0) else dy
	var on_bridge: bool = (not flying and dy > 0.0 and step_y < dy - 0.0001)
	var y_next: Vector2 = m.p + Vector2(0, step_y)
	m.ground = false
	if _free(y_next):
		m.p = y_next
		if on_bridge:
			m.ground = true
			m.vel.y = 0.0
	else:
		m.ground = m.vel.y > 0
		m.vel.y = 0.0
	if not flying and m.state == "walk" and speed > 0.0:
		if not m.has("_stuck_x"):
			m["_stuck_x"] = m.p.x
			m["_stuck_t"] = 0.0
		if absf(m.p.x - float(m["_stuck_x"])) < 2.5:
			m["_stuck_t"] = float(m["_stuck_t"]) + dt
			if float(m["_stuck_t"]) >= 0.40:
				var dir_x := signf(thrust.x) if absf(thrust.x) > 0.1 else (signf(to_player.x) if absf(to_player.x) > 0.1 else float(m.facing))
				if _free(m.p + Vector2(dir_x * 8.0, -20.0)):
					m.vel.y = -148.0
					m.vel.x = dir_x * maxf(52.0, speed * 1.4)
				m["_stuck_t"] = 0.0
				m["_stuck_x"] = m.p.x
		else:
			m["_stuck_t"] = 0.0
			m["_stuck_x"] = m.p.x
	elif m.has("_stuck_t"):
		m["_stuck_t"] = 0.0
		m["_stuck_x"] = m.p.x
