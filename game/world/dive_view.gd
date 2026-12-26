extends Node2D
## Renders the 480 × 270 pixel-art stage. Text and actionable controls live
## on the unscaled HUD instead, so Chinese characters stay sharp.

const ImpactArt = preload("res://game/art/impact_art.gd")
const Accent = preload("res://game/art/combat_accent.gd")
const WeaponFX = preload("res://game/art/weapon_fx.gd")
const Magazines = preload("res://game/world/magazines.gd")
const Lighting = preload("res://game/world/dive_illumination.gd")
const Outfit = preload("res://game/core/outfit.gd")
const Bloom = preload("res://game/world/cavern_bloom.gd")
const Inlays = preload("res://game/core/inlays.gd")
const Cast = preload("res://game/art/cast.gd")
const Vista = preload("res://game/art/vista.gd")
const VFX_LOOT_ORB = preload("res://game/art/v23/vfx/vfx_loot_orb_glow.png")
const VFX_SHOCKWAVE = preload("res://game/art/v23/vfx/vfx_shockwave_ring.png")
const VFX_STARBURST = preload("res://game/art/v23/vfx/vfx_impact_starburst.png")
const VFX_SMOKE := [
	preload("res://game/art/v23/vfx/vfx_smoke_cloud_0.png"),
	preload("res://game/art/v23/vfx/vfx_smoke_cloud_1.png"),
	preload("res://game/art/v23/vfx/vfx_smoke_cloud_2.png"),
]
const VFX_ROCK_SHARDS := [
	preload("res://game/art/v23/vfx/vfx_rock_shard_0.png"),
	preload("res://game/art/v23/vfx/vfx_rock_shard_1.png"),
	preload("res://game/art/v23/vfx/vfx_rock_shard_2.png"),
]
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
const VFX_BOMB_CORE: Texture2D = preload("res://game/art/v38/vfx/vfx_bomb_core.png")
const VFX_BOMB_RING: Texture2D = preload("res://game/art/v38/vfx/shockwave_ring.png")
const TETHER_WINCH_RIG: Texture2D = preload("res://game/art/v35/props/tether_winch_rig.png")
const TETHER_WINCH_DRUM: Texture2D = preload("res://game/art/v35/props/tether_winch_drum.png")
const TETHER_CONSOLE: Texture2D = preload("res://game/art/v35/props/tether_console.png")
const INK := Color("101728")
const AMBER := Color("ffc363")
const MINT := Color("6ee6c2")
const RED := Color("ff7160")
const CREAM := Color("fff1d5")
const SCREEN := Rect2(-36, -35, 552, 355)
const HOSTILE_SCREEN := Rect2(-96, -96, 672, 462)
var dive
var cam := Vector2.ZERO
var _focus := Vector2.ZERO
var _shake := 0.0
var _impulse := Vector2.ZERO
var _kick := Vector2.ZERO
var _effects: Array = []
var _pieces: Array = []
var _bubble_clip:=preload("res://game/world/bubble_clip.gd").new()
var _rng := RandomNumberGenerator.new()
var _light := Lighting.new()
var _wild := Node2D.new()
var _fallen:=Node2D.new()
var _hostiles := Node2D.new()
var _cable_layer: Lighting.Pass
var _airborne:=false
var _landing_at:=-1.0
var _walk_phase:=0.0
var _prev_actor_x:=0.0
var _has_prev_actor:=false
var _pilot: Lighting.Figure
var survey_orb:=preload("res://game/world/survey_orb.gd").new()
const CRISP_SHADER = preload("res://game/art/pixel_crisp.gdshader")
var _shards: Lighting.Pass
var _guardian: Lighting.Pass
var _cutout: ImageTexture
var _last_cells:=PackedByteArray()
var _radiance: Lighting.Pass
var _weapons: Lighting.Pass
var _overlay: Lighting.Pass
var _bio_pos := PackedVector4Array()
var _bio_col := PackedVector4Array()
var _bio_entries: Array = []


func setup(screen) -> void:
	dive = screen
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var stage_mat := ShaderMaterial.new()
	stage_mat.shader = CRISP_SHADER
	material = stage_mat
	# Ordering is part of the game. The cable crosses the guardian, and
	# foreground water and visibility still cover every moving sprite.
	_shards = _light.pass_layer(self, "ContactSpray", _draw_ordnance)
	_shards.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var spray_mat := ShaderMaterial.new()
	spray_mat.shader = CRISP_SHADER
	_shards.material = spray_mat
	_guardian = _light.pass_layer(self, "Guardian", _draw_guardian)
	_guardian.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var guardian_mat := ShaderMaterial.new()
	guardian_mat.shader = CRISP_SHADER
	_guardian.material = guardian_mat
	_radiance = _light.pass_layer(self, "WeaponLight", _draw_radiance)
	_radiance.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_radiance.material = glow
	_fallen.name="Fallen"
	add_child(_fallen)
	_wild.name = "Wildlife"
	add_child(_wild)
	_cable_layer = _light.pass_layer(self, "Tether", _draw_cable)
	_cable_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_hostiles.name = "Hostiles"
	add_child(_hostiles)
	# A shot is legible against the target even at point-blank range.
	# Keep the pilot, wrist and tether socket in front of every flash.
	_weapons = _light.pass_layer(self, "Weapons", _draw_weapons)
	_weapons.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_weapons.material = stage_mat
	_pilot = _light.figure(self, self, Lighting.Role.PILOT)
	_pilot.name = "Pilot"
	_overlay = _light.pass_layer(self, "Foreground", _draw_surface_fx)
	_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var overlay_mat := ShaderMaterial.new()
	overlay_mat.shader = CRISP_SHADER
	_overlay.material = overlay_mat
	_rng.seed = int(Game.s.seed_id)
	_focus = _target()
	cam = _focus.round()
	dive.rope.hose.advance(dive.rope, 0.0, dive.facing, dive.climbing, dive.suspended)


func _target() -> Vector2:
	var point: Vector2 = dive.actor - Vector2(240, 124)
	point.x += clampf(dive.vel.x * 0.21, -22, 22)
	point.y += clampf(dive.vel.y * 0.085, -12, 14)
	if dive.fauna.boss_active and dive.fauna.guardian.get("roving",false):
		# A wide pass can start outside a pilot-centred viewport. Keep the
		# incoming drill in the side margin, with a dead zone over the shaft.
		var delta:Vector2=dive.fauna.guardian.p-dive.actor
		var lead:=Vector2(signf(delta.x)*clampf(absf(delta.x)-153.,0.,122.),
			signf(delta.y)*clampf(absf(delta.y)-55.,0.,74.))
		point=dive.actor-Vector2(240,132)+lead
	elif dive.fauna.boss_active:
		var arena: Vector2 = dive.center_of(dive.cave.vault)
		point = Vector2(arena.x - 240, arena.y - 197)
	elif not dive.fauna.free_guard.active.is_empty():
		var field: Dictionary = dive.fauna.free_guard.active
		if field.has("crush") and field.p.distance_squared_to(dive.actor)<280.*280.:
			# Keep the working shoulder in frame without losing the pilot.
			var gap:Vector2=field.p-dive.actor
			var lead:=Vector2(clampf(gap.x*.43,-88.,88.),clampf(gap.y*.48-16.,-61.,52.))
			point=dive.actor-Vector2(240,132)+lead
		elif not field.get("field_chasing",false):
			# Give taller silhouettes room above the weapons and keep the
			# pilot's boots above the meter on a steep chase.
			var gap: Vector2 = field.p - dive.actor
			var lead := Vector2(clampf(gap.x*.32,-67.,67.),clampf(gap.y*.48-7.,-65.,54.))
			point = dive.actor - Vector2(240,132) + lead
	elif not dive.fauna.aftermath.events.is_empty():
		# Ease back to free movement as the embers fade. Pulling out of
		# the chamber always releases the camera, even during a long finale.
		for event in dive.fauna.aftermath.events:
			if event.kind!="boss" or event.shell:continue
			var body:Vector2=dive.fauna.aftermath.GateBody.center(event,clampf(event.age/event.life,0.,1.))
			var delta:Vector2=body-dive.actor
			var weight:=smoothstep(.0,.36,event.life-event.age)
			if event.get("field",false) or Game.s.world.get("fractured_doors",false):
				var pair:=Vector2(clampf(delta.x*.61,-153,153),clampf(delta.y*.62,-79,85))
				point=point.lerp(dive.actor-Vector2(240,131)+pair,weight)
			else:
				var stage:Vector2=dive.center_of(dive.cave.vault)-Vector2(240,197)
				# A defeated canopy rises; the whale and furnace sink. Bias only
				# the last part of a shot, without pushing the pilot off screen.
				var lift:=smoothstep(.0,.40,event.age)
				var rim:=clampf(body.y-stage.y,83.,192.)
				stage.y+=clampf((body.y-stage.y-rim)*lift,-33.,33.)
				var pilot:Vector2=dive.actor-stage
				weight*=smoothstep(12.,42.,minf(pilot.y,270.-pilot.y))
				point=point.lerp(stage,weight)
			break
	# Keep the entire tool and helmet inside the frame at the bedrock edge.
	var left: float = -(dive.cave.half_width + 1) * dive.TILE
	var right: float = (dive.cave.half_width + 2) * dive.TILE - 480
	point.x = clampf(point.x, left, right)
	return point


func tick(dt: float) -> void:
	if dive.grounded and _airborne:
		_landing_at=dive.elapsed
	_airborne=not dive.grounded and dive.vel.y>100 and not dive.wet()
	if _has_prev_actor:
		var dx_px := absf(dive.actor.x - _prev_actor_x)
		if dive.grounded and not dive.climbing and not dive.submerged and dx_px > 0.005:
			# Advance walk cycle strictly 1:1 with ground displacement at size=1.0 (zero foot-sliding!)
			_walk_phase = fposmod(_walk_phase + dx_px / Cast.Robot.WALK_CYCLE_PX, 1.0)
	_prev_actor_x = dive.actor.x
	_has_prev_actor = true
	dive.rope.hose.advance(dive.rope, dt, dive.facing, dive.climbing, dive.suspended)
	_focus = _focus.lerp(_target(), 1.0 - exp(-dt * (24.0 if dive.recovering else 10.0)))
	var offset := Vector2(_rng.randf_range(-_shake, _shake), _rng.randf_range(-_shake, _shake))
	# A short directional impulse followed by a damped return. Unlike
	# camera noise this has a readable direction and a single overshoot.
	if Game.settings.get("motion",true):
		var h:=minf(dt,1.0/30.0)
		_impulse+=(-_kick*1150.0-_impulse*34.0)*h
		_kick=(_kick+_impulse*h).limit_length(5.6)
	else:
		_impulse=Vector2.ZERO
		_kick=Vector2.ZERO
	cam = (_focus + offset + _kick).round()
	survey_orb.advance(dive,dt)
	_shake = maxf(0.0, _shake - dt * 12.5)
	for i in range(_pieces.size() - 1, -1, -1):
		var bit: Dictionary = _pieces[i]
		bit.life -= dt
		if bit.life <= 0.0:
			_pieces.remove_at(i)
		else:
			bit.v.y += dt * bit.g
			bit.p += bit.v * dt
			if bit.has("spin"):
				bit.rot = float(bit.get("rot", 0.0)) + float(bit.spin) * dt
			if bit.get("smoke", false):
				bit.v *= exp(-dt * 2.4)
				bit.size = float(bit.size) + float(bit.get("grow", 16.0)) * dt
			if bit.has("fluid") and not bubble_fits(bit.p,bit.fluid):_pieces.remove_at(i)
	for i in range(_effects.size() - 1, -1, -1):
		var e: Dictionary = _effects[i]
		e.age += dt
		if e.age >= e.ttl:
			_effects.remove_at(i)
	queue_redraw()


