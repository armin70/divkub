extends "res://meta/meta_progression.gd"

# Avoid touching the actual user:// save while running regression checks.
func _save() -> void:
	pass
