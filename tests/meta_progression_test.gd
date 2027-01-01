extends SceneTree

const TestMeta = preload("res://tests/meta_progression_test_double.gd")

func _initialize() -> void:
	var meta: RPSMetaProgression = TestMeta.new()
	meta._profile = meta._new_profile()
	assert(meta.get_energy() == 20)
	assert(meta.get_gold() == 0)
	assert(meta.can_enter_pvp())
	assert(not meta.record_online_result("forged", true, "rostam")["awarded"])

	assert(meta.reserve_energy_for_online_match("game-1"))
	assert(meta.get_energy() == 15)
	assert(meta.reserve_energy_for_online_match("game-1"))
	assert(meta.get_energy() == 15)  # reconnect must not debit twice
	var win: Dictionary = meta.record_online_result("game-1", true, "rostam")
	assert(win["awarded"])
	assert(meta.get_gold() == 30)
	assert(meta.get_champion_total_xp("rostam") == 30)
	assert(meta.get_champion_total_xp("tahmineh") == 0)
	assert(not meta.record_online_result("game-1", true, "rostam")["awarded"])
	assert(meta.get_gold() == 30)  # duplicate result cannot reward twice

	assert(meta.reserve_energy_for_online_match("game-2"))
	assert(meta.record_online_result("game-2", false, "tahmineh")["awarded"])
	assert(meta.get_gold() == 40)
	assert(meta.get_champion_total_xp("tahmineh") == 10)

	assert(meta.reserve_energy_for_online_match("game-3"))
	assert(meta.record_online_result("game-3", true, "")["champion_xp"] == 0)
	assert(meta.get_gold() == 70)
	assert(meta.refill_energy_with_gold())
	assert(meta.get_energy() == 10)
	assert(meta.get_gold() == 10)

	meta._profile["energy"] = 0
	meta._profile["energy_epoch"] = int(Time.get_unix_time_from_system()) - 2 * meta.ENERGY_REGEN_SECONDS
	assert(meta.get_energy() == 2)
	meta._profile["champion_xp"]["afrasiab"] = 100000
	assert(int(meta.get_champion_progress("afrasiab")["level"]) == 20)
	assert(int(meta.get_champion_progress("afrasiab")["required_xp"]) == 0)

	print("META PROGRESSION TESTS PASSED")
	meta.free()
	await process_frame
	root.get_node("DuelFX").clear_transients()
	root.get_node("MusicManager").music_player.stop()
	OS.delay_msec(150)
	await process_frame
	quit()