func impact_options()->Dictionary:
	return {}


func impact(at:Vector2,axis:Vector2,style:String,color:Color,force:float,life:float,
		origin:=Vector2.INF,critical:=false)->void:
	var fx:Dictionary=impact_options()
	if axis.is_zero_approx():axis=Vector2.RIGHT
	axis=axis.normalized()
	_effects.append({"kind":"impact","a":at,"axis":axis,"origin":origin if origin.is_finite() else at,
		"age":0.0,"ttl":life*float(fx.get("duration",1.0)),"style":style,"force":force,
		"color":color,"sparks":float(fx.get("sparks",1.0)),"critical":critical})
	if not Game.settings.get("motion",true):return
	var kick:float=force*float(fx.get("shake",1.0))
	if ImpactArt.FORCE.has(style):
		# A rapid burst or a row of pierced targets shouldn't throw the
		# camera as far as the guardian's own ground slam.
		kick*=.52 if critical else .30
	_impulse=(_impulse+axis*98.0*kick).limit_length(512)


func accent(style:String,at:Vector2,axis:Vector2,tone:Color,duration:float)->void:
	if axis.is_zero_approx():axis=Vector2.RIGHT
	_effects.append({"kind":"accent","style":style,"a":at,"axis":axis,"color":tone,
		"age":0.0,"ttl":duration})
	if Game.settings.motion:
		_impulse=(_impulse-axis*(156 if style=="counter" else 101)*float(impact_options().get("shake",1))).limit_length(480)


func quake(power: float) -> void:
	if not Game.settings.get("motion", true):
		return
	_shake = maxf(_shake, power)


func burst(p: Vector2, color: Color, count: int, force: float) -> void:
	for i in count:
		var angle := _rng.randf_range(-PI - 0.35, 0.35)
		var dir := Vector2.from_angle(angle)
		var v := dir * force * _rng.randf_range(0.38, 1.3)
		var start := p + dir * _rng.randf_range(2.0, 5.5)
		var tint := color.lerp(CREAM, _rng.randf() * 0.45).darkened(_rng.randf() * 0.18)
		_pieces.append({"p": start, "life": _rng.randf_range(0.18, 0.48), "v": v,
			"size": mini(count, _rng.randi_range(1, 3)), "tint": tint, "g": 151.0})


func spawn_rock_debris(origin: Vector2, kind: String = "rock", count: int = 8) -> void:
	var tint := Color.WHITE
	var smoke_tint := Color("d6cbbd")
	match kind:
		"lava", "magma", "obsidian":
			tint = Color("ffbe98")
			smoke_tint = Color("ff925c")
		"ice", "icicle":
			tint = Color("bfefff")
			smoke_tint = Color("d8f4ff")
		"sand":
			tint = Color("f0c690")
			smoke_tint = Color("e8cf9d")
		"dense":
			tint = Color("a6c6d9")
			smoke_tint = Color("b7c9d4")
		"crystal", "spire":
			tint = Color("a8f5ff")
			smoke_tint = Color("c2e8ff")
	for i in count:
		var angle := _rng.randf_range(-PI * 0.98, -0.02)
		var speed := _rng.randf_range(38.0, 128.0)
		var start := origin + Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-6.0, 4.0))
		var life := _rng.randf_range(0.45, 0.92)
		_pieces.append({
			"p": start,
			"v": Vector2.from_angle(angle) * speed,
			"g": _rng.randf_range(190.0, 290.0),
			"life": life,
			"max_life": life,
			"size": _rng.randf_range(7.0, 13.0),
			"tint": tint,
			"tex": _rng.randi_range(0, VFX_ROCK_SHARDS.size() - 1),
			"rot": _rng.randf_range(0.0, TAU),
			"spin": _rng.randf_range(-9.0, 9.0),
		})
	var puff_count := maxi(3, count / 2)
	for j in puff_count:
		var ang := _rng.randf_range(-PI, 0.0)
		var spd := _rng.randf_range(12.0, 46.0)
		var s_life := _rng.randf_range(0.48, 0.95)
		_pieces.append({
			"p": origin + Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-6.0, 4.0)),
			"v": Vector2.from_angle(ang) * spd,
			"g": -18.0,
			"life": s_life,
			"max_life": s_life,
			"size": _rng.randf_range(14.0, 22.0),
			"grow": _rng.randf_range(12.0, 22.0),
			"tint": smoke_tint,
			"smoke": true,
			"frame": _rng.randi_range(0, VFX_SMOKE.size() - 1),
			"rot": _rng.randf_range(0.0, TAU),
			"spin": _rng.randf_range(-1.4, 1.4),
		})


func spawn_magma_plume(origin: Vector2, count: int = 5) -> void:
	for j in count:
		var s_life := _rng.randf_range(0.55, 1.05)
		_pieces.append({
			"p": origin + Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-4.0, 4.0)),
			"v": Vector2(_rng.randf_range(-26.0, 26.0), _rng.randf_range(-68.0, -28.0)),
			"g": -22.0,
			"life": s_life,
			"max_life": s_life,
			"size": _rng.randf_range(16.0, 26.0),
			"grow": _rng.randf_range(16.0, 26.0),
			"tint": Color("ff8c4a") if j % 2 == 0 else Color("ffe08c"),
			"smoke": true,
			"frame": _rng.randi_range(0, VFX_SMOKE.size() - 1),
			"rot": _rng.randf_range(0.0, TAU),
			"spin": _rng.randf_range(-1.8, 1.8),
		})
	spawn_rock_debris(origin, "magma", maxi(3, count))


func bubble_fits(p:Vector2,fluid:String)->bool:
	return _bubble_clip.fits(dive.cave,p,fluid)


func bubbles(p: Vector2, fluid: String) -> void:
	# Check the source before jitter so a dry mouth beside a pool cannot
	# emit across its edge. A narrow channel may still fit a central bead.
	if not bubble_fits(p,fluid):return
	var at:=p+Vector2(_rng.randf_range(-5.,5.),0)
	if not bubble_fits(at,fluid):at=p
	var tint := Color("88ebff")
	if fluid == "swamp":
		tint = Color("cef087")
	elif fluid == "lava":
		tint = Color("ffba5e")
	_pieces.append({"p":at,"fluid":fluid,"life":0.7,
		"v": Vector2(_rng.randf_range(-9, 9), -16), "size": 2, "tint": tint, "g": -28.0})


func beam(p: Vector2, tip: Vector2, color: Color, width: float, life: float) -> void:
	_effects.append({"kind": "beam", "a": p, "b": tip, "color": color,
		"size": width, "ttl": life, "age": 0.0})


func ring(p: Vector2, color: Color, radius: float, life: float) -> void:
	_effects.append({"kind": "ring", "a": p, "color": color, "size": radius, "ttl": life, "age": 0.0})


func bomb_blast(p: Vector2, radius: float = 58.0) -> void:
	_effects.append({"kind": "bomb_blast", "a": p, "color": Color("ff9e4a"), "size": radius, "ttl": 0.44, "age": 0.0})
	ring(p, Color("ffc879"), radius, 0.30)
	burst(p, Color("ffbf67"), 24, 98)
	spawn_rock_debris(p, "magma", 8)
	quake(4.0)


func slash(p: Vector2, direction: Vector2, radius: float) -> void:
	_effects.append({"kind": "slash", "a": p, "phi": direction.angle(), "color": Color("ffbd6a"),
		"size": radius, "ttl": 0.20, "age": 0.0})


func _draw() -> void:
	if survey_orb.active:survey_orb.aim_at(dive)
	var t: float = dive.elapsed
	var feet: Vector2 = dive.actor + dive.FOOT
	dive.cave.render(self, cam, feet, t)
	if "sight" in dive:preload("res://game/world/assay.gd").paint(self,dive,cam,t)
	if "current" in dive:
		preload("res://game/world/wind_art.gd").paint(dive,self,cam,t)
		preload("res://game/world/shrine_art.gd").paint(dive,self,cam,t)
	if "ambience" in dive:dive.ambience.paint(self,dive,cam,t)
	if "harvest" in dive:dive.harvest.paint(self,dive,cam,t)
	if "saga" in dive:dive.saga.paint(dive,self,cam,t)
	if "convoy" in dive:dive.convoy.paint(dive,self,cam,t)
	if "wilds" in dive:dive.wilds.paint(dive,self,cam,t)
	if "reef" in dive:dive.reef.paint(dive,self,cam,t)
	if "trek" in dive:dive.trek.paint(dive,self,cam,t)
	if "trials" in dive:dive.trials.paint(dive,self,cam,t)
	if "lifeboat" in dive:dive.lifeboat.paint(dive,self,cam,t)
	if "hearth" in dive:dive.hearth.paint(dive,self,cam,t)
	if "depth_events" in dive:dive.depth_events.paint(dive,self,cam,t)
	if "shops" in dive:dive.shops.paint(self,dive,cam,t)
	if "free_guard" in dive.fauna:dive.fauna.free_guard.paint_rift(self,dive,cam,t)
	var home_origin: Vector2 = dive.rope.home_anchor if "home_anchor" in dive.rope else dive.rope.anchor
	var home_rig: Vector2 = (home_origin + dive.FOOT - cam).round()
	if home_rig.y > -1 and home_rig.y < 372 and is_zero_approx(home_origin.y + dive.FOOT.y):
		_surface(home_rig, t)
	elif not (dive.rope.has_method("is_reanchored") and dive.rope.is_reanchored()):
		var rig: Vector2 = (dive.rope.anchor + dive.FOOT - cam).round()
		if rig.y > -1 and rig.y < 372:
			# Short test-rig anchors hang from rock, never draw a ship underground.
			_box(rig,-7,-15,14,7,INK)
			_box(rig,-5,-14,10,3,AMBER)
			_box(rig,-2,-11,4,4,CREAM)
	# The immense upper coil must never hide the pilot's escape route.
	_shards.queue_redraw()
	_guardian.queue_redraw()
	dive.fauna.aftermath.paint(self,cam,t)
	dive.fauna.aftermath.remains.display(_fallen,cam)
	dive.fauna.paint_hunts(self,cam,t)
	# Ground shock fronts sit behind the enemies.
	for event in _effects:
		if event.kind=="impact" and not ImpactArt.FORCE.has(event.style):
			ImpactArt.draw(self,cam,event)
	_light.gather(dive,cam)
	_wildlife()
	_radiance.queue_redraw()
	_cable_layer.queue_redraw()
	var n := 0
	for m in dive.fauna.mobs:
		if m.kind=="boss" or not HOSTILE_SCREEN.has_point(m.p-cam):
			continue
		var actor := _instance(_hostiles,n,Lighting.Role.HOSTILE)
		actor.point = ((m.p-cam)*3.0).round()/3.0
		actor.m = m
		var base: Vector2 = m.p+Vector2(0,7)
		var size := Vector2(12,10) if m.kind=="mole" else Vector2(9,8)
		if m.has("hunt"):size=Vector2(19,16)
		if m.elite:size*=1.56
		var axis := _light.prepare(actor,dive,cam,base-Vector2(0,size.y),size)
		_ground_shade(base,size.x,axis)
		n += 1
	_unused(_hostiles,n)
	_weapons.queue_redraw()
	_pilot.point = ((feet-cam)*3.0).round()/3.0
	var direction := _light.prepare(_pilot,dive,cam,feet-Vector2(0,11.5),Vector2(8.0,11.5))
	if feet.y>0:
		_ground_shade(feet,9.5,direction)
	_overlay.queue_redraw()


