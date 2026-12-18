extends RefCounted
## Articulated atlas cutouts, in 128 × 112 native texels. Each limb is
## assigned a joint, a movement and a hand-fitted silhouette. Its texels
## are removed from the trunk before it is rotated. No fullscreen morph.
const Anatomy=preload("res://game/world/warden_limbs.gd")
const Art = preload("res://game/field/artwork.gd")
const INK := Color("19162c")
const CENTER := Vector2(64,56)
const CUTS := {
	1: [[32,71,"jaw",[8,65,31,69,55,77,75,72,96,76,111,67,125,112,4,112]],
		[63,27,"crown",[12,0,113,0,84,32,63,35,42,32]]],
	2: [[49,54,"neck",[0,17,37,17,47,41,43,64,29,78,0,84]],
		[64,67,"shell",[41,0,128,0,128,69,94,72,66,70,48,61,48,40]],
		[89,77,"foot",[77,75,99,74,121,112,74,112]]],
	3: [[35,54,"sickle",[0,0,45,0,37,12,29,37,38,57,41,85,0,101]],
		[93,54,"sickle",[128,0,83,0,91,12,99,37,90,57,87,85,128,101]],
		[63,72,"jaw",[48,67,63,78,80,67,92,112,34,112]]],
	4: [[43,41,"paw",[0,0,31,16,42,37,39,56,28,77,19,112,0,112]],
		[85,41,"paw",[128,0,97,16,86,37,89,56,100,77,109,112,128,112]],
		[64,33,"crown",[13,0,115,0,90,31,79,43,62,36,37,45,28,23]],
		[43,68,"jaw",[39,65,68,74,88,65,89,112,39,112]]],
	5: [[48,46,"neck",[0,0,74,0,69,19,78,32,64,54,47,61,27,93,0,112]],
		[90,58,"tail",[128,11,95,38,90,59,82,74,101,111,128,112]],
		[72,74,"foot",[55,71,80,72,89,112,47,112]]],
	6: [[69,52,"shell",[31,0,128,0,128,68,99,67,67,77,40,59,46,33]],
		[44,69,"neck",[0,29,28,31,40,57,47,72,34,87,0,91]],
		[80,76,"tail",[51,74,85,74,128,70,128,112,40,112]]],
	7: [[64,58,"canopy",[0,0,128,0,128,59,103,57,67,64,36,57,0,71]],
		[43,66,"tail",[0,62,33,57,47,66,48,112,0,112]],
		[87,66,"tail",[128,58,98,61,81,69,82,112,128,112]]],
	8: [[48,47,"antler",[0,0,61,0,58,34,47,51,27,48,0,56]],
		[80,47,"antler",[128,0,67,0,70,34,81,51,102,48,128,56]],
		[43,60,"ear",[0,46,38,52,48,70,29,75,0,83]],
		[85,60,"ear",[128,46,90,52,80,70,99,75,128,83]]],
	9: [[89,55,"tail",[75,0,128,0,128,83,100,70,86,56,87,31]],
		[76,72,"fin",[68,53,82,59,107,85,128,112,83,112,69,87]],
		[35,69,"jaw",[0,49,24,68,54,74,70,83,70,112,0,112]]],
	10: [[56,59,"wing",[0,0,46,0,56,49,49,63,24,60,0,48]],
		[72,59,"wing",[128,0,82,0,72,49,79,63,104,60,128,48]],
		[55,66,"fin",[0,48,32,60,53,64,58,71,43,94,0,112]],
		[73,66,"fin",[128,48,96,60,75,64,70,71,85,94,128,112]]],
	11: [[64,67,"twin",[0,0,39,0,56,27,60,53,72,68,81,79,63,94,0,112]],
		[93,43,"antler",[68,1,128,0,128,51,104,42,87,32]]],
	12: [[39,73,"paw",[0,29,27,40,44,65,37,82,0,88]],
		[83,58,"sickle",[128,0,128,89,96,78,80,54,88,36]],
		[63,81,"raft",[0,75,26,78,64,85,89,82,128,73,128,112,0,112]]],
	13: [[52,57,"wing",[0,0,36,0,51,36,55,53,27,68,0,60]],
		[76,57,"wing",[128,0,92,0,77,36,73,53,101,68,128,60]],
		[37,68,"tail",[0,58,29,56,48,70,44,112,0,112]],
		[91,68,"tail",[128,58,99,56,80,70,84,112,128,112]]],
	15: [[35,72,"claw",[0,37,25,44,42,66,38,91,11,112,0,112]],
		[93,72,"claw",[128,37,103,44,86,66,90,91,117,112,128,112]],
		[63,40,"furnace",[0,0,128,0,101,45,82,41,48,46,13,39]]],
	16: [[64,56,"iris",[62,35,80,44,83,63,65,79,45,65,46,48]]]
}
static var _cache := {}


