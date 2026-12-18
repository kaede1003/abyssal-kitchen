extends ColorRect
## World kinds 0–2 are landable. Kind 3 is a satellite and 4 a star.
const SHADER = preload("res://game/space/planet.gdshader")
var mat: ShaderMaterial
var radius: float

func _init(kind: int, seed_id: int, r: float, has_ring: bool=false) -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	radius=r
	size=Vector2.ONE*r*4
	mat=ShaderMaterial.new()
	mat.shader=SHADER
	mat.set_shader_parameter("kind",kind)
	mat.set_shader_parameter("ring",has_ring)
	mat.set_shader_parameter("world_seed",float(seed_id%1027)*.091)
	mat.set_shader_parameter("pixel_radius",maxf(12.0,roundf(r*1.48)))
	material=mat

func point(center: Vector2, time: float, light: Vector2=Vector2(-.67,-.72), zoom: float=1.) -> void:
	position=(center-size*.5*zoom).round()
	scale=Vector2.ONE*zoom
	mat.set_shader_parameter("tick",time)
	mat.set_shader_parameter("sun_dir",light)