func _instance(layer: Node2D, index: int, role: int) -> Lighting.Figure:
	if layer.get_child_count()<=index:
		return _light.figure(layer,self,role)
	return layer.get_child(index) as Lighting.Figure


func _unused(layer: Node2D, from: int) -> void:
	for j in range(from,layer.get_child_count()):
		var old := layer.get_child(j) as Lighting.Figure
		if old.visible:
			old.hide()
			old.probe = Vector2.INF
			old.m = {}


func _ground_shade(feet: Vector2, radius: float, axis: Vector2) -> void:
	if dive.cave.tile(floori(feet.x/20.0),floori((feet.y-6.0)/20.0))=="sand":return
	var x := floori(feet.x/20)
	var y := ceili((feet.y-3)/20.0)
	var surface := y*20.0
	if surface-feet.y>29:return
	if not dive.cave.solid(x,y):
		y+=1
		surface+=20
		if surface-feet.y>29 or not dive.cave.solid(x,y):return
	_light.shadow(self,Vector2(feet.x,surface)-cam,radius,axis,maxf(0,surface-feet.y))


func _wildlife() -> void:
	var n := 0
	if dive.life and not dive.fauna.boss_active and dive.fauna.free_guard.active.is_empty():
		for m in dive.life.actors:
			if not m.awake or not SCREEN.has_point(m.p-cam):
				continue
			var actor := _instance(_wild,n,Lighting.Role.SPECIMEN)
			n+=1
			actor.m=m
			var size: Vector2=m.size*.5
			var axis:=_light.prepare(actor,dive,cam,m.p,size)
			if m.kind in [0,1,2,4,6]:
				_ground_shade(m.root,size.x*.86,axis)
	_unused(_wild,n)


func _terrain_mask(c:CanvasItem,enabled:bool)->void:
	var mat:ShaderMaterial=c.material
	mat.set_shader_parameter("cave_masked",enabled)
	if not enabled:return
	# 480 × 270 viewport plus one tile on every exposed edge. Contents
	# can change at a fixed camera location (drilling, falling rocks).
	const COLS:=26
	const ROWS:=16
	var grid:Vector2i=dive.tile_at(cam)
	var bytes:=PackedByteArray()
	bytes.resize(COLS*ROWS)
	for y in ROWS:
		for x in COLS:
			bytes[y*COLS+x]=0 if dive.cave.solid(grid.x+x,grid.y+y) else 255
	if bytes!=_last_cells:
		var img:=Image.create_from_data(COLS,ROWS,false,Image.FORMAT_R8,bytes)
		if _cutout==null:
			_cutout=ImageTexture.create_from_image(img)
		else:_cutout.update(img)
		_last_cells=bytes
	mat.set_shader_parameter("cave_cells",_cutout)
	var size:=Vector2(COLS,ROWS)*20.
	var base:Vector2=cam-Vector2(grid)*20.-global_position/global_scale
	var rate:=Vector2.ONE/(size*global_scale)
	mat.set_shader_parameter("cave_mapping",Vector4(rate.x,rate.y,base.x/size.x,base.y/size.y))


func _bio_visible(cell: Vector2i) -> bool:
	if not ("sight" in dive) or dive.sight == null:
		return true
	var vis: PackedByteArray = dive.sight.visible
	var w: int = dive.cave.width
	var hw: int = dive.cave.half_width
	var max_y: int = dive.cave.depth
	for d: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var q := cell + d
		if q.y < 0 or q.y > max_y or absi(q.x) > hw:
			continue
		var idx := q.y * w + q.x + hw
		if idx >= 0 and idx < vis.size() and vis[idx] != 0:
			return true
	return false


func _bio_add(cull: Rect2, focus: Vector2, p: Vector2, radius: float, intensity: float,
		col: Color, softness: float, priority: float) -> void:
	if p.y < -12.0 or radius <= 1.0 or intensity <= 0.01 or not cull.has_point(p):
		return
	var score := priority * 100000.0 - p.distance_squared_to(focus)
	_bio_entries.append([score, Vector4(p.x, p.y, radius, intensity), Vector4(col.r, col.g, col.b, softness)])


