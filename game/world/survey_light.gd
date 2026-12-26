extends RefCounted
## Local beam & line-of-sight geometry. The visibility pass owns an opaque copy
## of the world. A 25x25 solid-tile bitmask (±12 tiles = ±240 px, full viewport)
## drives per-pixel GPU DDA raymarching for both the personal lamp aura and the
## directional lantern beam, casting crisp shadows behind walls and entities.
const LIMIT := 16
const HALF_LOS := 12
const LOS_SIZE := HALF_LOS * 2 + 1
const TRANSPARENT := ["air", "water", "swamp", "lava", "site_pot", "site_crate", "site_chest"]
const BEAM := """
uniform float los_enabled = 0.0;
uniform vec2 los_center_cell = vec2(0.0);
uniform int los_rock[25];
uniform vec4 survey_lens = vec4(0.0);
uniform vec4 survey_focus = vec4(0.0);
uniform float survey_spread = 0.44;
uniform int survey_count = 0;
uniform vec4 survey_body[16];

bool los_blocked(ivec2 rel) {
	if (abs(rel.x) > 12 || abs(rel.y) > 12) { return false; }
	return (los_rock[rel.y + 12] & (1 << (rel.x + 12))) != 0;
}

// Per-pixel DDA grid raymarch from orig to target against the 25x25 solid-tile
// bitmask (bits 0..24 only). Returns:
//   -1.0 : blocked by an intervening solid wall (or deep inside solid rock)
//    0.0 : clear line of sight to an open air/water/lava/prop pixel
//   (0,1]: clear line of sight directly onto the front face of a solid wall
float trace_grid(vec2 orig, vec2 target, float max_face_px) {
	vec2 v = target - orig;
	float dist = length(v);
	if (dist < 0.001) { return 0.0; }
	ivec2 base_cell = ivec2(floor(los_center_cell + vec2(0.5)));
	vec2 orig_tile_f = floor(orig / 20.0);
	ivec2 cell = ivec2(orig_tile_f) - base_cell;
	ivec2 goal = ivec2(floor(target / 20.0)) - base_cell;
	if (all(equal(cell, goal))) { return 0.0; }
	vec2 ray = v / dist;
	vec2 local_orig = clamp(orig - orig_tile_f * 20.0, vec2(0.0005), vec2(19.9995));
	ivec2 step_cell = ivec2(ray.x >= 0.0 ? 1 : -1, ray.y >= 0.0 ? 1 : -1);
	vec2 inv_ray = 1.0 / max(abs(ray), vec2(0.00001));
	vec2 gap = 20.0 * inv_ray;
	float dx0 = (ray.x >= 0.0) ? (20.0 - local_orig.x) : local_orig.x;
	float dy0 = (ray.y >= 0.0) ? (20.0 - local_orig.y) : local_orig.y;
	vec2 edge = vec2(dx0, dy0) * inv_ray;
	for (int j = 0; j < 28; j++) {
		if (all(equal(cell, goal))) { return 0.0; }
		float first = min(edge.x, edge.y);
		if (first > dist + 0.001) { return 0.0; }
		float incidence;
		if (abs(edge.x - edge.y) < 0.0005) {
			if (los_blocked(cell + ivec2(step_cell.x, 0)) && los_blocked(cell + ivec2(0, step_cell.y))) {
				return -1.0;
			}
			cell += step_cell;
			edge += gap;
			incidence = max(abs(ray.x), abs(ray.y));
		} else if (edge.x < edge.y) {
			cell.x += step_cell.x;
			edge.x += gap.x;
			incidence = abs(ray.x);
		} else {
			cell.y += step_cell.y;
			edge.y += gap.y;
			incidence = abs(ray.y);
		}
		if (los_blocked(cell)) {
			if (any(notEqual(cell, goal))) { return -1.0; }
			float thickness = max(0.0, dist - first);
			if (thickness > max_face_px) { return -1.0; }
			float face_fade = exp(-0.15 * thickness) * (1.0 - smoothstep(max_face_px * 0.68, max_face_px, thickness));
			return clamp((0.52 + 0.48 * incidence) * (0.14 + 0.86 * face_fade), 0.0, 1.0);
		}
	}
	return 0.0;
}

// Oriented towards the source, a solid receives a warm edge and a cooler
// far contour. Its shadow widens with distance from the lamp. Negative
// width denotes the rounded volume of a living stem or moving creature.
vec2 object_face(vec2 ray, float dist) {
	float first = 1000.0;
	float last = 1000.0;
	float opacity = 0.0;
	for (int j = 0; j < 16; j++) {
		if (j >= survey_count) { break; }
		vec4 shape = survey_body[j];
		vec2 half_size = abs(shape.zw);
		float enter;
		float leave;
		float cover = 1.0;
		if (shape.z < 0.0) {
			vec2 local = shape.xy / half_size;
			vec2 dir = ray / half_size;
			float len = dot(dir, dir);
			float projection = dot(local, dir) / len;
			vec2 radial = local - dir * projection;
			float depth = 1.0 - dot(radial, radial);
			if (depth <= 0.0) { continue; }
			float r = sqrt(depth / len);
			enter = projection - r;
			leave = projection + r;
			cover = 0.78 * smoothstep(0.0, 0.25, depth);
		} else {
			vec2 inv = mix(vec2(-1.0), vec2(1.0), step(vec2(0.0), ray)) / max(abs(ray), vec2(0.000001));
			vec2 a = (shape.xy - half_size) * inv;
			vec2 b = (shape.xy + half_size) * inv;
			enter = max(min(a.x, b.x), min(a.y, b.y));
			leave = min(max(a.x, b.x), max(a.y, b.y));
			if (enter > leave) { continue; }
			cover = smoothstep(0.0, 1.0, leave - enter);
		}
		if (enter > 0.0 && enter <= dist && enter < first) {
			first = enter;
			last = leave;
			opacity = cover;
		}
	}
	if (first > dist) { return vec2(0.0); }
	float depth = (dist - first) / max(0.01, last - first);
	float reflection = 1.0 - smoothstep(0.0, 0.75, depth);
	return vec2(opacity * reflection, opacity * smoothstep(0.25, 1.0, depth));
}

// Evaluates the Lantern Drone directional searchlight cone.
// Returns vec4(direct_illum_gain, entity_shadow, surface_contact, narrow_core)
// and outputs volumetric shaft / wall-catchlight bloom in out_bloom.
vec4 survey_eval(vec3 base_rgb, vec2 world, float darkness, out vec3 out_bloom) {
	out_bloom = vec3(0.0);
	float reach = survey_focus.x;
	if (reach <= 0.0) { return vec4(0.0); }
	vec2 v = world - survey_lens.xy;
	vec2 axis = survey_lens.zw;
	float along = dot(axis, v);
	if (along < 2.2 || along >= reach) { return vec4(0.0); }
	float side = dot(v, vec2(-axis.y, axis.x));
	float spread = max(0.30, survey_spread);
	float slope = side / (3.4 + along * spread);
	float dist = length(v);
	if (abs(slope) >= 1.0 || dist >= reach || dist < 0.001) { return vec4(0.0); }
	vec2 ray = v / dist;
	float rock = trace_grid(survey_lens.xy, world, 12.0);
	if (rock < 0.0) { return vec4(0.0); }
	vec2 body = object_face(ray, dist);
	float pupil = smoothstep(0.77, 1.19, length((world - survey_focus.zw) / vec2(8.1, 12.7)));
	float u = dist / reach;
	float edge = 1.0 - smoothstep(0.18, 1.0, abs(slope));
	float long_fade = (1.0 - 0.36 * u) * (1.0 - smoothstep(0.62, 1.0, u));
	float power = smoothstep(2.6, 6.2, dist) * edge * long_fade;
	float shadow = body.y;
	float contact = max(rock, body.x);
	float narrow = exp(-10.5 * slope * slope);
	float dust = sin(26.0 * slope + survey_focus.y * 0.63) * sin(14.0 * slope - survey_focus.y * 0.40);
	float shaft = (0.32 + 0.17 * narrow + 0.030 * dust) * (1.0 - smoothstep(0.0, 0.34, contact));
	float luminance = dot(base_rgb, vec3(0.25, 0.59, 0.16));
	vec3 amber = mix(vec3(1.0, 0.72, 0.38), vec3(1.0, 0.94, 0.74), 0.28 + 0.62 * narrow);
	vec3 reflection = (base_rgb * vec3(1.42, 1.20, 0.88) + amber * (0.24 + 0.82 * contact)) * sqrt(contact);
	float shaft_scale = mix(0.74, 1.04, darkness);
	out_bloom = (shaft * amber * shaft_scale + reflection * 0.84) * (1.0 - 0.52 * luminance) * power * pupil * (1.0 - shadow);
	float rock_vis = (rock > 0.0) ? clamp(rock * 1.18, 0.0, 1.0) : 1.0;
	float beam_illum = power * rock_vis * (1.0 - shadow * 0.88) * (1.08 + 0.24 * narrow);
	return vec4(beam_illum, power * shadow, contact, narrow);
}
"""
var rows := PackedInt32Array()
var hulls := PackedVector4Array()
var count := 0
var _center := Vector2i.MAX
var _revision := -1


