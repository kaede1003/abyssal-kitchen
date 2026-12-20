extends RefCounted
## Character-only cave lighting. Drawings use the same pose and feet as the
## surface, but are lit before liquid menisci, relic light and visibility.
const Horizon = preload("res://game/world/horizon.gd")
const Stone = preload("res://game/world/cavern_atlas.gd")
const Wildlife = preload("res://game/field/life_art.gd")
const TERRAIN := [
	Color("6e96ab"),Color("5cae9d"),Color("ac8268"),Color("d87854"),
	Color("5d9976"),Color("5182ae"),Color("4796ae"),Color("9283b7"),
	Color("7fa6de"),Color("588cc2"),Color("866dba"),Color("98567b"),
	Color("689772"),Color("7780a6"),Color("8d7195"),Color("e05e44"),Color("7965a9")
]
const LIQUID := {"water":Color("218cbb"),"swamp":Color("598759"),"lava":Color("e25b27")}
const RADIUS := {"lava":79,"water":44,"swamp":47,"gate":64,"crystal":58,"cap":53}
const FIELD := Rect2(-30,-36,540,342)
const LIGHT := """
shader_type canvas_item;
render_mode unshaded;
uniform vec4 body;
uniform vec4 sky;
uniform vec4 key;
uniform vec4 lamp;
uniform vec4 wet;
uniform vec4 banks;
uniform vec3 scroll;
varying vec2 stage;
varying vec4 pigment;
void vertex() {
	stage = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy / 3.0;
	pigment = COLOR;
}
void fragment() {
	vec4 sample_color;
	vec2 dx_uv = dFdx(UV);
	vec2 dy_uv = dFdy(UV);
	bool untextured = TEXTURE_PIXEL_SIZE.x > 0.5 && TEXTURE_PIXEL_SIZE.y > 0.5;
	vec2 uv = UV;
	if (untextured) {
		sample_color = vec4(1.0);
	} else {
		// True resolution-adaptive sharp-bilinear sampling:
		// 1 physical screen pixel transition at texel edges (no 0.28 blur floor,
		// no destructive 5-tap blur), keeping sprites razor-sharp from 720p to 4K+.
		vec2 texel = UV / TEXTURE_PIXEL_SIZE;
		vec2 fw = fwidth(texel);
		vec2 width = clamp(fw, vec2(0.001), vec2(1.0));
		vec2 d = fract(texel) - 0.5;
		uv = (floor(texel) + 0.5 + sign(d) * max((abs(d) - 0.5) / width + 0.5, vec2(0.0))) * TEXTURE_PIXEL_SIZE;
		sample_color = texture(TEXTURE, uv);
		// Gentle 4-tap supersampling ONLY when a dense atlas is minified below 1:1
		// (inactive when magnified at 1440p/4K), preventing 1px outline shimmer.
		float minify = smoothstep(1.20, 2.05, max(fw.x, fw.y));
		if (minify > 0.001 && TEXTURE_PIXEL_SIZE.x < 0.08 && sample_color.a > 0.01) {
			vec2 sdx = dx_uv * 0.26;
			vec2 sdy = dy_uv * 0.26;
			vec4 c0 = textureLod(TEXTURE, uv - sdx - sdy, 0.0);
			vec4 c1 = textureLod(TEXTURE, uv + sdx - sdy, 0.0);
			vec4 c2 = textureLod(TEXTURE, uv - sdx + sdy, 0.0);
			vec4 c3 = textureLod(TEXTURE, uv + sdx + sdy, 0.0);
			float wsum = c0.a + c1.a + c2.a + c3.a;
			if (wsum > 0.02) {
				vec3 avg = (c0.rgb * c0.a + c1.rgb * c1.a + c2.rgb * c2.a + c3.rgb * c3.a) / wsum;
				float seam = length(avg - sample_color.rgb);
				sample_color.rgb = mix(sample_color.rgb, avg, minify * 0.42 * (1.0 - smoothstep(0.28, 0.72, seam)));
			}
		}
	}
	// Resolution-independent 1-texel silhouette rim probe along the key light axis.
	vec2 rim_step = untextured ? vec2(0.0) : key.xy * TEXTURE_PIXEL_SIZE * 1.15;
	float neighbor = untextured ? 1.0 : texture(TEXTURE, uv + rim_step).a;
	vec4 paint = pigment * sample_color;
	vec2 local = (stage - body.xy) / body.zw;
	float edge = smoothstep(0.23, 0.90, length(local));
	vec2 normal = local / max(length(local), 0.001);
	float facing = dot(normal, key.xy);
	float y = clamp(0.5 + 0.5 * local.y, 0.0, 1.0);
	float upper = 1.0 - y * y;
	float luminance = dot(paint.rgb, vec3(.275, .59, .135));
	// Protect crisp dark pixel-art ink outlines from being washed into flat gray.
	float ink_mask = 1.0 - smoothstep(0.06, 0.20, luminance);
	float ink_damp = 1.0 - ink_mask * 0.85;
	float darkness = (1.0 - smoothstep(.095, .42, luminance)) * ink_damp;
	float light = max(facing, 0.0) * edge;
	float band = (1.0 - neighbor) * edge * max(0.0, facing) * (1.0 - ink_mask * 0.55);
	float hero = key.z;
	float fog = sky.a * (1.0 - ink_mask * 0.78);
	float rim = band * (.22 + .24 * lamp.a);
	// A subtle grazing bounce rounds the shadow side while keeping contours crisp.
	float bounce = smoothstep(.38, .98, -facing) * smoothstep(.46, 1.0, edge) * ink_damp;
	float gloss = exp(-9.0 * pow(abs(local.y + .42 + .16 * local.x), 2.0)) * (1.0 - ink_mask);
	vec3 diffuse = mix(vec3(luminance), paint.rgb, .96 + .04 * hero);
	// Crisp cavern ambient shading that harmonizes with foreground terrain without muddying sprites.
	vec3 shade = vec3(.78, .81, .88) + sky.rgb * .22;
	shade *= .86 + .15 * upper + .05 * hero;
	vec3 lit = diffuse * shade;
	lit += vec3(.045, .064, .088) * bounce * (.35 + darkness);
	lit += mix(sky.rgb, lamp.rgb, .35) * gloss * (.028 + .068 * light) * (.30 + luminance);
	lit += (.014 + .022 * y) * mix(sky.rgb, vec3(.65, .45, .3), .35) * darkness;
	lit += darkness * (vec3(.010, .016, .028) + sky.rgb * .028);
	lit += sky.rgb * .036 * upper * ink_damp;
	lit += lamp.rgb * ((.032 + .29 * light) * lamp.a * (.26 + luminance) * (1.0 - ink_mask * 0.78) + rim);
	lit += sky.rgb * (.072 * light + .038 * edge * (1.0 - upper)) * ink_damp;
	// Keep the chef's luminous cyan eyes and combat signals legible.
	float eye = smoothstep(.38, .77, paint.g - paint.r) * smoothstep(.47, .87, paint.b);
	float signal_hot = smoothstep(.42, .76, paint.r - paint.b);
	float emission = hero * (eye * .88 + .14) + signal_hot * (.27 * hero + .48 * key.w);
	lit += hero * upper * max(0.0, paint.r - .42) * vec3(.16, .068, .012);
	lit = mix(lit, paint.rgb, clamp(emission, 0.0, .90));
	// Preserve crisp folds in the chef's enamel cap and bright scale highlights.
	vec3 enamel = paint.rgb * (vec3(.90, .885, .88) + sky.rgb * .12) + lamp.rgb * rim * .16;
	lit = mix(lit, enamel, smoothstep(.58, .92, luminance) * .76);
	vec3 excess = max(lit - .88, vec3(.0));
	lit = min(lit, vec3(.88)) + excess / (vec3(1.0) + excess * 1.35);
	lit = mix(lit, sky.rgb * vec3(.58, .61, .69), fog);
	vec2 world = stage + scroll.xy;
	float dx = floor(world.x / 20.0) - banks.w;
	float line = dx < -.5 ? banks.x : (dx > .5 ? banks.z : banks.y);
	float depth = world.y - line;
	float immersed = smoothstep(-.15, .58, depth);
	float caustic = smoothstep(.26, .92, sin(.75 * world.y + .17 * world.x + scroll.z + 1.8 * sin(world.x * .31 - scroll.z)));
	vec3 drowned = lit * vec3(.73, .84, .91) + wet.rgb * (.15 + .115 * caustic);
	drowned += vec3(.12, .20, .23) * max(0.0, 1.0 - abs(depth - .75) * .61);
	lit = mix(lit, drowned, immersed);
	// Untextured UI marks, particles and glows are already additive art.
	float apply = wet.a;
	if (untextured && signal_hot > .28) { apply *= .42; }
	if (pigment.a < .66) { apply *= .12; }
	if (untextured && pigment.a < .92 && luminance < .2) {
		paint.a *= .48;
	}
	COLOR = vec4(mix(paint.rgb, clamp(lit, vec3(0), vec3(1)), apply), paint.a);
}
"""
enum Role { SPECIMEN, HOSTILE, PILOT }
var _shader: Shader
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _radii := PackedFloat32Array()
var _collected := -1.0
var _origin := Vector2.INF
var _revision := -1
var _tick := 0