static func _bake(no: int, id: String) -> Array:
	if _cache.has(no): return _cache[no]
	var source := Art.texture(id).get_image()
	if source.is_compressed(): source.decompress()
	if source.get_format() != Image.FORMAT_RGBA8: source.convert(Image.FORMAT_RGBA8)
	var layers := []
	for cut in CUTS[no]:
		var poly := PackedVector2Array()
		var vertices: Array = cut[3]
		var rect := Rect2i(vertices[0],vertices[1],1,1)
		for j in range(0, vertices.size(), 2):
			var v := Vector2i(vertices[j], vertices[j + 1])
			poly.append(Vector2(v))
			rect = rect.expand(v)
		var limb := Image.create(128, 112, false, Image.FORMAT_RGBA8)
		var joint := Vector2(cut[0], cut[1])
		for y in range(rect.position.y, mini(rect.end.y + 1, 112)):
			for x in range(rect.position.x, mini(rect.end.x + 1, 128)):
				var pixel := source.get_pixel(x,y)
				if pixel.a < 0.05: continue
				var p := Vector2(x,y)
				if Geometry2D.is_point_in_polygon(p + Vector2(0.5,0.5),poly):
					limb.set_pixel(x,y,pixel)
					# The overlapping joint covers the seam during a rotation.
					if p.distance_squared_to(joint)>78:
						# A narrow, darker underlap closes the atlas cut when
						# an arm rotates away. Never fill outside the silhouette.
						var inner:=p.move_toward(CENTER,7.0)
						if Geometry2D.is_point_in_polygon(inner+Vector2(.5,.5),poly):
							source.set_pixel(x,y,Color.TRANSPARENT)
						else:
							source.set_pixel(x,y,pixel.darkened(.28))
		layers.append([ImageTexture.create_from_image(limb),joint-CENTER,cut[2]])
	layers.push_front([ImageTexture.create_from_image(source),Vector2.ZERO,"body"])
	_cache[no] = layers
	return layers


static func _angle(movement: String, side: float, time: float, power: float, hit: float) -> float:
	var rhythm := sin(time * 3.3 + side)
	match movement:
		"jaw": return 0.03 * rhythm + 0.12 * power + 0.065 * hit
		"crown", "canopy": return 0.027 * sin(time * 2.7)
		"antler": return side * (0.035 * rhythm + power * 0.07)
		"ear": return side * (0.08 * rhythm - power * 0.15+.24*pow(maxf(0.0,cos(time*3.3+side)),9))
		"neck": return rhythm * 0.046 + power * 0.11 - hit * 0.2
		"sickle", "paw", "claw": return side * (0.063 * rhythm + power * 0.16 - hit * 0.38)
		"tail": return side * (0.145 * sin(time*4.3+side*.75) + power * 0.07 - hit * 0.17)
		"wing": return side * (0.26 * sin(time * 7.2) - power * 0.14 + hit * 0.31)
		"fin": return side * (0.16 * sin(time * 7.2 - 1.3) - power * 0.09 + hit * 0.12)
		"shell": return 0.03 * rhythm - power * 0.045 + hit * 0.15
		"raft": return 0.031 * sin(time * 3.1)
		"twin": return 0.04 * rhythm - power * 0.105 + hit * 0.16
		"foot": return side * 0.084 * sin(time * 3.1)
		"iris": return .18*sin(time*1.8)+power*.15
	return 0


static func paint(c: CanvasItem, beast, center: Vector2, time: float, power: float, hit: float, ink: Color, spin: float) -> void:
	var layers := _bake(beast.no, beast.id)
	var scale := 1.12 if beast.no not in [7,8,10,13,16] else 1.19
	var rise := 0.017 * sin(time * 2.9 + beast.no) - power * 0.036 + hit * 0.065
	var root := Transform2D(rise * beast.face + spin, Vector2(-beast.face * scale,scale), 0, center)
	for entry in layers:
		var joint: Vector2 = entry[1]
		var side := 1.0 if joint.x >= 0 else -1.0
		var movement: String = entry[2]
		var turn := _angle(movement, side, time, power, hit)
		var shift := Vector2.ZERO
		match movement:
			"jaw": shift.y = 3 * power + 4 * hit
			"crown","furnace": shift.y = -3 * power + 2 * hit
			"canopy": shift.y = -3 * power + 1.5 * sin(time * 4.3)
			"wing","antler": shift.y = -2.5 * power
			"paw","claw","sickle": shift.x = side * (power * 2.2 + hit * 4.4)
			"twin": shift.x = -power * 4.5
		var side_scale:=1.0
		if movement=="wing" or movement=="fin":
			var beat:=sin(7.2*time-(1.25 if movement=="fin" else 0.0))
			side_scale=.87+.13*beat+.08*power
		c.draw_set_transform_matrix(root * Transform2D(turn,Vector2(side_scale,1),0,joint + shift))
		c.draw_texture(entry[0], -CENTER - joint, ink)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	Anatomy.front(c,beast.no,root,time,power,hit)