func _gather_bio_lights(mat: ShaderMaterial, eye: Vector2) -> void:
	_bio_entries.clear()
	var cull := Rect2(cam - Vector2(96.0, 96.0), Vector2(672.0, 462.0))
	var t: float = dive.elapsed
	# 1. Bioluminescent flora (glowing caps, flowers, fruit, pearls, hanging stems)
	if "flora" in dive and dive.flora != null:
		for stem in dive.flora._within(cull):
			if not dive.flora._standing(dive.cave, stem):
				continue
			var id: int = int(stem.form)
			var vari: int = int(stem.variation)
			var fruit: bool = not stem.meal.is_empty()
			var flower: bool = id >= 8 and id < 12
			var cap: bool = id >= 12 and id < 16
			var pearl: bool = id in [20, 22, 26]
			var hang_glow: bool = id >= 30 and vari % 4 == 0
			var wet_glow: bool = id in [18, 19] and vari % 3 == 1
			if not (flower or cap or pearl or fruit or hang_glow or wet_glow):
				continue
			if not _bio_visible(stem.cell):
				continue
			var sp: Vector2 = stem.point(0.65)
			var zone: int = clampi(int(stem.habitat), 0, Bloom.GLOW.size() - 1)
			var base_col: Color = Bloom.GLOW[zone]
			if flower:
				base_col = base_col.lerp(Color("ffaa66"), 0.55)
			elif cap:
				base_col = base_col.lerp(Color("72ffd8"), 0.40)
			elif fruit:
				base_col = base_col.lerp(Color("ffd978"), 0.45)
			var pulse := 0.88 + 0.12 * sin(t * 1.9 + float(vari % 59))
			var rad := 56.0 if (fruit or pearl) else 46.0
			var pwr := (0.82 if (fruit or pearl) else 0.66) * pulse
			_bio_add(cull, eye, sp, rad, pwr, base_col, 0.68, 2.2)
	# 2. Stratum mechanisms (S1 biolum light-roots & spores, S2 valves/vents,
	#    S3 prisms/towers/bounce shrooms, S4 magma vents/magrail/rods, S5 cores/altars/mirrors)
	if "mechanisms" in dive and dive.mechanisms != null:
		var mech = dive.mechanisms
		if mech.s1 != null:
			for r in mech.s1.roots:
				if not _bio_visible(r.cell):
					continue
				var lit: bool = bool(r.get("lit", false))
				var bloom_u: float = float(r.get("bloom", 0.0))
				var rad := lerpf(54.0, 132.0, bloom_u) if lit else 50.0
				var pwr := lerpf(0.62, 1.08, bloom_u) if lit else 0.58
				_bio_add(cull, eye, Vector2(r.pos), rad, pwr, Color("6ef7d2") if lit else Color("54d8c4"), 0.72, 4.0 if lit else 3.0)
			for sp in mech.s1.spores:
				_bio_add(cull, eye, Vector2(sp.pos), 44.0, 0.76, Color("84ffd8"), 0.70, 3.2)
		if mech.s2 != null:
			for v in mech.s2.valves:
				if not _bio_visible(v.cell):
					continue
				var open_v: bool = bool(v.get("open", false))
				_bio_add(cull, eye, Vector2(v.pos), 62.0 if open_v else 38.0, 0.68 if open_v else 0.36, Color("62e8ff"), 0.65, 2.5)
			for vt in mech.s2.vents:
				if _bio_visible(vt.cell):
					_bio_add(cull, eye, Vector2(vt.pos), 54.0, 0.54, Color("74f0ff"), 0.65, 2.3)
		if mech.s3 != null:
			for pr in mech.s3.prisms:
				if not _bio_visible(pr.cell):
					continue
				var hot: bool = float(pr.get("lit_t", 0.0)) > 0.0
				_bio_add(cull, eye, Vector2(pr.pos), 88.0 if hot else 54.0, 0.96 if hot else 0.58, Color("84f4ff"), 0.68, 3.5 if hot else 2.8)
			for tw in mech.s3.towers:
				if not _bio_visible(tw.cell):
					continue
				var on_tw: bool = bool(tw.get("active", false))
				_bio_add(cull, eye, Vector2(tw.pos), 118.0 if on_tw else 46.0, 0.98 if on_tw else 0.42, Color("78ffca"), 0.72, 3.8 if on_tw else 2.5)
			for sh in mech.s3.shrooms:
				if _bio_visible(sh.cell):
					_bio_add(cull, eye, Vector2(sh.pos), 66.0, 0.78, Color("cc8cff"), 0.70, 2.8)
		if mech.s4 != null:
			for gv in mech.s4.vents:
				if _bio_visible(gv.cell):
					_bio_add(cull, eye, Vector2(gv.pos), 82.0, 0.94, Color("ff8c3e"), 0.64, 3.3)
			for py in mech.s4.pylons:
				if not _bio_visible(py.cell):
					continue
				var on_py: bool = mech.s4.rail_powered or bool(py.get("repaired", false))
				_bio_add(cull, eye, Vector2(py.pos), 88.0 if on_py else 44.0, 0.86 if on_py else 0.42, Color("5cf4ff"), 0.68, 3.3 if on_py else 2.4)
			for rd in mech.s4.rods:
				if _bio_visible(rd.cell):
					_bio_add(cull, eye, Vector2(rd.pos), 76.0, 0.78, Color("ffe268"), 0.64, 3.1)
		if mech.s5 != null:
			for gc in mech.s5.cores:
				if _bio_visible(gc.cell):
					_bio_add(cull, eye, Vector2(gc.pos), 98.0, 0.90, Color("8ca2ff"), 0.74, 3.5)
			for al in mech.s5.altars:
				if not _bio_visible(al.cell):
					continue
				var on_al: bool = bool(al.get("lit", false))
				_bio_add(cull, eye, Vector2(al.pos), 114.0 if on_al else 58.0, 1.02 if on_al else 0.56, al.get("color", Color("ffe282")), 0.74, 4.0 if on_al else 3.0)
			for mr in mech.s5.mirrors:
				if _bio_visible(mr.cell):
					_bio_add(cull, eye, Vector2(mr.pos), 62.0, 0.68, Color("ffe282"), 0.68, 2.8)
	# 3. Bioluminescent creatures, monsters, mid-bosses & bosses
	if "fauna" in dive and dive.fauna != null:
		for m in dive.fauna.mobs:
			if float(m.get("hp", 0.0)) <= 0.0:
				continue
			var mp: Vector2 = m.p
			if not cull.has_point(mp):
				continue
			var kind: String = str(m.get("kind", ""))
			if kind == "boss" and not m.get("field_boss", false) and not dive.fauna.boss_active:
				continue
			if kind != "boss" and not _bio_visible(dive.tile_at(mp)):
				continue
			var col := Color("9eeaff")
			var rad := 46.0
			var pwr := 0.66
			var prio := 3.0
			match kind:
				"bat":
					col = Color("ffc068"); rad = 46.0; pwr = 0.70; prio = 3.2
				"crab":
					col = Color("5cf2ff"); rad = 48.0; pwr = 0.74; prio = 3.2
				"slime":
					col = Color("82ff6b"); rad = 54.0; pwr = 0.82; prio = 3.3
				"golem":
					col = Color("ff7a33"); rad = 72.0; pwr = 0.96; prio = 3.5
				"mole":
					col = Color("ffe074"); rad = 56.0; pwr = 0.82; prio = 3.3
				"gecko":
					col = Color("68f7b8"); rad = 48.0; pwr = 0.74; prio = 3.2
				"hound":
					col = Color("ff4e62"); rad = 54.0; pwr = 0.80; prio = 3.4
				"sun_tail":
					col = Color("ffb652"); rad = 54.0; pwr = 0.78; prio = 3.3
				"tortoise":
					col = Color("6ef2cf"); rad = 92.0; pwr = 0.98; prio = 4.1
				"jelly":
					col = Color("8fd8ff"); rad = 102.0; pwr = 1.04; prio = 4.1
				"chronomoth":
					col = Color("d89cff"); rad = 102.0; pwr = 1.04; prio = 4.1
				"arachnid":
					col = Color("66e0ff"); rad = 102.0; pwr = 1.04; prio = 4.1
				"boss":
					col = Color("ff9e52"); rad = 134.0; pwr = 1.10; prio = 4.3
			if bool(m.get("elite", false)):
				rad *= 1.26
				pwr *= 1.12
				prio += 0.4
			_bio_add(cull, eye, mp, rad, pwr, col, 0.66, prio)
	if "life" in dive and dive.life != null:
		for creature in dive.life.actors:
			if not creature.awake or not cull.has_point(creature.p):
				continue
			if not _bio_visible(dive.tile_at(creature.p)):
				continue
			var lcol: Color = Color("ffc554") if creature.no in [1, 31] else creature.light
			_bio_add(cull, eye, creature.p, 46.0, 0.72, lcol, 0.70, 2.4)
	# 4. Anchor relays, rescue lifeboats, glowing caches & ruin torches
	if "relays" in dive and dive.relays != null:
		for rn in dive.relays.nodes:
			var rpos := Vector2(rn.pos)
			if not cull.has_point(rpos) or not _bio_visible(rn.cell):
				continue
			var unlocked: bool = dive.relays.is_unlocked(Game.s, str(rn.id))
			_bio_add(cull, eye, rpos + Vector2(0.0, -10.0), 108.0 if unlocked else 60.0,
				1.00 if unlocked else 0.62, Color("6bf4ff") if unlocked else Color("ffbe63"), 0.74, 4.0 if unlocked else 3.2)
	if "lifeboat" in dive and dive.lifeboat != null and dive.lifeboat.index >= 0:
		var lb_p: Vector2 = dive.lifeboat.anchor
		if cull.has_point(lb_p) and _bio_visible(dive.tile_at(lb_p)):
			var lb_col: Color = dive.lifeboat.COLORS[clampi(dive.lifeboat.index, 0, dive.lifeboat.COLORS.size() - 1)]
			_bio_add(cull, eye, lb_p, 102.0, 0.94, lb_col, 0.74, 4.0)
	for item in dive.caches:
		var cp: Vector2 = dive.cache_pos(item)
		if not cull.has_point(cp) or not _bio_visible(dive.tile_at(cp)):
			continue
		var is_core: bool = item.get("items", {}).has("core")
		var is_fruit: bool = str(item.get("kind", "")) == "fruit"
		_bio_add(cull, eye, cp, 62.0 if is_core else (42.0 if is_fruit else 46.0),
			0.84 if is_core else 0.60, Color("ffd46e") if is_core else (Color("ffad70") if is_fruit else Color("6ee6c2")),
			0.68, 3.0 if is_core else 2.2)
	if dive.cave.sites != null:
		for room in dive.cave.sites.rooms:
			var bounds: Rect2 = dive.cave.sites._rect(room, cam)
			if not Rect2(-96.0, -96.0, 672.0, 462.0).intersects(bounds):
				continue
			if room.micro:
				var tp: Vector2 = bounds.position + cam + Vector2(30.0, 20.0)
				if _bio_visible(dive.tile_at(tp)):
					_bio_add(cull, eye, tp, 58.0, 0.56, Color("ffbf66"), 0.68, 2.9)
			else:
				var r_tint: Color = [Color("ffb468"), Color("68eddd"), Color("ffbc62"), Color("6dcffe")][room.culture]
				for tx in [32.0, 248.0]:
					var tp: Vector2 = bounds.position + cam + Vector2(tx, 53.0)
					if _bio_visible(dive.tile_at(tp)):
						_bio_add(cull, eye, tp, 84.0, 0.84, r_tint, 0.70, 3.2)
	# 5. Environmental emissives: visible lava pools, glowing crystals/relics/chips & swamp
	if dive.cave._art != null:
		for block in dive.cave._art._lights:
			if not _bio_visible(block.cell):
				continue
			var bk: String = block.kind
			var bp: Vector2 = block.origin + Vector2(10.0, (21.0 - float(block.height)) if block.fluid else 10.0)
			if bk == "lava":
				if not block.above and (block.cell.x + block.cell.y) % 2 != 0:
					continue
				_bio_add(cull, eye, bp, 80.0, 0.94, Color("ff6e2b"), 0.64, 2.7 if block.above else 2.1)
			elif bk == "crystal":
				_bio_add(cull, eye, bp, 42.0, 0.54, Color("74ebff"), 0.64, 1.4)
			elif bk == "relic":
				_bio_add(cull, eye, bp, 48.0, 0.64, Color("ffd875"), 0.66, 1.7)
			elif bk == "chip":
				_bio_add(cull, eye, bp, 40.0, 0.50, Color("b696ff"), 0.64, 1.3)
			elif bk == "swamp" and block.above and (block.cell.x & 1) == 0:
				_bio_add(cull, eye, bp, 40.0, 0.42, Color("a4e852"), 0.66, 1.1)
	# 6. Active weapon/gem VFX and live projectiles
	for e in _effects:
		var ttl := maxf(0.01, float(e.get("ttl", 0.2)))
		var frac := clampf(1.0 - float(e.get("age", 0.0)) / ttl, 0.0, 1.0)
		if frac <= 0.05:
			continue
		var ep: Vector2 = e.get("a", Vector2.ZERO)
		var ek: String = str(e.get("kind", ""))
		if ek == "salvo":
			ep = ep + Vector2(e.get("direction", Vector2.RIGHT)) * 12.0
		elif ek == "beam":
			ep = ep.lerp(Vector2(e.get("b", ep)), 0.65)
		var ecol: Color = e.get("color", AMBER)
		_bio_add(cull, eye, ep, 118.0 if ek == "bomb_blast" else (78.0 if ek in ["impact", "gem", "beam", "ring"] else 62.0), frac * (1.25 if ek == "bomb_blast" else 0.96), ecol, 0.62, 4.8 if ek == "bomb_blast" else 4.4)
	if "active_bombs" in dive:
		for b in dive.active_bombs:
			var bp: Vector2 = b.p
			if cull.has_point(bp) and _bio_visible(dive.tile_at(bp)):
				var fuse: float = float(b.get("fuse", 0.0))
				var urgent := fuse <= 0.85
				var flk := 0.5 + 0.5 * sin(dive.elapsed * (28.0 if urgent else 14.0) + bp.x * 0.2)
				var bcol := Color("ff5c38") if urgent else Color("ffaa48")
				_bio_add(cull, eye, bp, (64.0 if urgent else 52.0) + 12.0 * flk, 0.72 + 0.24 * flk, bcol, 0.66, 4.3)
	if "projectiles" in dive and dive.projectiles != null:
		for ball in dive.projectiles.flights:
			var bp: Vector2 = ball.p
			if cull.has_point(bp) and _bio_visible(dive.tile_at(bp)):
				var hue: Color = dive.projectiles.Paint.HOT if ball.gun.id == "scatter" else dive.projectiles.Paint.COLD
				_bio_add(cull, eye, bp, 54.0, 0.88, hue, 0.64, 4.2)
		var cord_path: PackedVector2Array = dive.projectiles.cord.get("path", PackedVector2Array())
		if not cord_path.is_empty():
			var tip: Vector2 = cord_path[-1]
			if cull.has_point(tip) and _bio_visible(dive.tile_at(tip)):
				_bio_add(cull, eye, tip, 52.0, 0.82, dive.projectiles.Paint.MAGENTA, 0.64, 4.2)
	# Pack up to 32 highest-priority nearest lights
	if _bio_entries.size() > 32:
		_bio_entries.sort_custom(func(a, b): return a[0] > b[0])
	var n := mini(_bio_entries.size(), 32)
	if _bio_pos.size() != 32:
		_bio_pos.resize(32)
		_bio_col.resize(32)
	for i in n:
		_bio_pos[i] = _bio_entries[i][1]
		_bio_col[i] = _bio_entries[i][2]
	mat.set_shader_parameter("bio_count", n)
	if n > 0:
		mat.set_shader_parameter("bio_pos", _bio_pos)
		mat.set_shader_parameter("bio_col", _bio_col)


func survey_light(mat: ShaderMaterial) -> void:
	var eye: Vector2 = dive.actor + Vector2(0.0, -4.0)
	var eye_cell: Vector2i = dive.tile_at(eye)
	if dive.cave.solid(eye_cell.x, eye_cell.y):
		eye = dive.actor
	var lamp_lv := 0
	if "field_kit" in dive and dive.field_kit != null and dive.combat_tuning.is_empty():
		lamp_lv = clampi(int(dive.field_kit.lamp), 0, 3)
	var prism := 0
	if lamp_lv > 0:
		prism = 2 if Inlays.tuned(Game.s, 16) else int(Inlays.has(Game.s, 16))
	var radius: float = float(Outfit.LAMP_RADIUS[lamp_lv]) * (1.0 + 0.12 * float(prism))
	var strength: float = float(Outfit.LAMP_STRENGTH[lamp_lv])
	var tint: Vector3 = Outfit.LAMP_TINT[lamp_lv]
	var sample_y := maxf(dive.actor.y, 1.0)
	var d_dark := Outfit.depth_darkness(sample_y, dive.cave.continental, dive.cave.depth)
	var in_boss: bool = "fauna" in dive and dive.fauna != null and (dive.fauna.boss_active or not dive.fauna.free_guard.active.is_empty() or dive.fauna.aftermath.focus > 0.0)
	var battle_amb := 0.34 if in_boss else 0.0
	if not dive.combat_tuning.is_empty():
		d_dark = minf(d_dark, 0.35)
		battle_amb = maxf(battle_amb, 0.45)
	mat.set_shader_parameter("depth_darkness", d_dark)
	mat.set_shader_parameter("player_eye", eye)
	mat.set_shader_parameter("personal_radius", radius)
	mat.set_shader_parameter("personal_strength", strength)
	mat.set_shader_parameter("personal_tint", tint)
	mat.set_shader_parameter("battle_ambient", battle_amb)
	survey_orb.light.project(mat, dive, survey_orb, eye)
	_gather_bio_lights(mat, eye)


func guardian_light()->Vector3:
	var f=dive.fauna
	var boss:Dictionary=f.free_guard.active if not f.free_guard.active.is_empty() else f.guardian
	if not boss.has("crush"):return Vector3.ZERO
	var r:Dictionary=boss.crush
	var u:=smoothstep(.0,.17,r.clock)*(1.-smoothstep(.08,.26,r.clock-r.hit-r.follow))
	var center:Vector2=boss.p.lerp(Vector2(r.x,r.y),.34)-Vector2(0.,16.)
	return Vector3(center.x,center.y,.89*u)


func ordnance(at:Vector2,normal:Vector2,hue:Color,surface:String,guard:bool)->void:
	if not Rect2(-80,-80,640,430).has_point(at-cam):return
	var fx:=impact_options()
	var count:=0
	var kick:=true
	for other in _effects:
		if other.kind!="ordnance":continue
		count+=1
		if other.age<.105:kick=false
		if other.age<.065 and other.a.distance_squared_to(at)<13.*13.:return
	if count>=16:return
	var size:=.74 if guard or count>=5 else 1.
	_effects.append({"kind":"ordnance","a":at,"normal":normal,"color":hue,"surface":surface,
		"scale":size,"age":0.,"ttl":(.36 if surface=="air" else .54)*float(fx.get("duration",1.)),
		"sparks":clampf(float(fx.get("sparks",1.)),0.,1.75)})
	if kick and surface!="air" and not guard and Game.settings.get("motion",true):
		_impulse=(_impulse-normal*119.*float(fx.get("shake",1.))).limit_length(425.)