class Figure extends Node2D:
	var view
	var role: int
	var m: Dictionary = {}
	var point: Vector2
	var shade: ShaderMaterial
	var probe := Vector2.INF
	var stamp := -1
	var previous := -1.0
	var previous_axis := Vector2.UP
	var target_axis := Vector2.UP
	var illumination := Vector4.ZERO
	var target_light := Vector4.ZERO
	var last_bounds := Vector4.ZERO
	var old_water := Vector4.ZERO
	var old_wet := Color.TRANSPARENT
	var immersed := false

	func _draw() -> void:
		var d = view.dive
		match role:
			Role.SPECIMEN: Wildlife.draw(self,m,view.cam,d.actor)
			Role.HOSTILE: view._beast(point,d.elapsed,m,self)
			Role.PILOT: view._diver(point,d.elapsed,self)


## These layers keep the order of cable and highlights independent of sprites.
class Pass extends Node2D:
	var dive
	var paint: Callable
	func _draw() -> void:
		paint.call(self)


func pass_layer(view, id: String, paint: Callable) -> Pass:
	var layer := Pass.new()
	layer.name = id
	layer.dive = view.dive
	layer.paint = paint
	view.add_child(layer)
	return layer


func figure(parent: Node, view, role: int) -> Figure:
	if _shader==null:
		_shader = Shader.new()
		_shader.code = LIGHT
	var actor := Figure.new()
	actor.view = view
	actor.role = role
	actor.shade = ShaderMaterial.new()
	actor.shade.shader = _shader
	actor.material = actor.shade
	actor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	parent.add_child(actor)
	return actor


