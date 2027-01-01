extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	var menu = scene.get_node("MainMenu")
	menu.auto_tutorial_for_new_players = false
	root.add_child(scene)
	current_scene = scene
	await process_frame
	var c = get_first_node_in_group("match_controller")
	await menu._start_game("tutorial")
	await process_frame
	var button = c._active_bull()
	assert(button != null)
	var player = c.state.get_player(c.local_player_id)
	var card = player.hand[0]
	var view = c.card_views[card.instance_id]
	view.show()
	view.set_face_up(true)
	view.stop_deal()
	var old = view.card_art.transform
	view.spin_hand(true,0)
	assert(view.card_art.transform != old)
	view.stop_deal()
	assert(view.card_art.transform == old)
	var place = c.game_layout.get_board_place(c.local_player_id,0)
	place.show_drop_highlight(place.card_anchor.global_transform,CardPlace3D.HighlightKind.VALID_COVER)
	assert(place.slot_mesh.visible)
	place.hide_drop_highlight()
	c._land(view)
	c._show_shield(view,2,true)
	assert(view.shield_badge.visible and view.shield_count_label.text == "۲")
	c._show_shield(view,0,true)
	assert(not view.shield_badge.visible)
	player.score = 999
	player.energy_points = 10
	c._result(card,BattleAct.Outcome.WIN,10)
	assert(button._flights.size()==1)
	await create_timer(0.15).timeout
	assert(button._shown==0)
	await create_timer(0.85).timeout
	assert(is_equal_approx(button._shown,10.0/60.0))
	player.energy_points = 60
	await create_timer(0.8).timeout
	assert(button.active_visual.visible)
	player.energy_points = 0
	await create_timer(0.1).timeout
	assert(not button.active_visual.visible and button._shown == 0)
	print("PASS spin cancel, slot, shields, energy flight, ready and reset")
	await check_hero_clash(c)
	await check_hud(c)
	root.get_node("DuelFX").clear_transients()
	root.get_node("MusicManager").music_player.stop()
	# The audio mixer runs on wall time even with --fixed-fps.
	OS.delay_msec(100)
	await process_frame
	quit()

func check_hero_clash(c) -> void:
	var e: MatchEngine = c.engine
	var r := e.place_hero(1,preload("res://data/heroes/rostam_hero.tres"),SlotID.Type.FRONT_LEFT)
	var t := e.place_hero(2,preload("res://data/heroes/tahmineh_hero.tres"),SlotID.Type.FRONT_LEFT)
	r.hero_revealed = true
	t.hero_revealed = true
	e.state.player_one.current_mana = 8
	e.state.player_two.current_mana = 8
	r.set_gesture_override(CardGesture.Type.SCISSORS)
	assert(e.activate_hero_active(1) and e.activate_hero_active(2))
	await c._sync_visual_state()
	var hp := t.hero_health
	e.state.player_one.is_ready = true
	e.state.player_two.is_ready = true
	var seq := e.begin_combat()
	var found := false
	for act in seq.acts:
		if act.attacker == r and act.defender == t:
			found = true
			assert(act.attacker_landed_hits == 2)
			await c._animate_player_clash(act)
			assert(act.contacts == 2)
			assert(t.shield_count == 0 and t.hero_health == hp-1)
			assert(c.card_views[t.instance_id].hero_hp_label.text == load("res://ui/menu/menu_skin.gd").digits(hp-1))
			c._apply_battle_act_network_safe(act)
			assert(t.hero_health == hp-1)
	assert(found)
	print("PASS cinematic two-contact Fury and HP label")

func check_hud(c) -> void:
	c.tutorial_controller.active = false
	c.tutorial_controller.hide()
	c.tutorial_controller._input_shield.hide()
	c.hero_power_control.set_process(true)
	var foe = c.state.get_player(3-c.local_player_id)
	var energy = c.hero_energy_control
	foe.energy_points = 19
	await process_frame
	await process_frame
	assert(energy.visible and energy.opponent_bars[0].value == 15)
	assert(energy.opponent_bars[1].value == 4 and energy.opponent_bars[2].value == 0)
	foe.energy_points = 60
	await process_frame
	await process_frame
	assert(energy._emblem.texture == energy.READY)
	assert(c.hero_power_control.visible and c.hero_power_control._title.text == "خشم")
	assert(not c.hero_power_control.active_button.get_global_rect().intersects(c.hero_power_control.skills_button.get_global_rect()))
	c.hud._on_menu_button_pressed()
	await process_frame
	assert(c.hud.exit_confirmation.is_visible_in_tree() and c.inspection_open())
	assert(c.hud.exit_confirmation.get_global_rect().size == root.get_visible_rect().size)
	assert(c.hud.exit_yes_button.text == "خروج به منو")
	c.hud.exit_no_button.pressed.emit()
	assert(not c.inspection_open())
	print("PASS enemy energy, ability, skills and modal exit")
	# A separate board view is not repositioned by HandScreenLayout.
	var view = c.card_scene.instantiate()
	c.runtime_cards.add_child(view)
	view.setup(c.state.get_player(c.local_player_id).hand[0],c.game_layout.get_board_place(c.local_player_id,0).card_anchor.global_transform,false,true)
	var snapshot = await c._ability_showcase_enter(view)
	assert(snapshot.acquired and view.global_transform.is_equal_approx(c._ability_showcase_destination()))
	var shade = snapshot.shade
	assert(shade and shade.is_visible_in_tree() and shade.modulate.a > .99)
	var ramp = shade.texture.gradient
	assert(ramp.sample(.45).a == 0 and ramp.sample(.95).a > .55)
	assert(-shade.position.z > -shade.get_parent().to_local(view.global_position).z)
	await c._ability_showcase_exit(view,snapshot)
	await process_frame
	assert(not is_instance_valid(shade))
	view.queue_free()
	print("PASS showcase shade placement and cleanup")
