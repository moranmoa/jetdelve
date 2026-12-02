extends Node
## Loads every script so parse/type errors show up (run as a scene so autoloads exist):
##   godot --headless res://tools/check.tscn

func _ready() -> void:
	var bad := 0
	for dir in ["res://scripts/autoload", "res://scripts/game", "res://scripts/ui"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				var s = load(dir + "/" + f)
				if s == null or not s.can_instantiate():
					print("FAILED: ", f)
					bad += 1
	print("checked, failures: ", bad)
	get_tree().quit()
