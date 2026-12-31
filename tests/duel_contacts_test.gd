extends SceneTree

const RULES = preload("res://data/rules/default_match_rules.tres")
const ROSTAM = preload("res://data/heroes/rostam_hero.tres")
const TAHMINEH = preload("res://data/heroes/tahmineh_hero.tres")
const SLOT = SlotID.Type.FRONT_LEFT

func _initialize() -> void:
	for side in [1,2]:
		for blocks in 3:
			for cinematic in [false,true]:
				_duel(side,blocks,cinematic)
	_motherhood()
	_auto_promotion()
	_regular_card()
	print("PASS both seats, instant and cinematic Fury, shields, lock and Motherhood")
	quit()

func _match() -> MatchEngine:
	var e := MatchEngine.new()
	e.state = MatchState.new(RULES)
	e.state.phase = MatchPhase.Type.MAIN
	e.state.turn_number = 2
	for player in [e.state.player_one,e.state.player_two]:
		player.current_mana = 8
	return e

func _duel(side: int, blocks: int, cinematic: bool) -> void:
	var e := _match()
	var r := e.place_hero(side,ROSTAM,SLOT)
	var t := e.place_hero(3-side,TAHMINEH,SLOT)
	r.hero_revealed = true
	t.hero_revealed = true
	r.set_gesture_override(CardGesture.Type.SCISSORS)
	assert(e.activate_hero_active(side))
	assert(not e.activate_hero_active(side))
	if blocks > 0:
		t.turn_played = 1
		var scissors := e.card_factory.create_card(preload("res://data/cards/normal_scissors.tres"),3-side)
		scissors.zone = CardZone.Type.HAND
		assert(e.can_cover_card(3-side,scissors,SLOT))
		t.shield_count = blocks-1
		assert(e.activate_hero_active(3-side))
		assert(not e.can_cover_card(3-side,scissors,SLOT))
		assert(t.is_hero_rooted(2) and t.is_hero_type_locked(2))
		assert(not e.move_board_card(3-side,SLOT,SlotID.Type.FRONT_RIGHT))
		assert(not t.is_hero_rooted(3) and not t.is_hero_type_locked(3))
	var hp := t.hero_health
	e.state.player_one.is_ready = true
	e.state.player_two.is_ready = true
	var seq := e.begin_combat()
	assert(seq.acts.size() == 1)
	var act := seq.acts[0]
	assert(t.shield_count == blocks and act.reserved_blocks == blocks)
	assert(maxi(act.attacker_landed_hits,act.defender_landed_hits) == 2)
	if cinematic:
		e.apply_contact(act)
		assert(t.hero_health == hp-int(blocks==0) and t.shield_count == maxi(0,blocks-1))
		e.apply_contact(act)
		e.apply_contact(act)
	assert(e.apply_battle_act(act))
	assert(not e.apply_battle_act(act))
	assert(t.hero_health == hp-2+blocks and t.shield_count == 0)
	assert(r.is_hero_sleeping(3))
	assert(e.get_player_energy(side) == e.state.get_player(side).score)

func _motherhood() -> void:
	var e := _match()
	var t := e.place_hero(1,TAHMINEH,SLOT)
	t.hero_revealed = true
	e.state.player_one.meta_skills.assign(["motherhood"])
	assert(e.activate_meta_skill(1,"motherhood"))
	e.state.turn_number += 1
	t.hero_moves_this_turn = 1
	assert(e.activate_hero_active(1))
	assert(t.shield_count == 1 and not t.is_hero_rooted(3) and not t.is_hero_type_locked(3))

func _auto_promotion() -> void:
	var e := _match()
	var board := e.state.player_one.board
	var rock := e.card_factory.create_card(preload("res://data/cards/normal_rock.tres"),1)
	board.place_card(SLOT,rock)
	var hero := e.place_hero(1,TAHMINEH,SlotID.Type.BACK_LEFT)
	hero.hero_revealed = true
	assert(e.activate_hero_active(1))
	board.remove_card(SLOT)
	e._normalize_all_player_front_rows()
	assert(hero.current_slot == SlotID.Type.BACK_LEFT)
	e.state.turn_number += 1
	e._normalize_all_player_front_rows()
	assert(hero.current_slot == SLOT)
	print("PASS Tahmineh holds back slot until Shield Lock expires")

func _regular_card() -> void:
	for protected in [false,true]:
		var e := _match()
		var rock := e.card_factory.create_card(preload("res://data/cards/normal_rock.tres"),1)
		var scissors := e.card_factory.create_card(preload("res://data/cards/normal_scissors.tres"),2)
		e.state.player_one.board.place_card(SLOT,rock)
		e.state.player_two.board.place_card(SLOT,scissors)
		scissors.shield_count = int(protected)
		e.state.player_one.is_ready = true
		e.state.player_two.is_ready = true
		var act := e.begin_combat().acts[0]
		assert(scissors.shield_count == int(protected))
		assert(e.apply_battle_act(act))
		assert(scissors.shield_count == 0)
		assert(e.get_player_energy(1) == (1 if protected else 3))
		assert(e.get_player_energy(2) == (1 if protected else 0))
	print("PASS regular card shield and win/draw/loss energy")
