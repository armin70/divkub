extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var store = root.get_node("Season")
	store.path = "user://season-test-%d.json" % Time.get_ticks_usec()
	store.restore()
	var gold = root.get_node("RPSMeta").get_gold()
	assert(store.cards.size() > 40 and store.starter.size() > 0)
	for id in ["paper","rock","scissors"]:
		assert(store.cards["tactical_bomb_"+id].front_texture.resource_path.ends_with("bomb_"+id+".png"))
	for pack in store.PACKS:
		var odds = store.odds(pack)
		var sum := 0.0
		for id in odds: sum += odds[id]
		assert(is_equal_approx(sum,1.0))
		assert(odds.normal_rock > odds.tactical_bomb_rock)
	assert(not store.purchase("none"))
	var all_cards = store.cards
	store.cards = {"normal_rock":all_cards.normal_rock}
	assert(store.purchase("bronze"))
	store.cards = all_cards
	store.restore()
	assert(store.data.credits == 840 and store.data.pending.drops.size()==3)
	assert(store.data.copies.normal_rock == 3 and not store.purchase("royal"))
	assert(store.finish_opening())
	assert(store.complete_match("one",true,false)==100)
	assert(store.complete_match("one",true,false)==0)
	assert(store.claim(1,0) and not store.claim(1,0))
	assert(not store.claim(1,1) and not store.claim(2,0))
	assert(store.unlock_plus() and not store.unlock_plus() and store.claim(1,1))
	assert(store.complete_match("two",false,true)==60)
	assert(store.complete_match("three",false,false)==40)
	assert(store.claim(2,0))
	store.restore()
	assert(store.data.plus and store.data.credits==520 and store.data.packs.bronze==1)
	assert(store.purchase("bronze") and store.data.credits==520)
	assert(store.finish_opening())
	for i in 10: store.complete_match("extra"+str(i),true,false)
	assert(store.level()==10 and store.data.xp==1000)
	assert(store.claim(10,1) and store.data.packs.royal == 1)
	assert(store.set_board(0,"ground3_Snow") and not store.set_board(1,"unknown"))
	store.restore()
	assert(store.data.boards[0]=="ground3_Snow")
	assert(root.get_node("RPSMeta").get_gold()==gold)
	print("PASS pool, odds, repeated draws, persistence, pass, rewards and terrain ",store.cards.size())
	var menu = load("res://ui/menu/main_menu.tscn").instantiate()
	menu.auto_tutorial_for_new_players = false
	root.add_child(menu)
	await process_frame
	menu.select_page("shop")
	var view = menu.season_view
	view._gallery("royal")
	await process_frame
	view.dismiss()
	view._buy("royal")
	await process_frame
	view.overlay.get_node("Seal").pressed.emit()
	await create_timer(1.6,true).timeout
	assert(view._cards.size()==3 and not view._dealing)
	view._cards[1].pressed.emit()
	await create_timer(.6,true).timeout
	assert(view._opened==1)
	view._action.pressed.emit()
	await create_timer(1.2,true).timeout
	assert(view._opened==3)
	view._action.pressed.emit()
	await process_frame
	assert(store.data.pending.is_empty())
	menu.select_page("rewards")
	assert(menu.season_view.pass_page==1)
	menu.season_view._page(0)
	assert(menu.season_view.find_child("Claim_1_0",true,false).disabled)
	print("PASS pack rip, single flip, reveal all, closing and pass page")
	DirAccess.remove_absolute(store.path)
	root.get_node("DuelFX").clear_transients()
	root.get_node("MusicManager").music_player.stop()
	OS.delay_msec(160)
	await process_frame
	quit()