func _source(at: Vector2, radius: float, color: Color, intensity: float) -> void:
	_points.append(at)
	_radii.append(radius)
	_colors.append(Color(color,intensity))


func gather(d, cam: Vector2) -> void:
	var art = d.cave._art
	# Slowly changing light sources are shared. Re-sample immediately on a
	# cut, a change in geology, or a fast move to a different part of the map.
	var elapsed: float=d.elapsed
	if elapsed>=_collected and elapsed-_collected<.066 and cam.distance_squared_to(_origin)<64.0 and art.revision==_revision:
		return
	_collected=elapsed
	_origin=cam
	_revision=art.revision
	_tick+=1
	_points.clear()
	_colors.clear()
	_radii.clear()
	# Reuse the terrain's visible-light list. No additional cave scan.
	for block in art._lights:
		if block.fluid and (not block.above or block.height<=2): continue
		if not art.charted(d.sight.visible,block.cell,d.cave.width): continue
		var kind: String = block.kind
		var power := .58 if kind=="lava" else .26 if block.fluid else .51
		var origin: Vector2 = block.origin+Vector2(10,21-block.height if block.fluid else 10)
		_source(origin,float(RADIUS.get(kind,45)),Stone.LIGHT[kind],power)
	# The raised lamp lights the actual visible pixels in the survey
	# pass. A second omnidirectional bulb would leak through thin walls.
	if not ("survey_orb" in d.view and d.view.survey_orb.active):
		_source(d.actor+Vector2(d.facing*2,-6),79,Color("ffdb96"),.61)
	# Light the nearby helmet, fauna and equipment with the same hue as
	# the actual hit. Ignore events outside the visible layer.
	if "_effects" in d.view:
		for e in d.view._effects:
			if e.kind in ["salvo","gem","accent"] and e.age<e.ttl*.72 and FIELD.has_point(e.a-cam):
				var point:Vector2=e.a
				if e.kind=="salvo":point+=e.direction*12
				_source(point,56.0,e.color,(1.0-e.age/e.ttl)*.84)
				continue
			if e.kind!="impact" or e.age>e.ttl*.65 or not FIELD.has_point(e.a-cam):continue
			if not art.charted(d.sight.visible,d.tile_at(e.a),d.cave.width):continue
			_source(e.a,clampf(62*e.force,43,135),e.color,(1.0-e.age/e.ttl)*.88)
	if "projectiles" in d and d.projectiles:
		for ball in d.projectiles.flights:
			if not FIELD.has_point(ball.p-cam) or not art.charted(d.sight.visible,d.tile_at(ball.p),d.cave.width):continue
			var hue:Color=d.projectiles.Paint.HOT if ball.gun.id=="scatter" else d.projectiles.Paint.COLD
			_source(ball.p,46,hue,.68)
		var path:PackedVector2Array=d.projectiles.cord.get("path",PackedVector2Array())
		if not path.is_empty() and FIELD.has_point(path[-1]-cam) and art.charted(d.sight.visible,d.tile_at(path[-1]),d.cave.width):
			_source(path[-1],41,d.projectiles.Paint.MAGENTA,.57)
	# Temple torches are painted after the fauna. Sample their established
	# seats here so the lit edge faces the torch, even when the body moves.
	if d.cave.sites:
		for room in d.cave.sites.rooms:
			var bounds: Rect2=d.cave.sites._rect(room,cam)
			if not FIELD.grow(65).intersects(bounds):continue
			if room.micro:
				_source(bounds.position+cam+Vector2(30,20),53,Color("ffbf66"),.32)
			else:
				var tint:Color=[Color("ffb468"),Color("68eddd"),Color("ffbc62"),Color("6dcffe")][room.culture]
				for x in [32,248]:
					_source(bounds.position+cam+Vector2(x,53),80,tint,.67)
	if d.life and not d.fauna.boss_active:
		for child in d.life.actors:
			if child.awake and child.kind in [0,2,5,6] and FIELD.grow(40).has_point(child.p-cam):
				var hue: Color = Color("ffc554") if child.no in [1,31] else child.light
				_source(child.p,52,hue,.52)