func _init() -> void:
	rows.resize(LOS_SIZE)
	hulls.resize(LIMIT)


static func _is_opaque(cave, x: int, y: int) -> bool:
	return cave.tile(x, y) not in TRANSPARENT


func _rock(d, origin: Vector2) -> Vector2i:
	var center: Vector2i = d.tile_at(origin)
	var change: int = d.cave._art.revision if d.cave._art != null else -1
	if center == _center and change == _revision:
		return center
	_center = center
	_revision = change
	for j in LOS_SIZE:
		var bits := 0
		var ty := center.y + j - HALF_LOS
		for x in LOS_SIZE:
			if _is_opaque(d.cave, center.x + x - HALF_LOS, ty):
				bits |= 1 << x
		rows[j] = bits
	return center


func _add(orb, at: Vector2, extent: Vector2, round_body: bool) -> void:
	if count >= LIMIT or extent.x <= 0.0 or extent.y <= 0.0:
		return
	var v: Vector2 = at - orb.position
	var ahead: float = orb.axis.dot(v)
	var bound := extent.length()
	var span: float = orb.reach()
	if ahead < -bound or ahead > span + bound:
		return
	var spread: float = orb.cone_spread() if orb.has_method("cone_spread") else 0.44
	if absf(v.cross(orb.axis)) > 3.8 + ahead * (spread + 0.04) + bound * 1.10:
		return
	hulls[count] = Vector4(v.x, v.y, -extent.x if round_body else extent.x, extent.y)
	count += 1


