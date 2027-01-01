extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var fx = root.get_node("DuelFX")
	var original := [fx.exaggerated, fx.sound_enabled]
	var clean := not FileAccess.file_exists(fx.CONFIG)
	if clean:
		assert(not fx.exaggerated and fx.sound_enabled)
	var menu = load("res://ui/menu/main_menu.tscn").instantiate()
	menu.auto_tutorial_for_new_players = false
	root.add_child(menu)
	await process_frame
	menu._settings()
	await process_frame
	var intense: Button = menu.notice.find_child("Exaggerated", true, false)
	var preview: Button = menu.notice.find_child("Preview", true, false)
	var sfx: Button = menu.notice.find_child("Sound", true, false)
	var music = root.get_node("MusicManager")
	var paused_music: bool = music.is_music_paused()
	intense.button_pressed = false
	assert(preview.disabled)
	sfx.button_pressed = true
	fx.play("clash",Vector2(500,500))
	assert(fx._bursts.get_child_count() == 0)
	assert(fx._voices.any(func(v): return v.playing))
	intense.button_pressed = true
	assert(not preview.disabled)
	for event in ["tap","inspect","close","deal","discard","pick","slot","replace","land","hit","mana","empty","win","tie","lose","flight","charge","turn","damage"]:
		fx.play(event,Vector2(500,500))
	assert(fx._bursts.get_child_count() == 0)
	for event in ["shield","break","ready","rare"]:
		fx.play(event,Vector2(500,500))
	assert(fx._bursts.get_child_count() == fx.MAX_ACCENTS)
	for accent in fx._bursts.get_children():
		assert(not accent.special and accent.power < 0.5 and accent.life < 0.5)
	for expected in ["fury","ward","venom","clash","strike","bomb"]:
		preview.pressed.emit()
		var burst = fx._bursts.get_child(-1)
		assert(burst.kind == expected and burst.special and burst.power > 1)
		assert(fx._bursts.get_child_count() <= fx.MAX_BURSTS)
		await process_frame
	sfx.button_pressed = false
	assert(fx.exaggerated and not fx.sound_enabled)
	assert(music.is_music_paused() == paused_music)
	assert(AudioServer.is_bus_mute(AudioServer.get_bus_index(fx.BUS)))
	var cfg := ConfigFile.new()
	assert(cfg.load(fx.CONFIG) == OK)
	assert(cfg.get_value("effects","exaggerated") and not cfg.get_value("effects","sound"))
	await process_frame
	fx.play("venom",Vector2(500,500))
	assert(fx._bursts.get_child(-1).kind == "venom")
	assert(not fx._voices.any(func(v): return v.playing))
	sfx.button_pressed = true
	assert(not AudioServer.is_bus_mute(AudioServer.get_bus_index(fx.BUS)))
	for key in ChampionSkillCatalog.NAMES_FA:
		assert(fx.SKILL_CUES.has(key) and fx.BANK.has_meta(fx.SKILL_CUES[key][0]))
	var ids: Array = fx.BANK.get_meta_list()
	for id in ids:
		var clip := fx.BANK.get_meta(id) as AudioStreamWAV
		assert(clip and clip.get_length() > .04 and clip.mix_rate == 24000)
		fx.play(id,Vector2(720,460))
		await process_frame
		assert(fx._bursts.get_child_count() <= fx.MAX_BURSTS)
	await create_timer(1.7).timeout
	assert(fx._bursts.get_child_count() == 0)
	fx.configure(original[0],original[1])
	if clean: DirAccess.remove_absolute(ProjectSettings.globalize_path(fx.CONFIG))
	music.music_player.stop()
	# The audio mixer runs on wall time even with --fixed-fps.
	OS.delay_msec(100)
	await process_frame
	print("PASS special-only bursts, light accents, settings, independent audio, persistence, burst cap and cleanup, ", ids.size(), " sounds")
	quit()