func _ambient(d, p: Vector2) -> Color:
	# The backdrop already knows the exact, curved zone blend for this
	# location. Reuse its four taps rather than switching colors at a tile.
	var weights: Dictionary=d.cave._art._depth.atmosphere.horizon.weights(p)
	var color:=Color(0,0,0,0)
	for zone in weights:
		var pigment: Color=TERRAIN[zone]
		color += pigment.lerp(Horizon.GRADE[zone],.22)*float(weights[zone])
	return color


func _water(actor: Figure, d, p: Vector2, bounds: Vector2, strength: float) -> void:
	var column := floori(p.x/20)
	var lower := floori((p.y+bounds.y)/20.0)
	var upper := floori((p.y-bounds.y)/20.0)-1
	var line := Vector4(4096,4096,4096,column)
	var water := Color.BLACK
	for side in 3:
		var x := column+side-1
		if absf(p.x-(x+.5)*20.0)>10+bounds.x*1.4:continue
		for y in range(lower,upper-1,-1):
			var amount: float = d.cave.fluid_level(x,y)
			if amount<=.08: continue
			var fluid: String = d.cave.tile(x,y)
			if not LIQUID.has(fluid): continue
			line[side] = roundf((y+1-amount)*20.0)
			water = LIQUID[fluid]
	var ink := Color(water,strength)
	actor.immersed = water!=Color.BLACK
	if actor.old_water!=line:
		actor.shade.set_shader_parameter("banks",line)
		actor.old_water=line
	if actor.old_wet!=ink:
		actor.shade.set_shader_parameter("wet",ink)
		actor.old_wet=ink


