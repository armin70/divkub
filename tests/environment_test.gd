extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var meta = root.get_node("RPSMeta")
	var session = root.get_node("OnlineSession")
	var preview := OS.get_environment("DIVKUB_RELEASE_PREVIEW") == "1"
	assert(meta.is_test_mode() != preview)
	assert(meta.is_debug_panel_enabled() != preview)
	assert(meta.are_offline_test_rewards_enabled() != preview)
	assert(meta._save_path().contains("TEST") != preview)
	assert(session._config_path().contains("_test") != preview)
	if preview:
		assert(not meta.debug_set_champion_level("rostam", 20))
		assert(session._api_url("/health") == "https://game.lingonikacademy.ir/health")
	assert(session._api_url("/health") == "https://game.lingonikacademy.ir/health")
	assert(session.server_protocol == 6)
	var presets := ConfigFile.new()
	assert(presets.load("res://export_presets.cfg") == OK)
	assert(not presets.has_section("preset.2"))
	for section in ["preset.0", "preset.1"]:
		assert(presets.get_value(section, "exclude_filter").contains("game/playground/*"))
	var rules = JSON.parse_string(FileAccess.get_file_as_string("res://server/rules.json"))
	for level in range(1,21):
		assert(ChampionSkillCatalog.capacity(level) == int(rules.capacity[level]))
	for hero in meta.HERO_KEYS:
		var skills := ChampionSkillCatalog.get_skills(hero)
		assert(skills.size() == rules.skills[hero].size())
		for skill in skills:
			var row = rules.skills[hero][skill.id]
			assert(skill.level == int(row[0]) and skill.notch == int(row[1]) and skill.active == row[2])
	var settings = load("res://data/deck_builder/default_deck_builder_settings.tres")
	for card in settings.available_cards:
		assert(settings.get_copy_limit(card) == int(rules.cards[card.resource_path]))
	print("ENVIRONMENT AND RULES PASS release_preview=", preview)
	await process_frame
	root.get_node("DuelFX").clear_transients()
	root.get_node("MusicManager").music_player.stop()
	OS.delay_msec(150)
	await process_frame
	quit()