func _draw_ordnance(c:CanvasItem)->void:
	var masked:=false
	for e in _effects:
		if e.kind!="ordnance":continue
		if not masked:
			_terrain_mask(c,true)
			masked=true
		ImpactArt.ordnance(c,cam,e)


func _draw_guardian(c: CanvasItem) -> void:
	var f = dive.fauna
	var forming_boss: bool = not f.free_guard.active.is_empty() and float(f.free_guard.active.get("forming", 0.0)) > 0.0
	_terrain_mask(c, not f.free_guard.active.is_empty() and not forming_boss)
	if not f.free_guard.active.is_empty():
		var field: Dictionary = f.free_guard.active
		# The terrain shader occludes only covered pixels. A blocked ray to
		# the trunk must not hide the antlers or feet in an open passage.
		if not Rect2(cam - Vector2(240, 220), Vector2(960, 710)).has_point(field.p): return
		if forming_boss:
			var total := maxf(0.1, float(field.get("forming_total", 2.4)))
			var prog := clampf(1.0 - float(field.get("forming", 0.0)) / total, 0.0, 1.0)
			c.self_modulate = Color(0.68 + 0.32 * prog, 0.82 + 0.18 * prog, 1.0, clampf(0.30 + 0.70 * pow(prog, 1.15), 0.30, 1.0))
			_beast(field.p - cam, dive.elapsed, field, c)
			var cond_tex: Texture2D = preload("res://game/art/v23/creatures/strip_boss_condense.png")
			var fr := clampi(floori(prog * 5.99), 0, 5)
			var sz := 78.0 * (0.75 + 0.35 * prog)
			c.draw_texture_rect_region(cond_tex, Rect2(field.p - cam - Vector2(sz * 0.5, sz * 0.62), Vector2(sz, sz)), Rect2(float(fr) * 280.0, 0.0, 280.0, 280.0), Color(1.0, 1.0, 1.0, 0.78 * (1.0 - prog * 0.35)))
			return
		c.self_modulate = Color.WHITE
		_beast(field.p - cam, dive.elapsed, field, c)
		return
	var guardian: Dictionary = f.guardian
	if guardian.is_empty(): return
	# A weapon can wake a guardian from the lip of the vault. Show the
	# resting body only where a surveyed part can actually be targeted.
	if not f.boss_active:
		if not guardian.has("gate_pool") or not f._inside() or f._targets(guardian, true).is_empty(): return
		c.self_modulate = Color(.69, .79, .92, .88)
	else:
		c.self_modulate = Color.WHITE
	_beast(guardian.p - cam, dive.elapsed if f.boss_active else 0.0, guardian, c)


func _draw_radiance(c: CanvasItem) -> void:
	WeaponFX.Light.draw(c,cam,_effects)


func _draw_cable(c: CanvasItem) -> void:
	if "mechanisms" in dive and dive.mechanisms != null:
		dive.mechanisms.paint_back(dive, c, cam, dive.elapsed)
	if "relays" in dive and dive.relays != null:
		dive.relays.paint(dive, c, cam, dive.elapsed)
	_tether(c,dive.elapsed)
	survey_orb.draw(c,dive,cam)
	for cache in dive.caches:
		var p: Vector2 = dive.cache_pos(cache) + Vector2(0, float(cache.get("_fy", 0.0))) - cam
		if SCREEN.has_point(p):
			_cache(c,p,dive.elapsed,cache)
	if "drops" in dive:
		for drop in dive.drops:
			_draw_loot_item(c, drop, false)
	if "flying_loot" in dive:
		for orb in dive.flying_loot:
			_draw_loot_item(c, orb, true)
	if "boss_o2" in dive.fauna:
		dive.fauna.boss_o2.draw(c, cam, dive.elapsed)


func _draw_loot_item(c: CanvasItem, entry: Dictionary, is_flying: bool) -> void:
	var p: Vector2 = Vector2(entry.p) - cam
	var trail: Array = entry.get("trail", [])
	var col: Color = entry.get("tint", Color("ffd97d"))
	if not SCREEN.has_point(p):
		var any_visible := false
		for tp in trail:
			if SCREEN.has_point(Vector2(tp) - cam):
				any_visible = true
				break
		if not any_visible:
			return
	var n_t := trail.size()
	if n_t >= 2:
		var tip_col := col.lerp(CREAM, 0.55)
		for ti in range(1, n_t):
			var u_t := float(ti) / float(n_t - 1)
			var pa: Vector2 = Vector2(trail[ti - 1]) - cam
			var pb: Vector2 = Vector2(trail[ti]) - cam
			if pa.distance_squared_to(pb) < 0.04:
				continue
			c.draw_line(pa, pb, Color(col, (0.28 if is_flying else 0.22) * u_t), 1.0 + 3.4 * u_t, true)
			c.draw_line(pa, pb, Color(tip_col, (0.72 if is_flying else 0.58) * u_t), 0.6 + 1.5 * u_t, true)
	var age := float(entry.get("age", 0.0))
	var pop_scale := 1.0
	var bob := 0.0
	if is_flying:
		var pop_dur := maxf(0.01, float(entry.get("pop_dur", 0.22)))
		if age < pop_dur:
			pop_scale = lerpf(0.55, 1.28, sin(clampf(age / pop_dur, 0.0, 1.0) * PI * 0.72))
		else:
			var fly_u := clampf((age - pop_dur) / maxf(0.01, float(entry.get("fly_dur", 0.36))), 0.0, 1.0)
			pop_scale = lerpf(1.18, 0.85, fly_u)
	else:
		bob = sin(dive.elapsed * 5.2 + age * 2.0) * 1.6
		pop_scale = lerpf(0.68, 1.0, clampf(age / 0.16, 0.0, 1.0))
		c.draw_rect(Rect2(p.x - 4.5, p.y + 4.0, 9.0, 1.8), Color("0a0d1acc"))
	var draw_pos := p + Vector2(0, bob)
	var outer_sz := 24.0 * pop_scale
	var inner_sz := 14.5 * pop_scale
	var outer_tint := Color(col.lerp(Color.WHITE, 0.22), 0.62 if is_flying else 0.52)
	var inner_tint := Color(col.lerp(Color.WHITE, 0.62), 0.88 if is_flying else 0.76)
	c.draw_texture_rect(VFX_LOOT_ORB, Rect2(draw_pos - Vector2.ONE * (outer_sz * 0.5), Vector2.ONE * outer_sz), false, outer_tint)
	c.draw_texture_rect(VFX_LOOT_ORB, Rect2(draw_pos - Vector2.ONE * (inner_sz * 0.5), Vector2.ONE * inner_sz), false, inner_tint)
	Cast.item(c, draw_pos, str(entry.id), 1.05 * pop_scale)


func _draw_weapons(c: CanvasItem) -> void:
	preload("res://game/world/warden_skills.gd").draw(dive.fauna,c,cam,dive.elapsed)
	if "projectiles" in dive:dive.projectiles.paint(c,cam,dive.elapsed)
	_draw_active_bombs(c)
	for e in _effects:
		match e.kind:
			"gem": preload("res://game/world/gem_strike.gd").draw(c,cam,e)
			"salvo": WeaponFX.draw(c,cam,e)
			"accent": Accent.draw(c,cam,e)
			"impact":
				if ImpactArt.FORCE.has(e.style):ImpactArt.draw(c,cam,e)
	# Chips from a close drill or slam can overlap the pilot for several
	# frames. Keep those here and only float bubbles on top of the water.
	for bit in _pieces:
		if bit.has("fluid"):continue
		var p:Vector2=(bit.p-cam).round()
		if bit.get("smoke", false):
			var max_l := maxf(0.01, float(bit.get("max_life", 0.7)))
			var u := clampf(1.0 - float(bit.life) / max_l, 0.0, 1.0)
			var a := (1.0 - smoothstep(0.25, 1.0, u)) * 0.78
			var tex: Texture2D = VFX_SMOKE[clampi(int(bit.get("frame", 0)), 0, VFX_SMOKE.size() - 1)]
			var sz := float(bit.size)
			c.draw_set_transform(p, float(bit.get("rot", 0.0)), Vector2.ONE)
			c.draw_texture_rect(tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, Color(bit.tint, a))
			c.draw_set_transform(Vector2.ZERO)
			continue
		if bit.has("tex"):
			var max_l := maxf(0.01, float(bit.get("max_life", 0.6)))
			var a := clampf(float(bit.life) / maxf(0.18, max_l * 0.35), 0.0, 1.0)
			var tex: Texture2D = VFX_ROCK_SHARDS[clampi(int(bit.tex), 0, VFX_ROCK_SHARDS.size() - 1)]
			var sz := float(bit.size)
			c.draw_set_transform(p, float(bit.get("rot", 0.0)), Vector2.ONE)
			c.draw_texture_rect(tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, Color(bit.tint, a))
			c.draw_set_transform(Vector2.ZERO)
			continue
		var side:=maxi(1,ceili(bit.size*minf(1.0,bit.life*7.0)))
		if bit.tint.v > 0.80:
			var a := minf(1.0, bit.life * 4.5)
			var tail: Vector2 = p - Vector2(bit.v) * 0.022
			c.draw_line(tail, p, Color(bit.tint, a), maxf(1.0, float(side) * 0.65))
			_pixel(c, p, 0, 0, 1, 1, Color(CREAM, a))
		else:
			if side>=2:_pixel(c,p,-1,-1,side+2,side+2,Color(INK,.75))
			_pixel(c,p,0,0,side,side,bit.tint)
			if side>=2:
				_pixel(c,p,0,side-1,side,1,bit.tint.darkened(.35))
				_pixel(c,p,0,0,1,1,CREAM)


