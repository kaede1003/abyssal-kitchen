## From the project root run godot --headless -s tests/vista_bake.gd
## An optional -- ship argument refreshes only the articulated restaurant.
## Then run python3 tools/atlas_origin.py to stamp the source into the PNGs.
extends SceneTree

const Spacecraft = preload("res://tests/vista_ship.gd")
const Atmosphere = preload("res://tests/vista_sky.gd")
const Terrain = preload("res://tests/vista_terrain.gd")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var result := Spacecraft.new().bake().save_png("res://game/art/vista/spacecraft.png")
	if result != OK:
		push_error(error_string(result))
		quit(1)
		return
	if not args.has("ship"):
		for biome in range(3):
			var atlas := Image.create(960, 1960, false, Image.FORMAT_RGBA8)
			for dusk in [0, 1]:
				Atmosphere.new().bake(atlas, biome, dusk)
				Terrain.new().bake(atlas, biome, dusk)
			result = atlas.save_png("res://game/art/vista/land%d.png" % biome)
			if result != OK:
				push_error(error_string(result))
				quit(1)
				return
	quit()
