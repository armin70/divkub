extends SceneTree
func _initialize(): call_deferred("run")

func mouse_at(point: Vector2, down: bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = point
	root.push_input(event, true)

func touch(point: Vector2, down: bool):
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = down
	root.push_input(event, true)

func click(point: Vector2):
	mouse_at(point, true)
	mouse_at(point, false)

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
		click(Vector2(5,5))
		if i == 0:
			click(t.dialogue.get_rect().get_center())
			click(c.hud.menu_button.get_global_rect().get_center())
			assert(not c.hud.exit_confirmation.visible)
			click(scene.get_node("HandScreenLayout")._my_hand_rect.get_center())
			assert(not scene.get_node("HandScreenLayout")._opened)
		assert(t.frame_index == i and c.dragged_card == null)
		assert(t.hero_card_large.visible == (i in range(7,14)))
		if t.hero_card_large.visible:
			assert(t.dim.color.a >= 0.8 and not t.hero_card_large.get_rect().intersects(t.dialogue.get_rect()))
		if i in [15,17,30]:
			assert(c._get_mana_pool().remaining.text == load("res://ui/menu/menu_skin.gd").digits(player.current_mana))
		if t._frames[i].has("focus"): assert(t.focus_a.visible, "Missing focus at frame %s" % i)
		var tip := Vector2.ZERO
		if t._frames[i].get("pointer",false):
			assert(t.hand_icon.visible and t.hand_icon.size.x <= 94)
			tip = t.hand_icon.position + t.hand_icon.size * Vector2(0.037 if t.hand_icon.flip_h else 0.963, 0.966 if t.hand_icon.flip_v else 0.034)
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
			var point = tip
			mouse_at(point, true)
			await create_timer(0.52).timeout
			var popup=root.get_node("HeroFirstAbilityPopup")
			assert(popup.visible and popup._buttons.size()==1 and not popup._panel.visible)
			mouse_at(point, false)
			click(Vector2(8, 8))
			assert(popup.visible and t.skill_hand.visible)
			click(popup._buttons[""].get_global_rect().get_center())
			await process_frame
			assert(popup._activate.visible == (i == 39))
			assert(popup._panel.visible)
			click((popup._close if i == 10 else popup._activate).get_global_rect().get_center())
			assert(t.frame_index==i+2)
		if i == 29:
			c._on_card_inspect_requested(c.card_views[player.hand[0].instance_id])
			assert(not c.inspection_open())
			var point = tip
			touch(point, true)
			await create_timer(0.7).timeout
			touch(point, false)
			assert(c.card_detail_overlay.visible and t.frame_index==29)
			assert(not t.overlay.visible and c.blocks_background_input())
			click(c.card_detail_overlay._card_image.get_global_rect().get_center())
			assert(c.inspection_open() and c.dragged_card == null)
			click(c.card_detail_overlay._close.get_global_rect().get_center())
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
					if i == 16:
						var wrong = c.game_layout.get_board_place(1,0)
						mouse_at(tip, true)
						var invalid := InputEventMouseMotion.new()
						invalid.position = c.camera_3d.unproject_position(wrong.card_anchor.global_position)
						root.push_input(invalid, true)
						mouse_at(invalid.position, false)
						assert(t.frame_index == i and c.dragged_card == null and player.current_mana == 2)
					mouse_at(tip, true)
					assert(c.dragged_card == c.card_views[card.instance_id], "Drag start %d" % i)
					var move := InputEventMouseMotion.new()
					move.position = c.camera_3d.unproject_position(target.card_anchor.global_position)
					root.push_input(move, true)
					mouse_at(move.position, false)
					for tick in 120:
						if t.frame_index != i: break
						await process_frame
					break
			assert(t.frame_index==i+1)
		if i==26:
			var hp = t._bot().hero.hero_health
			click(tip)
			assert(t.frame_index==26 and not t.visible and c.has_node("BullStrike"))
			assert(player.energy_points == 0 and t._bot().hero.hero_health == hp-1)
			await create_timer(1.6).timeout
			assert(t.frame_index==27 and t.visible)
			assert(c.card_views[t._bot().hero.instance_id].hero_hp_label.text == load("res://ui/menu/menu_skin.gd").digits(hp-1))
		if i < 48 and t.frame_index == i:
			var turn = c.state.turn_number
			assert(t.bubble_click.is_visible_in_tree() and t.bubble_click.text == "بعدی")
			click(t.bubble_click.get_global_rect().get_center())
			assert(t._casting or t.frame_index == i+1, "Next at %d" % i)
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
	t.hide()
	t._input_shield.hide()
	var hand = scene.get_node("HandScreenLayout")
	click(hand._my_hand_rect.get_center())
	await create_timer(0.4).timeout
	assert(hand._opened)
	var selected = c.card_views[player.hand[0].instance_id]
	c._toggle_keep_card(selected)
	assert(selected.keep_selected)
	c._on_card_inspect_requested(selected)
	assert(c.inspection_open())
	click(Vector2(8, 8))
	assert(hand._opened and not c.inspection_open())
	click(Vector2(8, 8))
	await create_timer(0.4).timeout
	assert(not hand._opened and not selected.keep_selected)
	assert(c.kept_hand_card_ids.has(selected.card_instance.instance_id))
	click(hand._my_hand_rect.get_center())
	await create_timer(0.4).timeout
	assert(hand._opened and selected.keep_selected)
	c._toggle_keep_card(selected)
	assert(not selected.keep_selected and c.kept_hand_card_ids.is_empty())
	print("PASS tutorial, hero skills, opponent inspection and hand collapse")
	root.get_node("DuelFX").clear_transients()
	for audio in root.find_children("*", "AudioStreamPlayer", true, false):
		audio.stop()
	await create_timer(0.25).timeout
	# The audio mixer uses wall time with --fixed-fps.
	OS.delay_msec(150)
	await process_frame
	quit()
