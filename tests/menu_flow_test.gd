extends SceneTree
var failures := 0
func check(condition: bool, message: String) -> void:
 if condition: print("PASS ",message)
 else:
  failures += 1
  push_error("FAIL "+message)
func tick() -> void:
 for i in range(4): await process_frame
func _initialize() -> void:
 call_deferred("run")
func run() -> void:
 # Skip first-launch onboarding only inside this test, including the return trip.
 node_added.connect(func(node):
  if node.name == "MainMenu" and "auto_tutorial_for_new_players" in node:
   node.auto_tutorial_for_new_players = false)
 var store = root.get_node("Season")
 store.path = "user://menu-season-%d.json" % Time.get_ticks_usec()
 store.restore()
 var scene = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
 root.add_child(scene)
 current_scene = scene
 await tick()
 var menu = scene.get_node("MainMenu")
 check(paused,"menu pauses game")
 check(menu.root_control.visible,"home visible")
 menu.select_page("collection")
 await tick()
 var deck = menu.deck_screen
 check(is_instance_valid(deck),"collection opens")
 check(deck.page == "gallery","deck gallery")
 deck.open_editor(-1)
 await tick()
 check(deck.grid_hosts.size() == 3,"three columns")
 var added := 0
 for card in deck.settings.available_cards:
  for i in range(deck.settings.get_copy_limit(card)):
   if added < deck.settings.deck_size:
    deck._change(card,1)
    added += 1
 check(deck.library.total(deck.selected_counts) == deck.settings.deck_size,"deck full")
 deck._change(deck.settings.available_cards[0],1)
 check(deck.library.total(deck.selected_counts) == deck.settings.deck_size,"overflow blocked")
 check(not deck.save_button.disabled,"complete deck can save")
 deck.name_edit.text = "آزمون ذخیره"
 deck._save()
 await tick()
 check(deck.page == "gallery","save returns gallery")
 var data = load("res://ui/menu/deck_library.gd").new(deck.settings)
 check(data.saved.size() > 0,"saved deck reloads")
 check(data.valid(data.saved[-1].counts),"saved deck valid")
 deck.open_editor(data.saved.size()-1)
 await tick()
 check(deck.name_edit.text == "آزمون ذخیره","saved title restored")
 deck._sort_cards()
 await tick()
 check(deck.grid_hosts[0].get_child_count() > 0,"sorting preserves scissors")
 deck._cancel_editor()
 await tick()
 check(deck.page == "gallery" and not is_instance_valid(deck.discard_overlay),"clean deck exits without prompt")
 deck.open_editor(data.saved.size()-1)
 deck.name_edit.text = "تغییر نام"
 deck._cancel_editor()
 await tick()
 check(is_instance_valid(deck.discard_overlay),"dirty deck prompts")
 deck.discard_overlay.find_child("KeepEditing",true,false).pressed.emit()
 await tick()
 check(deck.editing and not is_instance_valid(deck.discard_overlay),"keep editing")
 deck._cancel_editor()
 deck.discard_overlay.find_child("DiscardChanges",true,false).pressed.emit()
 await tick()
 check(deck.page == "gallery","discard returns to gallery")
 menu.select_page("home")
 await tick()
 check(not is_instance_valid(menu.deck_screen),"collection removed on home")
 menu.select_page("collection")
 await tick()
 menu._section("cards")
 await tick()
 check(menu.deck_screen.read_only,"card collection read-only")
 menu._section("boards")
 await tick()
 menu.season_view.find_child("Board2",true,false).pressed.emit()
 await tick()
 check(scene.get_node("GROUNDS/ground3_Snow_R").visible and scene.get_node("GROUNDS/ground_Desert_L").visible and not scene.get_node("GROUNDS/ground_Grass&Rocks_R").visible,"choose right board independently")
 menu.select_page("battle")
 await tick()
 check(menu.submenu.get_child_count() == 7,"battle actions available")
 menu._start_game("bot")
 await tick()
 check(not paused,"game unpaused")
 var controller = scene.get_node("MatchController3D")
 check(controller.deck_selection_active,"offline deck selection opens")
 check(is_instance_valid(controller.deck_selection_screen),"new deck selection used before match")
 controller.deck_selection_screen._choose_preset(0)
 await tick()
 check(controller.state != null,"match state created with selected deck")
 controller.state.winner_id = controller.local_player_id
 controller._finish_game()
 check(store.data.xp == 100 and "بتل‌پس" in controller.hud.score_label.text,"match victory grants pass XP")
 controller._finish_game()
 check(store.data.xp == 100,"duplicate match finish awards once")
 controller.hud._confirm_return_to_menu()
 await tick()
 await tick()
 check(current_scene != null and current_scene.has_node("MainMenu"),"return from game restores new menu")
 check(paused,"returned menu pauses game")
 check(current_scene.scene_file_path == "res://scenes/main.tscn","returns to canonical scene")
 check(current_scene.has_node("HandScreenLayout") and current_scene.has_node("MatchController3D/AbilityShowcaseAnchor"),"modern board restored")
 current_scene.get_node("MainMenu")._start_game("bot")
 await tick()
 var gallery = current_scene.get_node("MatchController3D").deck_selection_screen
 var back_button = null
 for child in gallery.root_control.get_children():
  if child is Button and child.text == "بازگشت به خانه":
   back_button = child
 check(back_button != null,"deck back button exists")
 if back_button:
  back_button.pressed.emit()
  await tick()
  await tick()
  check(current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn" and current_scene.has_node("MainMenu") and paused,"deck back opens same main menu")
 check(current_scene.get_node("GROUNDS/ground3_Snow_R").visible,"ground persists on reload")
 DirAccess.remove_absolute(store.path)
 print("FLOW FAILURES ",failures)
 paused = false
 current_scene.queue_free()
 await tick()
 root.get_node("DuelFX").clear_transients()
 root.get_node("MusicManager").music_player.stop()
 # The audio mixer runs on wall time even with --fixed-fps.
 OS.delay_msec(100)
 await process_frame
 quit(failures)