func collect(d, orb) -> void:
	count = 0
	for item in d.caches:
		var fruit: bool = item.kind == "fruit"
		_add(orb, d.cache_pos(item), Vector2(4, 4) if fruit else Vector2(8, 7.5), fruit)
	for m in d.fauna.mobs:
		if m.hp <= 0.0:
			continue
		var size := Vector2(12, 10) if m.kind == "mole" else Vector2(9, 8)
		if m.kind == "boss":
			if not m.get("field_boss", false) and not d.fauna.boss_active:
				continue
			if m.has("plates"):
				var worm = d.fauna.free_guard.body if m.get("field_boss", false) else d.fauna.wyrm
				if worm:
					for i in range(1, worm.spine.size(), 2):
						if not worm._disabled[i]:
							_add(orb, worm.spine[i].origin, Vector2(13, 10), true)
			size = Vector2(21, 18)
		elif m.has("hunt"):
			size = Vector2(19, 16)
		elif m.elite:
			size *= 1.56
		_add(orb, m.p, size, true)
	if count >= LIMIT:
		return
	if d.life and not d.fauna.boss_active and d.fauna.free_guard.active.is_empty():
		for creature in d.life.actors:
			if creature.awake:
				_add(orb, creature.p, Vector2(creature.size) * 0.43, true)
	if not d.flora or count >= LIMIT:
		return
	var span := maxf(120.0, orb.reach() + 24.0)
	for stem in d.flora._within(Rect2(orb.position - Vector2(span, span), Vector2(span * 2.0, span * 2.0))):
		if d.flora._standing(d.cave, stem):
			_add(orb, stem.point(0.5), Vector2(minf(stem.radius * 0.54, 6.5), stem.height * 0.5), true)


func project_los(mat: ShaderMaterial, d, eye: Vector2) -> void:
	var center := _rock(d, eye)
	mat.set_shader_parameter("los_enabled", 1.0)
	mat.set_shader_parameter("los_center_cell", Vector2(center))
	mat.set_shader_parameter("los_rock", rows)


func project(mat: ShaderMaterial, d, orb, eye: Vector2 = Vector2.INF) -> void:
	var los_eye: Vector2 = eye if eye.is_finite() else (Vector2(d.actor) + Vector2(0.0, -4.0))
	project_los(mat, d, los_eye)
	if not orb.active:
		mat.set_shader_parameter("survey_focus", Vector4.ZERO)
		mat.set_shader_parameter("survey_count", 0)
		return
	collect(d, orb)
	var p: Vector2 = orb.position
	var spread: float = orb.cone_spread() if orb.has_method("cone_spread") else 0.44
	mat.set_shader_parameter("survey_lens", Vector4(p.x, p.y, orb.axis.x, orb.axis.y))
	mat.set_shader_parameter("survey_focus", Vector4(orb.reach(), orb.clock, d.actor.x, d.actor.y - 2.0))
	mat.set_shader_parameter("survey_spread", spread)
	mat.set_shader_parameter("survey_count", count)
	if count:
		mat.set_shader_parameter("survey_body", hulls)