func _draw_active_bombs(c: CanvasItem) -> void:
	if not ("active_bombs" in dive) or dive.active_bombs.is_empty():
		return
	var t: float = dive.elapsed
	for b in dive.active_bombs:
		var p: Vector2 = Vector2(b.p) - cam
		if not SCREEN.has_point(p):
			continue
		var fuse: float = maxf(0.0, float(b.get("fuse", 0.0)))
		var max_fuse: float = maxf(0.01, float(b.get("max_fuse", dive.BOMB_FUSE)))
		var ratio := clampf(fuse / max_fuse, 0.0, 1.0)
		var urgent := fuse <= 0.85
		var pulse_rate := 24.0 if fuse <= 0.45 else (15.0 if urgent else 6.5)
		var pulse := 0.5 + 0.5 * sin(t * pulse_rate)
		var warn_col := Color("ff523d") if urgent else Color("ffbe5c")
		# 1. Subtle pulsing blast-radius ring so player can clearly step outside the blast footprint.
		var ring_r := float(dive.BOMB_RADIUS) * (0.94 + 0.06 * pulse)
		var segs := 16
		var ring_a := (0.28 + 0.24 * pulse) if urgent else (0.14 + 0.08 * pulse)
		for si in segs:
			var a0 := float(si) * TAU / float(segs) + t * (1.2 if urgent else 0.45)
			var a1 := a0 + (TAU / float(segs)) * 0.55
			c.draw_arc(p, ring_r, a0, a1, 4, Color(warn_col, ring_a), 1.1 if urgent else 0.85, true)
		# 2. Grounded contact shadow right beneath bomb body.
		c.draw_rect(Rect2(p.x - 4.8, p.y + 3.6, 9.6, 2.0), Color("0a0d1acc"))
		# 3. Warm flickering glow halo around body & fuse wick.
		var glow_sz := (22.0 if urgent else 17.0) + 5.0 * pulse
		c.draw_texture_rect(SOFT_GLOW, Rect2(p - Vector2.ONE * (glow_sz * 0.5), Vector2.ONE * glow_sz), false, Color(warn_col, (0.34 if urgent else 0.22) + 0.20 * pulse))
		# 4. Hand-painted riveted brass & glowing-ember bomb sprite with roll rotation & urgent swelling pulse.
		var body_scale := 1.0 + (0.15 * pulse if urgent else 0.04 * pulse)
		var body_sz := 12.0 * body_scale
		var tint := Color.WHITE.lerp(Color("ff6f57"), (0.48 * pulse) if urgent else (0.12 * pulse))
		var rot := float(b.get("rot", 0.0))
		c.draw_set_transform(p, rot, Vector2.ONE)
		c.draw_texture_rect(VFX_BOMB_CORE, Rect2(-body_sz * 0.5, -body_sz * 0.5, body_sz, body_sz), false, tint)
		c.draw_set_transform(Vector2.ZERO)
		# 5. Sizzling wick spark glow at top ring of bomb.
		var wick := p + Vector2(0.0, -5.8).rotated(rot)
		var spark_r := 5.5 + 3.0 * pulse
		c.draw_texture_rect(SOFT_GLOW, Rect2(wick - Vector2.ONE * spark_r, Vector2.ONE * (spark_r * 2.0)), false, Color("ffdd7a", 0.72 + 0.25 * pulse))
		c.draw_circle(wick, 1.3 + 0.5 * pulse, Color("fff8dc"))
		# 6. Compact diegetic radial countdown arc directly around the bomb silhouette.
		c.draw_arc(p, 8.8, -PI * 0.5, -PI * 0.5 + TAU, 20, Color("10141fc0"), 2.1, true)
		c.draw_arc(p, 8.8, -PI * 0.5, -PI * 0.5 + TAU * ratio, 20, warn_col, 1.35, true)


func _draw_surface_fx(c: CanvasItem) -> void:
	_socket(c)
	dive.cave.foreground(c,cam,dive.actor+dive.FOOT,dive.elapsed)
	_combat_fx(c)
	if "debris" in dive:dive.debris.paint(c,dive,cam)
	_draw_tile_damage(c)
	if "impact" in dive:dive.impact.draw(c,dive,cam)
	preload("res://game/world/warden_fracture_art.gd").draw(dive.fauna,c,cam,dive.elapsed)
	preload("res://game/world/outfit_overlay.gd").draw(c,dive,cam)
	if "saga" in dive:dive.saga.foreground(dive,c,cam,dive.elapsed)
	if "reflector" in dive:dive.reflector.paint(dive,c,cam,dive.elapsed)
	if "convoy" in dive:dive.convoy.foreground(dive,c,cam,dive.elapsed)
	if "partner" in dive:dive.partner.paint(dive,c,cam,dive.elapsed)
	if "wilds" in dive:dive.wilds.foreground(dive,c,cam,dive.elapsed)
	if "reef" in dive:dive.reef.foreground(dive,c,cam,dive.elapsed)
	if "trek" in dive:dive.trek.foreground(dive,c,cam,dive.elapsed)
	if "trials" in dive:dive.trials.foreground(dive,c,cam,dive.elapsed)
	if "depth_events" in dive:dive.depth_events.foreground(dive,c,cam,dive.elapsed)
	if "field_build" in dive:dive.field_build.paint(dive,c,cam,dive.elapsed)
	if "mechanisms" in dive and dive.mechanisms != null:
		dive.mechanisms.paint_front(dive, c, cam, dive.elapsed)
	if dive.hover_cell != dive.NONE and not dive.recovering:
		_reticle(c,dive.hover_cell,dive.elapsed)
	if "fall_chime" in dive:dive.fall_chime.paint(dive,c,cam,dive.elapsed)
	_draw_coalescing(c)


func _crack_pt(center: Vector2, v: Vector2, sx: float, sy: float, swap: bool) -> Vector2:
	var q := Vector2(v.y, v.x) if swap else v
	return center + Vector2(q.x * sx, q.y * sy)


func _draw_crack_branch(c: CanvasItem, center: Vector2, pts: Array, sx: float, sy: float, swap: bool,
		width: float, core_col: Color, rim_col: Color) -> void:
	for i in range(1, pts.size()):
		var a := _crack_pt(center, pts[i - 1], sx, sy, swap)
		var b := _crack_pt(center, pts[i], sx, sy, swap)
		c.draw_line(a + Vector2(0.55, 0.55), b + Vector2(0.55, 0.55), rim_col, maxf(0.75, width * 0.65))
		c.draw_line(a, b, core_col, width)


func _draw_tile_damage(c: CanvasItem) -> void:
	if not ("tile_damage" in dive) or dive.tile_damage.is_empty():
		return
	var cull := Rect2(-14, -14, 508, 298)
	for cell in dive.tile_damage:
		if not (cell is Vector2i):
			continue
		var dmg := float(dive.tile_damage[cell])
		if dmg <= 0.01:
			continue
		if not dive.cave.solid(cell.x, cell.y) or not dive.surveyed(cell):
			continue
		var center: Vector2 = (dive.center_of(cell) - cam).round()
		if not cull.has_point(center):
			continue
		var h := absi(hash(cell))
		var sx := -1.0 if (h & 1) == 0 else 1.0
		var sy := -1.0 if (h & 2) == 0 else 1.0
		var swap := (h & 4) != 0
		var stage := 3 if dmg >= 0.70 else (2 if dmg >= 0.36 else 1)
		var core_a := 0.80 if stage == 1 else (0.90 if stage == 2 else 0.96)
		var core := Color("090d1a", core_a)
		var rim := Color("ebe2cf", 0.28 if stage == 1 else (0.38 if stage == 2 else 0.48))
		var w_main := 1.15 if stage == 1 else (1.45 if stage == 2 else 1.75)
		var w_sub := 0.95 if stage == 2 else 1.25
		# Stage 1 (hairline cracks): primary jagged fissures & tiny impact pit.
		_draw_crack_branch(c, center, [Vector2(0.0, 0.0), Vector2(-2.5, -2.5), Vector2(-5.5, -3.5), Vector2(-7.5, -6.5)], sx, sy, swap, w_main, core, rim)
		_draw_crack_branch(c, center, [Vector2(0.0, 0.0), Vector2(2.5, 2.0), Vector2(5.5, 3.0)], sx, sy, swap, w_main * 0.9, core, rim)
		c.draw_rect(Rect2(center - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), core)
		# Stage 2 (deep spiderweb): secondary branching fissures & deeper rock chips.
		if stage >= 2:
			_draw_crack_branch(c, center, [Vector2(5.5, 3.0), Vector2(8.0, 6.0)], sx, sy, swap, w_sub, core, rim)
			_draw_crack_branch(c, center, [Vector2(1.5, -1.0), Vector2(4.5, -4.0), Vector2(7.5, -5.0)], sx, sy, swap, w_sub, core, rim)
			_draw_crack_branch(c, center, [Vector2(-2.0, 1.5), Vector2(-4.5, 4.5), Vector2(-7.5, 6.5)], sx, sy, swap, w_sub, core, rim)
			var chip := _crack_pt(center, Vector2(-2.5, -2.5), sx, sy, swap)
			c.draw_rect(Rect2(chip - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), core)
		# Stage 3 (critical shatter network): edge-reaching fractures, cross-bridge & warm stress core.
		if stage >= 3:
			_draw_crack_branch(c, center, [Vector2(-2.5, -2.5), Vector2(-1.0, -6.5), Vector2(1.5, -9.0)], sx, sy, swap, w_sub, core, rim)
			_draw_crack_branch(c, center, [Vector2(2.5, 2.0), Vector2(1.5, 6.5), Vector2(-1.0, 9.0)], sx, sy, swap, w_sub, core, rim)
			_draw_crack_branch(c, center, [Vector2(-4.5, 4.5), Vector2(0.5, 5.5), Vector2(5.5, 3.0)], sx, sy, swap, 1.05, core, rim)
			var kind: String = dive.cave.tile(cell.x, cell.y)
			var ore_tint := Color(dive.ORE_COLORS.get(kind, "ffcf7a"))
			var stress := Color("ffd97d").lerp(ore_tint, 0.35)
			c.draw_line(_crack_pt(center, Vector2(-2.5, -2.5), sx, sy, swap), _crack_pt(center, Vector2(2.5, 2.0), sx, sy, swap), Color(stress, 0.42), 0.9)
			c.draw_rect(Rect2(center - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), core)
			c.draw_rect(Rect2(center - Vector2(0.5, 0.5), Vector2(1.0, 1.0)), Color(stress, 0.62))


func _draw_coalescing(c: CanvasItem) -> void:
	if not ("free_guard" in dive.fauna) or dive.fauna.free_guard.active.is_empty():
		return
	var field: Dictionary = dive.fauna.free_guard.active
	var forming_left := float(field.get("forming", 0.0))
	if forming_left <= 0.0:
		return
	var at: Vector2 = field.p - cam
	if not Rect2(-240, -220, 960, 710).has_point(at):
		return
	var total := maxf(0.1, float(field.get("forming_total", 2.4)))
	var prog := clampf(1.0 - forming_left / total, 0.0, 1.0)
	var outer_col := Color("8b7dff") if field.get("rift_arena", false) else Color("84f6e7")
	var core_col := Color("ffe084") if prog > 0.62 else Color("7efaff")
	var stage = preload("res://game/world/warden_stage.gd")
	var t: float = dive.elapsed
	var beam_a := sin(prog * PI) * 0.30
	c.draw_rect(Rect2(at - Vector2(22.0 * (1.0 - prog * 0.5), 115.0), Vector2(44.0 * (1.0 - prog * 0.5), 170.0)), Color(outer_col, beam_a * 0.52))
	stage.halo(c, at, 76.0 - 24.0 * prog, outer_col, 0.38 + 0.24 * prog)
	c.draw_arc(at, 54.0 - 20.0 * prog, t * 2.1, t * 2.1 + PI * 1.55, 36, outer_col, 2.2, true)
	c.draw_arc(at, 39.0 - 14.0 * prog, -t * 3.0, -t * 3.0 + PI * 1.4, 30, Color("ff7a5e"), 1.6, true)
	c.draw_arc(at, 22.0 * (0.35 + 0.65 * prog), t * 4.4, t * 4.4 + PI * 1.3, 24, core_col, 1.4, true)
	for k in 24:
		var ang := t * 2.6 + float(k) * TAU / 24.0 + prog * 3.2
		var travel := fposmod(prog * 2.2 + float(k) * 0.09, 1.0)
		var radius := (1.0 - travel) * (74.0 - 18.0 * prog)
		var mp := at + Vector2.from_angle(ang) * radius
		var sz := 1.6 + 1.6 * travel
		c.draw_rect(Rect2(mp - Vector2.ONE * (sz * 0.5), Vector2.ONE * sz), Color(core_col if k % 3 == 0 else outer_col, 0.42 + 0.58 * travel))
	if prog > 0.86:
		stage.halo(c, at, 46.0, Color("fff8dc"), (prog - 0.86) / 0.14 * 0.7)


func _box(origin: Vector2, x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2(origin + Vector2(x, y), Vector2(w, h)), color)


func _pixel(c: CanvasItem, origin: Vector2, x: int, y: int, w: int, h: int, color: Color) -> void:
	c.draw_rect(Rect2(origin + Vector2(x, y), Vector2(w, h)), color)


