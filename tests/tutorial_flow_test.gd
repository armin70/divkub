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
	assert(t._frames.size() == 49)
	for i in 49:
		if i in [11,40]: continue
		assert(t.frame_index == i)
		await create_timer(0.35 if i in [7,18,28,38,43,44] else 0.045).timeout
		if t._frames[i].has("focus"): assert(t.focus_a.visible, "Missing focus at frame %s" % i)
		if t._frames[i].get("pointer",false):
			assert(t.hand_icon.visible and t.hand_icon.size.x <= 94)
			var tip = t.hand_icon.position + t.hand_icon.size * Vector2(0.037 if t.hand_icon.flip_h else 0.963, 0.966 if t.hand_icon.flip_v else 0.034)
			assert(t.focus_a.get_rect().grow(2).has_point(tip), "Pointer missed frame %s" % i)
		assert(t.second_hand.visible == (i in [6,22,23]))
		if i in [2,28]:
			var ids = ["normal_paper","normal_rock","normal_scissors"] if i == 2 else ["collector_paper","disabler_rock","buffer_scissors"]
			assert(t.preview_cards.visible and t.preview_cards.get_child_count()==3)
			for k in 3:
				var def = load("res://data/cards/%s.tres" % ids[k])
				assert(t.preview_cards.get_child(k).texture == def.front_texture)
				assert(player.hand[k if i==2 else k+2].definition == def)
		if i == 17: assert(player.board.get_card(1).definition.card_id == &"normal_scissors")
		if i == 33: assert(player.hero.current_slot == 0 and player.current_mana == 2)
		if i == 44: assert(player.board.get_card(0).definition.card_id == &"normal_paper")
		if i == 47:
			assert(player.board.get_card(0).definition.card_id == &"normal_scissors")
			assert(player.board.get_card(2).definition.card_id == &"normal_rock")
			assert(player.hero.current_slot == 3)
		if i in t.ACTIONS:
			t._on_bubble_pressed()
			assert(t.frame_index == i and not t.bubble_click.visible)
		if i in [10,39]:
			var view=t._active_local_hero_view()
			view._begin_inspect_hold(Vector2.ZERO)
			await create_timer(0.52).timeout
			var popup=root.get_node("HeroFirstAbilityPopup")
			assert(popup.visible and popup._buttons.size()==1 and not popup._panel.visible)
			assert(t.skill_hand.visible)
			popup._buttons[""].pressed.emit()
			await process_frame
			assert(popup._activate.visible == (i == 39))
			if i==10: popup.hide_popup()
			else: popup._on_activate()
			assert(t.frame_index==i+2)
		if i == 29:
			c._on_card_inspect_requested(c.card_views[player.hand[2].instance_id])
			assert(c.card_detail_overlay.visible and t.frame_index==29)
			c.card_detail_overlay.hide_overlay()
			assert(t.frame_index==30)
		if i in [41,42]:
			assert(t._casting)
			await create_timer(0.2).timeout
			var layer = c.get_node("CombatFlourish")
			assert(layer.layer > t.layer and layer.get_child(0).kind == i-41)
			assert(is_instance_valid(layer.get_child(0).follow))
			if i==42: assert(t._bot().hero.shield_count > 0)
			await create_timer(1.1).timeout
		if i in [16,32,36,38,44]:
			for card in player.hand + player.board.get_occupied_cards():
				if t.can_start_drag(card):
					var slot=1 if i==16 else 0
					assert(t.can_drop(card,c.game_layout.get_board_place(1,slot)))
					var target = c.game_layout.get_board_place(1,slot)
					c._start_card_drag(c.card_views[card.instance_id],Vector2.ZERO)
					await c._finish_card_drag(c.camera_3d.unproject_position(target.card_anchor.global_position))
					break
			assert(t.frame_index==i+1)
		if i==26:
			var hp = t._bot().hero.hero_health
			scene.find_child("SpecialButton",true,false)._press_special()
			assert(t.frame_index==26 and not t.visible and c.has_node("BullStrike"))
			assert(player.energy_points == 0 and t._bot().hero.hero_health == hp-1)
			await create_timer(1.6).timeout
			assert(t.frame_index==27 and t.visible)
			assert(c.card_views[t._bot().hero.instance_id].hero_hp_label.text == str(hp-1))
		if i < 48 and t.frame_index == i:
			var turn = c.state.turn_number
			t.bubble_click.pressed.emit()
			if i in [23,37,42]:
				var clash = c._find_existing_main_clash_node()
				var seen = false
				while t._casting:
					if clash and clash.visible: seen = true
					await process_frame
				assert(c.state.turn_number == turn+1 and t.visible)
				if i != 37: assert(seen, "Missing hero clash")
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
