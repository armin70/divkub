extends SceneTree

# Catch broken animation keys and paths when replacing an artist scene.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures := 0
	var count := 0
	var holder := Node3D.new()
	root.add_child(holder)
	var manager := CardVFXManager3D.new()
	holder.add_child(manager)
	for file in DirAccess.get_files_at("res://data/vfx"):
		if not file.ends_with(".tres") or file.begins_with("combat_result_"):
			continue
		var fx := load("res://data/vfx/" + file) as CardVFXDefinition
		if fx == null or fx.scene == null:
			push_error("Missing effect scene for " + file)
			failures += 1
			continue
		var effect := fx.scene.instantiate() as Node3D
		holder.add_child(effect)
		count += 1
		var found := false
		for node in effect.find_children("*", "AnimationPlayer", true, false):
			var player := node as AnimationPlayer
			var key := manager._choose_animation_name(player, fx.animation_name)
			if key == &"":
				continue
			found = true
			var animation := player.get_animation(key)
			var origin := player.get_node(player.root_node)
			for i in animation.get_track_count():
				var path := animation.track_get_path(i)
				if not origin.has_node(NodePath(path.get_concatenated_names())):
					push_error("%s / %s has missing target %s" % [file, key, path])
					failures += 1
		if not found or manager._detect_instance_duration(effect, fx) <= 0.0:
			push_error("Missing animation for " + file)
			failures += 1
		effect.free()
	holder.queue_free()
	await process_frame
	print("CARD VFX checked ", count, ", failures ", failures)
	quit(0 if count > 0 and failures == 0 else 1)