func _surface(p: Vector2, t: float) -> void:
	# The expedition's movable gantry and the hull have distinct world
	# anchors. An outlying field cannot contain a second crashed hull.
	if Game.ship_here():
		var ship:Vector2=Vector2((Game.ship_x()+.5)*dive.TILE+Game.LANDER_OFFSET,0.)-cam
		if ship.x>=-220. and ship.x<=700.:
			Vista.lander(self,ship.round(),t,1,Game.s.shop.hangar,Game.s.shop.stove,
				0.75,0.0,false,Game.s.biome,int(Game.s.get("base_seats",3))+int(Game.s.shop.seats))
	# Commercial hand-painted surface tether winch gantry, rotating drum & telemetry console.
	# Measured landmarks in tether_winch_rig.png (512x512):
	# sheave_exit=(0.9256, 0.2909) -> p + Vector2(4, -39) (exact live cable outlet),
	# drum_center=(0.2128, 0.6568), beacon_dome=(0.1897, 0.038), base_bottom_y=0.9731 -> p.y.
	const RIG_SIZE := 56.6
	const RIG_OFFSET := Vector2(-47.2, -55.08)
	var rig_pos := p + RIG_OFFSET
	draw_texture_rect(TETHER_WINCH_RIG, Rect2(rig_pos, Vector2(RIG_SIZE, RIG_SIZE)), false)
	# Rotating riveted bronze cable winch drum centered cleanly inside lower-left mast mount.
	var phase: float = dive.rope.length * 0.083
	var axle := rig_pos + Vector2(0.2128, 0.6568) * RIG_SIZE
	const DRUM_SIZE := 10.5
	draw_set_transform(axle, phase)
	draw_texture_rect(TETHER_WINCH_DRUM, Rect2(-DRUM_SIZE * 0.5, -DRUM_SIZE * 0.5, DRUM_SIZE, DRUM_SIZE), false)
	draw_set_transform(Vector2.ZERO)
	# Pulsing amber-red warning beacon glow via formal soft_glow.png atop the glass dome.
	var beacon := rig_pos + Vector2(0.1897, 0.038) * RIG_SIZE
	var blink := 0.5 + 0.5 * sin(t * 4.2)
	var beacon_col := RED.lerp(AMBER, blink)
	var glow_r := 7.5 + 2.0 * blink
	draw_texture_rect(SOFT_GLOW, Rect2(beacon - Vector2(glow_r, glow_r), Vector2(glow_r * 2.0, glow_r * 2.0)), false, Color(beacon_col, 0.30 + 0.24 * blink))
	draw_texture_rect(SOFT_GLOW, Rect2(beacon - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), false, Color(CREAM, 0.22 + 0.20 * blink))
	# Right-bank borehole depth telemetry pedestal console resting flush on ground (base_y=0.9654).
	const CONSOLE_SIZE := 17.5
	var console_pos := p + Vector2(13.0, -CONSOLE_SIZE * 0.9654)
	draw_texture_rect(TETHER_CONSOLE, Rect2(console_pos, Vector2(CONSOLE_SIZE, CONSOLE_SIZE)), false)
	var crt := console_pos + Vector2(0.497, 0.355) * CONSOLE_SIZE
	var crt_r := 4.4 + 0.5 * sin(t * 3.1)
	draw_texture_rect(SOFT_GLOW, Rect2(crt - Vector2(crt_r, crt_r), Vector2(crt_r * 2.0, crt_r * 2.0)), false, Color(MINT, 0.20 + 0.08 * sin(t * 3.1)))


func _coupler(c: CanvasItem, at: Vector2, axis: Vector2, lamp: Color, heavy: bool) -> void:
	var cross := axis.orthogonal()
	if cross.dot(Vector2(-0.65, -1.0)) < 0:
		cross = -cross
	var half_width := 2.18 if heavy else 1.68
	var sleeve := 3.55 if heavy else 2.55
	c.draw_line(at - cross * half_width, at + cross * half_width, Color("121324"), sleeve)
	c.draw_line(at - cross * (half_width - 0.49), at + cross * (half_width - 0.49), Color("66778e"), sleeve - 0.93)
	c.draw_line(at + cross * 0.50, at + cross * (half_width - 0.42), Color("bad3dc"), sleeve - 1.1)
	if heavy:
		c.draw_line(at - cross * 1.22, at + cross * 1.22, Color("36445a"), 1.1)
		c.draw_line(at - cross * 0.22, at + cross * 1.3, lamp, 1.0)


func _tether(c: CanvasItem, t: float) -> void:
	var hose = dive.rope.hose
	if hose.points.size() < 2:
		return
	var line := PackedVector2Array()
	var light := PackedVector2Array()
	for point in hose.points:
		var v: Vector2 = point - cam
		if not line.is_empty() and line[-1].distance_squared_to(v) < 0.09:
			continue
		line.append(v)
		light.append(v - Vector2(0.39, 0.39))
	if line.size() < 2:
		return
	var limit := clampf((dive.rope.length - dive.rope.max_length + 22) / 22.0, 0, 1)
	var hot := Color("db803d").lerp(Color("fa493c"), limit)
	var lamp := Color("8ff8fa") if dive.climbing else (MINT if dive.suspended else Color("ffde80"))
	if limit > 0.96:
		lamp = Color("ff8460").lerp(CREAM, 0.35 + 0.3 * sin(t * 9.0))
	c.draw_polyline(line, Color("202136"), 3.83)
	c.draw_polyline(line, Color("854b39"), 2.75)
	c.draw_polyline(line, hot, 1.96)
	c.draw_polyline(light, Color("efd193"), 0.70)
	# Count from the collar so the ferrules move with the metal, paying out
	# of the surface drum on descent and disappearing into it on recovery.
	var step := 5.0
	var index := 0
	for i in range(line.size() - 1, 0, -1):
		var a := line[i]
		var span := a.distance_to(line[i - 1])
		var axis := (line[i - 1] - a).normalized()
		while step < span:
			var at := a + axis * step
			if SCREEN.has_point(at):
				if index % 4 == 1:
					_coupler(c, at, axis, lamp, index % 8 == 1)
				else:
					var rib := axis.orthogonal() * 1.03 + axis * 0.42
					c.draw_line(at - rib, at + rib, Color("863c24e6"), 0.57)
			step += 4.8
			index += 1
		step -= span
	for i in range(1, hose.pins.size() - 1):
		var p: Vector2 = hose.pins[i] - cam
		if SCREEN.has_point(p):
			_coupler(c, p, (hose.pins[i + 1] - hose.pins[i - 1]).normalized(), lamp, true)
	var mount: Vector2 = hose.mount - cam
	var tip := (line[-2] - line[-1]).normalized()
	_coupler(c, mount + tip * 2.4, tip, lamp, true)
	if dive.climbing and not dive.grounded and tip.length_squared() > .9:
		# The blue ratchet moves toward the actual anchor, even round bends.
		var normal := tip.orthogonal()
		for i in 3:
			var u := fposmod(i / 3.0 + (t * 1.7 if Game.settings.motion else 0.), 1.)
			var mid := mount + tip * (7. + u * 29.)
			var stripe := PackedVector2Array([mid - normal*3., mid + tip*2.6, mid + normal*3.])
			c.draw_polyline(stripe, INK, 2.)
			c.draw_polyline(stripe, Color("8bfcff", 1.-u*.58), 1.)
	if dive.suspended:
		_exhaust(c,(dive.actor-cam).round(),t)


func _exhaust(c:CanvasItem,at:Vector2,clock:float)->void:
	var frame:=floori(clock*36.0)
	var stage=preload("res://game/world/warden_stage.gd")
	for side in [-1,1]:
		var base:=at+Vector2(side*4,6)
		var length:float=10.5+float(posmod(frame*7+side*3,5))
		stage.halo(c,base+Vector2(0,5.5),13.0,Color("3fe2ff"),0.42)
		var tip:=base+Vector2(side*length*.18,length)
		c.draw_colored_polygon(PackedVector2Array([base+Vector2(-2.6,0),base+Vector2(2.6,0),tip]),Color("1ea4fb",0.86))
		c.draw_colored_polygon(PackedVector2Array([base+Vector2(-1.7,0),base+Vector2(1.7,0),base.lerp(tip,0.78)]),Color("6ef4ff",0.95))
		c.draw_colored_polygon(PackedVector2Array([base+Vector2(-0.9,0),base+Vector2(0.9,0),base.lerp(tip,0.52)]),Color("fffee0"))
		for j in 4:
			var age:=posmod(frame+3*j,12)
			var u:=float(age)/12.0
			var sp:=base+Vector2(side*(1.5+sin(clock*18.0+j*2.1)*2.4),8.0+float(age)*1.25)
			c.draw_rect(Rect2(sp,Vector2(1.2,2.2)),Color(MINT,0.9*(1.0-u)))
			if j%2==0:
				c.draw_rect(Rect2(sp,Vector2(1.0,1.0)),Color("ffffff",0.85*(1.0-u)))


func _socket(c: CanvasItem) -> void:
	var mount: Vector2 = dive.rope.hose.mount
	if absf(mount.x - dive.actor.x) < 4.25:
		return
	var p := (mount - cam).round()
	var light := MINT if dive.suspended or dive.climbing else Color("ffe39a")
	c.draw_circle(p, 2.25, Color("121427"))
	c.draw_circle(p, 1.60, Color("c78043"))
	c.draw_circle(p, 0.97, Color("33405a"))
	c.draw_rect(Rect2(p - Vector2(0.58, 0.95), Vector2(1.05, 0.85)), light)


func _diver(p: Vector2, t: float, c: CanvasItem) -> void:
	var active:String=Game.s.get("weapon","")
	var charging:float=Game.s.get("magazines",{}).get(active,{}).get("wait",0)
	var free_hand:bool=dive.drill_cell==dive.NONE and dive.invincible<=.6
	if dive.firing>0.0:
		var phase:=1.0-clampf(dive.firing/dive.firing_duration,0.0,1.0)
		var weapon:String=dive.firing_weapon if not dive.firing_weapon.is_empty() else Game.s.weapon
		Cast.Robot.draw(c,p,t,dive.firing_side,"shoot",weapon,1.0,dive.firing_pitch,Cast.Robot.current_look(c),phase)
	elif charging>0 and free_hand and dive.grounded and absf(dive.vel.x)<7.0:
		# Reload time belongs to the chassis, including after a swap or
		# a save. Never run a separate animation timer for the magazine.
		var progress:float=1.-charging/Magazines.FEEDS[active].delay
		var pitch:=.14-.42*sin(progress*PI) if Game.settings.motion else 0.
		Cast.Robot.draw(c,p,t,dive.facing,"reload",active,1.0,pitch,Cast.Robot.current_look(c),progress)
	elif dive.strike_cooldown>0 and dive.firing_weapon==active and free_hand:
		# The arm stays braced between shots. Otherwise the mining drill
		# flashes into the player's hand on every automatic burst.
		var recent_shot: bool = float(dive.strike_cooldown) > maxf(0.0, float(dive.strike_interval) - 0.34)
		var aim_side: int = int(dive.facing)
		if int(dive.firing_side) != 0 and (float(dive.aim.x) * float(dive.facing) < -0.05 or (recent_shot and absf(float(dive.aim.x)) <= 0.05)):
			aim_side = int(dive.firing_side)
		var pitch: float = float(dive.firing_pitch) if aim_side != int(dive.facing) else atan2(float(dive.aim.y), absf(float(dive.aim.x)))
		Cast.Robot.draw(c,p,t,aim_side,"aim",dive.firing_weapon,1.0,pitch,Cast.Robot.current_look(c))
	else:
		var action := "idle"
		var clip_phase := -1.0
		if dive.invincible > 0.6:
			action = "hurt"
		elif dive.drill_cell != dive.NONE:
			action = "dig"
		elif dive.climbing:
			action = "climb"
		elif dive.suspended:
			action="jet"
		elif dive.submerged:
			action="swim"
		elif not dive.grounded:
			action="fall" if dive.vel.y>38 else "jump"
		elif t-_landing_at<.19 and t>=_landing_at:
			action="land"
			clip_phase = clampf((t - _landing_at) / 0.19, 0.0, 0.999)
		elif absf(dive.vel.x) > 7:
			action = "walk"
			clip_phase = _walk_phase
		var pitch := atan2(dive.aim.y, absf(dive.aim.x))
		Cast.chef(c, p, t, dive.facing, action, "drill", 1.0, pitch, clip_phase)
	if dive.invincible > 0.0 and sin(t * 37.0) > 0.0:
		_pixel(c, p, -9, -17, 2, 5, RED)
		_pixel(c, p, 8, -18, 2, 5, RED)


