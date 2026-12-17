extends Node
## Ensure lazy-loaded game scripts compile before entering the test playthrough.
var errors:=0
var total:=0

func _ready() -> void:
	check_dir("res://game")
	print("GDSCRIPT · %d files | %d failed" % [total,errors])
	get_tree().quit(1 if errors else 0)

func check_dir(folder: String) -> void:
	for path in DirAccess.get_files_at(folder):
		if path.ends_with(".gd"):
			total+=1
			var script: Script=load(folder.path_join(path))
			if not script or not script.can_instantiate():
				errors+=1
	for sub in DirAccess.get_directories_at(folder):
		check_dir(folder.path_join(sub))
