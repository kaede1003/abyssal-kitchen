extends SceneTree
## Verifies the HD pixel-art atlases, sharp-bilinear shader, cosmos/planet
## resolution upgrades, PNG Source provenance chunks, and zero legacy icon bypasses.
const Cast = preload("res://game/art/cast.gd")
const CastIcons = preload("res://game/art/cast_icons.gd")
const HDLayout = preload("res://game/art/cast/hd_layout.gd")
const IconLayout = preload("res://game/art/cast/icons_layout.gd")
const CrispShader = preload("res://game/art/pixel_crisp.gdshader")
const Cosmos = preload("res://game/space/cosmos.gd")
const PixelPlanet = preload("res://game/space/pixel_planet.gd")

var checks := 0
var errors := 0


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 16:
			push_error(msg)


func _has_png_source(res_path: String) -> bool:
	var raw := FileAccess.get_file_as_bytes(res_path)
	if raw.size() < 24:
		return false
	var tag := "tEXtSource".to_ascii_buffer()
	for i in range(8, raw.size() - tag.size()):
		var matched := true
		for j in tag.size():
			if raw[i + j] != tag[j]:
				matched = false
				break
		if matched:
			return true
	return false


func _region_has_ink(img: Image, rect: Rect2i) -> bool:
	var bounds := Rect2i(Vector2i.ZERO, img.get_size())
	if not bounds.encloses(rect) or not rect.has_area():
		return false
	for y in range(rect.position.y, rect.end.y, 2):
		for x in range(rect.position.x, rect.end.x, 2):
			if img.get_pixel(x, y).a > 0.25:
				return true
	return false


func _initialize() -> void:
	# 1. Verify sharp-bilinear pixel shader loads cleanly
	_check(CrispShader != null and CrispShader.code.contains("fwidth(texel)"), "pixel_crisp.gdshader loaded")
	var mat := ShaderMaterial.new()
	mat.shader = CrispShader
	_check(mat.shader == CrispShader, "ShaderMaterial binds pixel_crisp.gdshader")

	# 2. Verify all 3 4x HD atlases load cleanly as imported Texture2Ds and every slice contains ink inside bounds
	var diners_tex: Texture2D = load("res://game/art/cast/diners_hd.png")
	_check(diners_tex != null, "Load diners_hd.png Texture2D")
	var diners_img: Image = diners_tex.get_image() if diners_tex else null
	_check(diners_img != null and diners_img.get_size() == HDLayout.DINERS_SIZE, "diners_hd.png size matches HDLayout")
	for key: String in HDLayout.DINER_PARTS:
		var p: Array = HDLayout.DINER_PARTS[key]
		_check(diners_img != null and _region_has_ink(diners_img, Rect2i(p[0], p[1], p[2], p[3])), "Diner part valid: " + key)

	var beasts_tex: Texture2D = load("res://game/art/cast/beasts_hd.png")
	_check(beasts_tex != null, "Load beasts_hd.png Texture2D")
	var beasts_img: Image = beasts_tex.get_image() if beasts_tex else null
	_check(beasts_img != null and beasts_img.get_size() == HDLayout.BEASTS_SIZE, "beasts_hd.png size matches HDLayout")
	for key: String in HDLayout.BEAST_PARTS:
		var p: Array = HDLayout.BEAST_PARTS[key]
		_check(beasts_img != null and _region_has_ink(beasts_img, Rect2i(p[0], p[1], p[2], p[3])), "Beast part valid: " + key)

	var icons_tex: Texture2D = load("res://game/art/cast/icons_hd.png")
	_check(icons_tex != null, "Load icons_hd.png Texture2D")
	var icons_img: Image = icons_tex.get_image() if icons_tex else null
	_check(icons_img != null and icons_img.get_size() == IconLayout.SIZE, "icons_hd.png size matches IconLayout")
	for id: String in CastIcons.DATA:
		_check(IconLayout.REGIONS.has(id), "HD icon region exists for " + id)
		if IconLayout.REGIONS.has(id) and icons_img != null:
			var r: Rect2 = IconLayout.REGIONS[id]
			_check(_region_has_ink(icons_img, Rect2i(r.position, r.size)), "HD icon non-empty: " + id)

	# 3. Verify Cast._icon_sheet() loads at exact HD size and Cast.item() draws cleanly inside _draw()
	var sheet: Texture2D = Cast._icon_sheet()
	_check(sheet != null and Vector2i(sheet.get_size()) == IconLayout.SIZE, "Cast._icon_sheet() matches IconLayout.SIZE")
	var drew := [0]
	var dummy := Control.new()
	dummy.size = Vector2(64, 64)
	dummy.draw.connect(func() -> void:
		for id: String in CastIcons.DATA:
			Cast.item(dummy, Vector2(24, 24), id, 2.0, Color(0.8, 0.9, 1.0, 0.9))
			drew[0] += 1
	)
	root.add_child(dummy)
	dummy.queue_redraw()
	call_deferred("_finish", dummy, drew)


func _finish(dummy: Control, drew: Array) -> void:
	await process_frame
	await process_frame
	_check(drew[0] == CastIcons.DATA.size(), "Cast.item() rendered all %d HD icons inside _draw()" % CastIcons.DATA.size())
	dummy.queue_free()

	# 4. Verify Star Chart HD upgrades (960x540 nebula & 2x planet pixel density)
	var nebula := Cosmos.nebula()
	_check(nebula != null and nebula.get_size() == Vector2(960, 540), "Cosmos nebula is 960x540 HD")
	var planet := PixelPlanet.new(1, 42, 40.0, true)
	var pr: float = float(planet.mat.get_shader_parameter("pixel_radius"))
	_check(pr >= 56.0, "PixelPlanet pixel_radius upgraded for HD clarity")
	planet.free()

	# 5. Verify PNG Source provenance metadata on vista & cast HD rasters
	for path: String in [
		"res://game/art/vista/land0.png",
		"res://game/art/vista/land1.png",
		"res://game/art/vista/land2.png",
		"res://game/art/vista/spacecraft.png",
		"res://game/art/cast/diners_hd.png",
		"res://game/art/cast/beasts_hd.png",
		"res://game/art/cast/icons_hd.png",
	]:
		_check(_has_png_source(path), "Missing PNG Source provenance chunk: " + path)

	# 6. Verify no UI screen bypasses Cast.item() with legacy Cast.Rig.texture()
	for folder: String in ["res://game/field", "res://game/ui", "res://game/screen", "res://game/food"]:
		var dir := DirAccess.open(folder)
		if dir == null:
			continue
		for fname: String in dir.get_files():
			if not fname.ends_with(".gd"):
				continue
			var src := FileAccess.get_file_as_string(folder.path_join(fname))
			_check(not src.contains("Rig.texture("), "Legacy Rig.texture bypass in " + folder.path_join(fname))

	print("HD ART · %d checks | %d failed" % [checks, errors])
	quit(int(errors > 0))