func weapon_fx(gun:Dictionary, direction:Vector2, lines:PackedVector2Array) -> void:
	WeaponFX.fire(self,gun,direction,lines)


func _beast(p: Vector2, t: float, m: Dictionary, c: CanvasItem = null) -> void:
	if m.kind == "boss":
		dive.fauna.paint(c if c != null else self, p + Vector2(0, dive.fauna.BOSS_HALF_HEIGHT), t, m, m.state)
		return
	var feet := p + Vector2(0, 7)
	var action: String = m.state
	if action == "charge":
		action = "windup"
	elif m.hurt > 0:
		action = "hurt"
	if m.kind == "bat":
		feet.y += roundf(sin(t * 7.0 + m.home.x) * 2.0)
	dive.fauna.paint(c, feet, t, m, action)
	if m.elite:
		dive.fauna.Elites.crest(c,p,t,m)
	elif not m.has("hunt") and m.hp < m.total:
		var fraction := clampf(float(m.hp) / maxf(1, m.total), 0, 1)
		var width := maxi(1, roundi(18 * fraction))
		var hue := Color("7ee87a") if fraction > .55 else (AMBER if fraction > .25 else RED)
		_pixel(c, p, -10, 10, 20, 4, INK)
		_pixel(c, p, -9, 11, 18, 2, Color("442536"))
		_pixel(c, p, -9, 11, width, 2, hue.darkened(.32))
		_pixel(c, p, -9, 11, width, 1, hue)
		if m.hurt > .09 and Game.settings.motion:
			_pixel(c, p, width - 10, 11, 1, 2, CREAM)


func _cache(c: CanvasItem, p: Vector2, t: float, entry: Dictionary) -> void:
	if entry.kind=="fruit":
		preload("res://game/world/grove_art.gd").windfall(c,p,t,entry,Game.s.day)
		return
	var color := MINT
	if entry.kind == "lost":
		color = RED
	if entry.items.has("core"):
		color = AMBER
	_pixel(c, p, -8, -7, 16, 15, INK)
	_pixel(c, p, -7, -6, 14, 12, Color("394667"))
	_pixel(c, p, -6, -5, 12, 1, color)
	_pixel(c, p, -7, 5, 14, 1, color)
	Cast.item(c, p, "core" if entry.items.has("core") else "pack")
	var y := -15 + roundi(sin(t * 4.0) * 2.0)
	for i in 4:
		_pixel(c, p, i - 4, y + i, 9 - i * 2, 1, color)


func crystal(id:String,first:String,p:Vector2,axis:Vector2,rays:PackedVector2Array)->void:
	_effects.append({"kind":"gem","id":id,"first":first,"a":p,"axis":axis,"rays":rays,
		"age":0.0,"ttl":.31*float(impact_options().get("duration",1)),"color":preload("res://game/world/gems.gd").tint(id)})


func _combat_fx(c: CanvasItem) -> void:
	var stage=preload("res://game/world/warden_stage.gd")
	for e in _effects:
		if e.kind not in ["beam","ring","slash","bomb_blast"]:continue
		var u: float = e.age / e.ttl
		var tint := Color(e.color, 1.0 - u)
		var from: Vector2 = (e.a - cam).round()
		match e.kind:
			"bomb_blast":
				var radius := float(e.size)
				var swell := 0.36 + 1.12 * (1.0 - pow(1.0 - u, 2.4))
				var core_a := (1.0 - smoothstep(0.28, 1.0, u))
				var glow_sz := radius * (2.5 + 0.75 * u)
				c.draw_texture_rect(SOFT_GLOW, Rect2(from - Vector2.ONE * (glow_sz * 0.5), Vector2.ONE * glow_sz), false, Color("ff9438", core_a * 0.68))
				var ring_sz := maxf(16.0, radius * 2.65 * sqrt(u))
				c.draw_set_transform(from, u * 0.45, Vector2.ONE)
				c.draw_texture_rect(VFX_BOMB_RING, Rect2(-ring_sz * 0.5, -ring_sz * 0.5, ring_sz, ring_sz), false, Color("ffd485", (1.0 - u) * 0.94))
				c.draw_set_transform(Vector2.ZERO)
				var burst_sz := radius * 1.95 * swell
				c.draw_set_transform(from, -u * 0.35, Vector2.ONE)
				c.draw_texture_rect(VFX_STARBURST, Rect2(-burst_sz * 0.5, -burst_sz * 0.5, burst_sz, burst_sz), false, Color(Color("fff0ba").lerp(Color("ff6a34"), u * 0.78), core_a * 0.96))
				c.draw_set_transform(Vector2.ZERO)
				if u < 0.30:
					var flash_a := (1.0 - u / 0.30) * 0.92
					var fsz := radius * 1.25 * (0.72 + u)
					c.draw_texture_rect(SOFT_GLOW, Rect2(from - Vector2.ONE * (fsz * 0.5), Vector2.ONE * fsz), false, Color("fff9e2", flash_a))
			"beam":
				var tip: Vector2 = (e.b - cam).round()
				var weight := maxf(1.0, e.size * (1.0 - u))
				c.draw_line(from, tip, Color(tint, tint.a * 0.24), weight + 8.0, true)
				c.draw_line(from, tip, Color(tint, tint.a * 0.56), weight + 4.0, true)
				c.draw_line(from, tip, tint, weight + 1.8, true)
				c.draw_line(from, tip, Color("fff8e0", tint.a), maxf(0.8, weight * 0.85), true)
				stage.halo(c, tip, weight * 4.5 + 8.0, e.color, tint.a * 0.55)
				var bsz := (weight * 5.2 + 12.0) * (0.75 + 0.55 * u)
				var btint := Color(e.color.lerp(Color.WHITE, 0.45), tint.a * 0.90)
				c.draw_set_transform(tip, u * 0.8, Vector2.ONE)
				c.draw_texture_rect(VFX_STARBURST, Rect2(-bsz * 0.5, -bsz * 0.5, bsz, bsz), false, btint)
				c.draw_set_transform(Vector2.ZERO)
			"ring":
				var rad := maxf(0.5, e.size * sqrt(u))
				var sw_sz := maxf(10.0, rad * 3.25)
				var sw_tint := Color(e.color.lerp(Color.WHITE, 0.42), tint.a * 0.88)
				c.draw_set_transform(from, u * 0.35, Vector2.ONE)
				c.draw_texture_rect(VFX_SHOCKWAVE, Rect2(-sw_sz * 0.5, -sw_sz * 0.5, sw_sz, sw_sz), false, sw_tint)
				c.draw_set_transform(Vector2.ZERO)
				c.draw_arc(from, rad, 0.0, TAU, 40, Color(tint, tint.a * 0.65), 1.4, true)
				c.draw_arc(from, maxf(0.3, rad * 0.88), 0.0, TAU, 32, Color("fff9e4", tint.a * 0.55), 0.8, true)
			"slash":
				var middle: float = e.phi - 1.10 + 2.2 * u
				c.draw_arc(from, e.size - 4.5, middle - 0.92, middle + 0.82, 22, Color(tint, tint.a * 0.32), 6.5, true)
				c.draw_arc(from, e.size - 1.5, middle - 0.78, middle + 0.78, 22, tint, 2.6, true)
				c.draw_arc(from, e.size - 0.5, middle - 0.58, middle + 0.62, 18, Color("fffbe6", tint.a), 1.2, true)
				var lead: Vector2 = from + Vector2.from_angle(middle + 0.65) * (float(e.size) - 1.0)
				stage.halo(c, lead, 8.5, e.color, tint.a * 0.55)
				var ssz := 16.0 * (1.0 - 0.3 * u)
				c.draw_set_transform(lead, middle, Vector2.ONE)
				c.draw_texture_rect(VFX_STARBURST, Rect2(-ssz * 0.5, -ssz * 0.5, ssz, ssz), false, Color(e.color.lerp(Color.WHITE, 0.45), tint.a * 0.92))
				c.draw_set_transform(Vector2.ZERO)
	for bit in _pieces:
		if not bit.has("fluid"):continue
		var p: Vector2 = (bit.p - cam).round()
		var side := maxi(1, ceili(bit.size * minf(1.0, bit.life * 7.0)))
		# An excavation can drain a pool between physics and redraw.
		if not bubble_fits(p+cam,bit.fluid):continue
		c.draw_arc(p, float(side) * 0.75 + 0.6, 0.0, TAU, 10, Color(bit.tint, minf(0.85, bit.life * 2.4)), 0.8, true)
		c.draw_rect(Rect2(p - Vector2(0.5, 0.5), Vector2(0.8, 0.8)), Color("ffffff", minf(0.8, bit.life * 2.2)))


func _reticle(c: CanvasItem, cell: Vector2i, t: float) -> void:
	var p: Vector2 = dive.center_of(cell) - cam
	var active: bool = dive.drill_cell == cell
	var invalid: bool = dive.cave.hardness(cell.x, cell.y) < 0.0
	if "impact" in dive and dive.impact.locked(dive,cell):
		invalid = true
	var paint := RED if invalid else (AMBER if active else Color("ffead8"))
	if dive.surveying:
		paint = Color("95e7ff")
	c.draw_rect(Rect2(p - Vector2(10, 10), Vector2(20, 20)), Color(paint, 0.09 + 0.05 * sin(t * 8.0)))
	for dx in [-1, 1]:
		for dy in [-1, 1]:
			var a := p + Vector2(dx * 10, dy * 10)
			c.draw_line(a, a - Vector2(dx * 5.5, 0), Color(INK, 0.85), 3.4)
			c.draw_line(a, a - Vector2(0, dy * 5.5), Color(INK, 0.85), 3.4)
			c.draw_line(a, a - Vector2(dx * 5, 0), paint, 1.8)
			c.draw_line(a, a - Vector2(0, dy * 5), paint, 1.8)
			c.draw_rect(Rect2(a - Vector2(dx * 1.0, dy * 1.0) - Vector2(0.5, 0.5), Vector2(1.0, 1.0)), CREAM)
	var saved_dmg: float = float(dive.tile_damage.get(cell, 0.0)) if "tile_damage" in dive else 0.0
	var prog: float = dive.drill_part if active else saved_dmg
	if not invalid and (active or prog > 0.01):
		_pixel(c, p, -11, 11, 22, 4, INK)
		var fill := maxi(1, roundi(20 * clampf(prog, 0.0, 1.0)))
		_pixel(c, p, -10, 12, fill, 2, AMBER if active else Color("d99f54"))
		_pixel(c, p, -10, 12, fill, 1, CREAM if active else Color("f8e3b2"))
