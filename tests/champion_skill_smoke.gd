# Run INSIDE the user's complete Godot project:
# godot --headless --path /path/to/project --script res://tests/champion_skill_smoke.gd
extends SceneTree

const SKILLS = preload("res://meta/champion_skill_catalog.gd")
const DEFAULT_RULES = preload("res://data/rules/default_match_rules.tres")
const ROSTAM = preload("res://data/heroes/rostam_hero.tres")
const TAHMINEH = preload("res://data/heroes/tahmineh_hero.tres")
const AFRASIAB = preload("res://data/heroes/afrasiab_hero.tres")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var heroes: Array[String] = ["rostam", "tahmineh", "afrasiab"]
	for hero: String in heroes:
		var skills: Array[Dictionary] = SKILLS.get_skills(hero)
		assert(skills.size() == 6, "%s must have exactly 6 skills" % hero)
		var levels: Array[int] = []
		for skill: Dictionary in skills:
			levels.append(int(skill["level"]))
		assert(levels == [2, 3, 6, 9, 12, 16])
		assert(SKILLS.capacity(1) == 5 and SKILLS.capacity(20) == 20)
		assert(SKILLS.is_valid_loadout(hero, 1, []))
		assert(not SKILLS.is_valid_loadout(hero, 1, [String(skills[0]["id"])]))

	var engine := MatchEngine.new()
	engine.state = MatchState.new(DEFAULT_RULES)
	engine.state.turn_number = 1
	engine.state.phase = MatchPhase.Type.MAIN
	for pair: Array in [[ROSTAM, "rostam"], [TAHMINEH, "tahmineh"], [AFRASIAB, "afrasiab"]]:
		var hero_def: HeroDefinition = pair[0]
		engine.state.player_one.hero = null
		engine.state.player_one.board = BoardState.new()
		var hero: CardInstance = engine.place_hero(1, hero_def, SlotID.Type.FRONT_LEFT)
		assert(hero != null)
		hero.hero_revealed = true
		var hero_key: String = String(pair[1])
		var selected: Array[String] = []
		for skill: Dictionary in SKILLS.get_skills(hero_key):
			selected.append(String(skill["id"]))
		engine.configure_champion_skills(1, hero_key, selected)
		assert(engine.state.player_one.meta_skills.size() == 6)
		var first_active: String = ""
		for skill: Dictionary in SKILLS.get_skills(hero_key):
			if bool(skill["active"]):
				first_active = String(skill["id"])
				break
		if first_active != "":
			# Condition-specific skill prerequisites are checked by the engine.
			assert(not engine.can_activate_meta_skill(1, "invalid_skill"))
	print("CHAMPION SKILLS STATIC/RUNTIME SMOKE PASSED")
	quit(0)
