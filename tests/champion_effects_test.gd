extends SceneTree

# For each skill, start below unlock level, equip in a test profile and resolve
# a match event. Never use the real user:// account or give the bot a loadout.
const Profile = preload("res://tests/meta_progression_test_double.gd")
const Catalog = preload("res://meta/champion_skill_catalog.gd")
const Rules = preload("res://data/rules/default_match_rules.tres")
var Ally = load("res://data/cards/normal_rock.tres")
var Poison = load("res://data/cards/afrasiab_poison.tres")
var passed := 0

func _initialize() -> void:
	for key in ["rostam", "tahmineh", "afrasiab"]:
		for skill in Catalog.get_skills(key):
			_exercise(key, skill)
	print("CHAMPION EFFECTS PASSED ", passed, "/18")
	quit(0 if passed == 18 else 1)

func _exercise(key: String, skill: Dictionary) -> void:
	var id := String(skill.id)
	var profile := Profile.new()
	profile._profile = profile._new_profile()
	profile._profile.champion_xp[key] = profile.total_xp_for_champion_level(skill.level - 1)
	assert(not profile.set_champion_skill_equipped(key, id, true), id)
	profile._profile.champion_xp[key] = profile.total_xp_for_champion_level(20)
	assert(profile.set_champion_skill_equipped(key, id, true), id)
	var e := MatchEngine.new()
	e.state = MatchState.new(Rules)
	e.state.turn_number = 1
	e.state.phase = MatchPhase.Type.MAIN
	var p := e.state.player_one
	var q := e.state.player_two
	var h := e.place_hero(1, load("res://data/heroes/%s_hero.tres" % key), SlotID.Type.FRONT_LEFT)
	var foe := e.place_hero(2, load("res://data/heroes/tahmineh_hero.tres"), SlotID.Type.FRONT_LEFT)
	h.hero_revealed = true
	foe.hero_revealed = true
	var ally := e.card_factory.create_card(Ally, 1)
	p.board.place_card(SlotID.Type.BACK_LEFT, ally)
	e.configure_champion_skills(1, key, profile.get_champion_loadout(key))
	profile.free()
	assert(p.meta_skills == [id] and q.meta_skills.is_empty(), id)
	h.shield_count = 1
	if id == "trickster":
		q.board.remove_card(foe.current_slot)
		q.board.place_card(SlotID.Type.FRONT_LEFT, e.card_factory.create_card(Ally, 2))
	for i in 2:
		q.draw_pile.append(e.card_factory.create_card(Poison, 2))
	var feedback := []
	e.meta_skill_triggered.connect(func(_player, _skill, detail): feedback.append(detail))
	var original_health := h.hero_health
	p.current_mana = 0
	assert(not e.can_activate_meta_skill(1, id), id)
	p.current_mana = 8
	if skill.active:
		assert(e.activate_meta_skill(1, id), id)
		assert(p.current_mana == 8 - Catalog.ACTIVE_MANA_COST and not e.activate_meta_skill(1, id), id)
	else:
		assert(not e.activate_meta_skill(1, id), id)
	match id:
		"seven_khans", "switching_queen":
			for gesture in [CardGesture.Type.ROCK, CardGesture.Type.PAPER, CardGesture.Type.SCISSORS]:
				h.set_gesture_override(gesture)
				e._meta_on_hero_type_changed(1, h)
			assert(p.score == 5 if id == "seven_khans" else ally.shield_count == 1, id)
		"naaz_sleep":
			assert(h.is_hero_sleeping(1) and not e.can_activate_hero_active(1))
			e.state.turn_number += 1
			assert(e.activate_hero_active(1) and not h.is_hero_sleeping(3))
		"rakhsh_passive", "rakhsh_active":
			e._meta_rescue_rostam(1)
			assert(h.current_slot == SlotID.Type.BACK_LEFT and ally.current_slot == SlotID.Type.FRONT_LEFT, id)
			p.board.move_card(h.current_slot, ally.current_slot)
			e._meta_rescue_rostam(1)
			assert(h.current_slot == SlotID.Type.FRONT_LEFT, id)
		"motherhood":
			assert(h.is_hero_rooted(1))
			e.state.turn_number += 1
			assert(e.activate_hero_active(1) and not h.is_hero_rooted(2))
		"motherhood_plus":
			assert(h.is_hero_rooted(1) and ally.shield_count == 1)
		"guardian_angel":
			assert(h.shield_count == 0 and ally.shield_count == 1)
		"hunger":
			assert(h.hero_health == original_health - 1 and e._meta_count_poison(p.hand) == 3)
		"devils_bargain":
			assert(p.score == 10 and q.draw_pile.size() == 1)
		"thirst_war":
			assert(p.score == 10 and q.draw_pile.is_empty())
		"eye_toran":
			assert(feedback.size() == 1 and "PAPER" in feedback[0])
		"trickster":
			assert(q.board.is_slot_empty(SlotID.Type.FRONT_LEFT) and q.draw_pile.size() == 3)
			assert(q.draw_pile.any(func(card): return card.definition == Ally and card.get_mana_cost() >= 10))
		_:
			var act := BattleAct.new()
			act.type = BattleAct.Type.PLAYER_VS_PLAYER
			act.attacker = h
			act.defender = foe
			act.attacker_owner_id = 1
			act.defender_owner_id = 2
			act.attacker_slot_id = h.current_slot
			act.defender_slot_id = foe.current_slot
			act.attacker_outcome = BattleAct.Outcome.LOSS
			h.hero_health = 1
			h.hero_sleep_turn = 1
			h.hero_root_turn = 1
			if id == "vakandan_stone":
				act.attacker_shield_blocked = true
				act.attacker_outcome = BattleAct.Outcome.TIE
			if id == "poison_dagger":
				act.attacker_outcome = BattleAct.Outcome.WIN
				act.attacker_unshielded_hero_hits = 1
			e.state.phase = MatchPhase.Type.BATTLE
			assert(e.apply_battle_act(act))
			if id == "poison_dagger":
				assert(q.pending_hero_rewards.size() == 3 and foe.hero_health == foe.hero_max_health)
			else:
				assert(p.score == {"legendary_pahlevoon":3,"palangi_armor":5,"patience":10,"vakandan_stone":5}[id], id)
	passed += 1
	print("PASS ", key, " ", id)
