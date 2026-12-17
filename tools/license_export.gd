extends SceneTree
## Use the exact engine build's notices in packaged, offline releases.
func _initialize() -> void:
	var file:=FileAccess.open("res://game/assets/legal/Godot.txt",FileAccess.WRITE)
	file.store_line(Engine.get_license_text())
	for entry in Engine.get_copyright_info():
		file.store_line("\n"+entry.name)
		for part in entry.parts:
			file.store_line("License: "+part.license)
			for line in part.copyright:
				file.store_line("Copyright "+line)
	for key in Engine.get_license_info():
		file.store_line("\n"+key+"\n"+Engine.get_license_info()[key])
	file.close()
	quit()
