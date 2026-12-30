extends SceneTree
func _initialize(): call_deferred("run")
func run():
	root.size = Vector2i(1600,720)
	var scene = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	var menu = scene.get_node("MainMenu")
	menu.auto_tutorial_for_new_players = false
	root.add_child(scene)
	current_scene = scene
	await process_frame
	var c = get_first_node_in_group("match_controller")
	await menu._start_game("tutorial")
	var t = c.tutorial_controller
	var player = t._player()
	for i in 49:
		if i in [11,40]: continue
		t._go_to(i)
		await create_timer(0.35 if i in [7,18,28,38,43,44] else 0.045).timeout
		if t._frames[i].has("focus"): assert(t.focus_a.visible, "Missing focus at frame %s" % i)
		if i in [10,39]:
			var view=t._active_local_hero_view()
			view._begin_inspect_hold(Vector2.ZERO)
			await create_timer(0.52).timeout
			var popup=root.get_node("HeroFirstAbilityPopup")
			assert(popup.visible and popup._buttons.size()==1 and not popup._panel.visible)
			popup._buttons[""].pressed.emit()
			await process_frame
			assert(popup._activate.visible == (i == 39))
			if i==10: popup.hide_popup()
			else: popup._on_activate()
			assert(t.frame_index==i+2)
		if i in [16,36,38]:
			for card in player.hand:
				if t.can_start_drag(card):
					var slot=2 if i==16 else 1
					assert(t.can_drop(card,c.game_layout.get_board_place(1,slot)))
					var target = c.game_layout.get_board_place(1,slot)
					c._start_card_drag(c.card_views[card.instance_id],Vector2.ZERO)
					await c._finish_card_drag(c.camera_3d.unproject_position(target.card_anchor.global_position))
					break
			assert(t.frame_index==i+1)
		if i==26:
			scene.find_child("SpecialButton",true,false)._press_special()
			assert(t.frame_index==27)
	t.active = false
	player.meta_skills.assign(["naaz_sleep","seven_khans"])
	c.hero_power_control._toggle_skills()
	var inspect = root.get_node("HeroFirstAbilityPopup")
	assert(inspect._buttons.size()==3)
	inspect._buttons["seven_khans"].pressed.emit()
	assert(not inspect._activate.visible)
	inspect.hide_popup()
	var foe = t._bot().hero
	inspect.show_hero(foe,c.card_views[foe.instance_id])
	assert(inspect.visible)
	inspect._buttons[""].pressed.emit()
	assert(not inspect._activate.visible)
	inspect.hide_popup()
	print("PASS tutorial, hero skills and opponent inspection")
	quit()