func _light(actor: Figure, d, at: Vector2) -> void:
	var pilot := actor.role == Role.PILOT
	var combat := actor.role == Role.HOSTILE
	var sky := _ambient(d,at)
	var eye: Vector2 = d.actor
	var fog := .023 if pilot else .047+smoothstep(62,230,at.distance_to(eye))*.046
	var daylight := (1-smoothstep(0,220,at.y))*.11
	var rgb := Vector3(sky.r,sky.g,sky.b)*.23+Vector3(.24,.21,.20)
	var energy := .27+daylight
	var direction := Vector2(-.33,-.8)*(.39+daylight)
	for i in _points.size():
		var v := _points[i]-at
		var rad := _radii[i]
		var square := v.length_squared()
		if square<.01 or square>rad*rad: continue
		var weight := 1.0-square/(rad*rad)
		var color := _colors[i]
		weight *= weight*color.a*smoothstep(5,16,sqrt(square))
		rgb += Vector3(color.r,color.g,color.b)*weight
		direction += v.normalized()*weight
		energy += weight
	# The orb's mount has a guaranteed clear line to the backpack.
	# Retain only the gentle enamel rim on the pilot under the visor mask.
	if pilot and "survey_orb" in d.view and d.view.survey_orb.active:
		var v:Vector2=d.view.survey_orb.position-at
		direction+=v.normalized()*.49
		rgb+=Vector3(.51,.46,.35)
		energy+=.46
	actor.target_axis=direction.normalized() if direction.length_squared()>.0005 else actor.previous_axis
	var emit := rgb/maxf(.2,maxf(rgb.x,maxf(rgb.y,rgb.z)))
	actor.target_light=Vector4(emit.x,emit.y,emit.z,minf(.94,energy))
	actor.shade.set_shader_parameter("sky",Color(sky,fog))
	actor.stamp = _tick
	actor.probe = at


func prepare(actor: Figure, d, cam: Vector2, at: Vector2, bounds: Vector2) -> Vector2:
	var coverage := smoothstep(2,25,at.y+bounds.y)
	var moved := actor.probe.distance_squared_to(at)
	var fresh := actor.stamp!=_tick or moved>6.25
	var now: float=d.elapsed
	var dt := now-actor.previous
	var relative := at-cam
	var body := Vector4(relative.x,relative.y,bounds.x,bounds.y)
	if fresh:
		_light(actor,d,at)
	if fresh or actor.immersed or at.y<26:
		_water(actor,d,at,bounds,coverage)
	if not actor.visible:actor.show()
	var ease := 1.0
	if dt==0.0 and not fresh:
		ease=0.0
	elif moved<81.0 and dt>0 and dt<.12 and Game.settings.motion:
		ease=1.0-exp(-dt*23.0)
	var pilot := actor.role==Role.PILOT
	var combat := actor.role==Role.HOSTILE
	var axis:=actor.previous_axis.lerp(actor.target_axis,ease)
	var illumination:=actor.illumination.lerp(actor.target_light,ease)
	if body!=actor.last_bounds:
		actor.shade.set_shader_parameter("body",body)
		actor.last_bounds=body
	if fresh or not axis.is_equal_approx(actor.previous_axis):
		actor.shade.set_shader_parameter("key",Vector4(axis.x,axis.y,1.0 if pilot else 0.0,1.0 if combat else .43))
		actor.previous_axis=axis
	if fresh or not illumination.is_equal_approx(actor.illumination):
		actor.shade.set_shader_parameter("lamp",illumination)
		actor.illumination=illumination
	actor.shade.set_shader_parameter("scroll",Vector3(cam.x,cam.y,now if Game.settings.motion else 0.0))
	actor.previous=now
	actor.queue_redraw()
	return axis


func shadow(c: CanvasItem, feet: Vector2, radius: float, axis: Vector2, distance := 0.0) -> void:
	if distance>29.0:return
	var reach := clampf(1-distance/30.0,0,1)
	var mid := feet+Vector2(-axis.x*(2.1+distance*.18),.85)
	var span := Vector2(radius*(1.85+distance*.018),3.05+distance*.09)
	c.draw_texture_rect(Stone.halo,Rect2(mid-span,span*2),false,Color(.09,.075,.16,.78*reach))
	var r := radius*(.93+distance*.012)
	if reach>.65:
		for i in 4:
			var half := r*(1-absf(1.7-i)*.17)
			var offset := Vector2(-half, .5*i-.65)
			c.draw_rect(Rect2(mid+offset,Vector2(half*2,.55)),Color(.055,.065,.135,(.57-.08*absf(1.7-i))*reach))
