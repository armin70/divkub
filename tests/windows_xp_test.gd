extends SceneTree

class Practice extends RPSMetaProgression:
	func windows_practice() -> bool: return true
	func is_test_mode() -> bool: return false
	func _save_path() -> String: return "user://windows_xp_test.json"

func _initialize():
	call_deferred("run")

func run():
	var m := Practice.new()
	m._profile = m._new_profile()
	assert(m.record_offline_test_result(true,"rostam").champion_xp == 30)
	assert(m.record_offline_test_result(false,"rostam").champion_xp == 10)
	assert(not m.record_offline_test_result(false,"rostam",true).awarded)
	m._load()
	assert(m.get_champion_total_xp("rostam")==40)
	assert(m.get_champion_total_xp("tahmineh")==0)
	assert(m.debug_adjust_champion_xp("rostam",100))
	m.sync_online_account({"energy":20,"energy_epoch":0,"gold":0,"wins":0,"losses":0,"champion_xp":{"rostam":20}})
	assert(m.get_champion_total_xp("rostam")==160)
	assert(m.debug_set_champion_level("rostam",20))
	assert(m.get_champion_progress("rostam").level == 20 and m._account_xp("rostam")==20)
	assert(not m.debug_reset_test_profile())
	m.free()
	if root.get_node("RPSMeta").is_debug_panel_enabled():
		var view = load("res://ui/menu/meta_progression_view.gd").new()
		root.add_child(view)
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_F9
		root.push_input(key)
		assert(not root.has_node("MetaDebugPanel"))
		var plus = view.get_node("GoldPlus")
		for down in [true,false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = plus.get_global_rect().get_center()
			root.push_input(click,true)
		var panel = root.get_node("MetaDebugPanel/XPControls")
		assert(panel.is_visible_in_tree() and panel.can_process())
		var found := false
		for button in panel.get_children():
			if button is Button and button.text == "+100 XP":
				found = button.get_global_rect().intersects(root.get_visible_rect())
		assert(found)
		key.keycode = KEY_ESCAPE
		root.push_input(key)
		await process_frame
		await process_frame
		assert(not root.has_node("MetaDebugPanel"))
	print("WINDOWS XP PASS")
	await process_frame
	root.get_node("DuelFX").clear_transients()
	root.get_node("MusicManager").music_player.stop()
	OS.delay_msec(150)
	await process_frame
	quit()
