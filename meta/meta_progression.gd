class_name RPSMetaProgression
extends Node

## Local meta-progression prototype. Production PvP rewards and energy MUST be
## validated by the multiplayer server, never trusted from this client save.
signal changed
signal online_match_rewarded(reward: Dictionary)
signal offline_match_rewarded(reward: Dictionary)

# Keep all temporary behavior behind one switch. Test data is kept separately.
const META_TEST_CONFIG = preload("res://meta/meta_test_config.gd")
const CHAMPION_SKILLS = preload("res://meta/champion_skill_catalog.gd")

const SAVE_PATH: String = "user://rps_meta_progression_v7.json"
const SAVE_VERSION: int = 1
const TEST_SAVE_PATH: String = "user://rps_meta_progression_TEST_v1.json"
const ENERGY_MAX: int = 20
const ENERGY_PVP_COST: int = 5
const ENERGY_REGEN_SECONDS: int = 12 * 60
const ENERGY_REFILL_AMOUNT: int = 5
const ENERGY_REFILL_GOLD: int = 60
const WIN_GOLD: int = 30
const LOSS_GOLD: int = 10
const WIN_CHAMPION_XP: int = 30
const LOSS_CHAMPION_XP: int = 10
const MAX_EQUIPPED_SKILLS := 4
const MAX_CHAMPION_LEVEL: int = 20
const HERO_KEYS = ["rostam", "tahmineh", "afrasiab"]
const RECEIPT_LIMIT: int = 400

var _profile: Dictionary = {}
var _last_tick: int = -1

func is_test_mode() -> bool:
	return META_TEST_CONFIG.enabled()

func windows_practice() -> bool:
	return OS.has_feature("windows") and OS.has_feature("template")

func are_offline_test_rewards_enabled() -> bool:
	return (windows_practice() or META_TEST_CONFIG.enabled()) and META_TEST_CONFIG.OFFLINE_REWARDS

func is_debug_panel_enabled() -> bool:
	return (windows_practice() or META_TEST_CONFIG.enabled()) and META_TEST_CONFIG.DEBUG_PANEL

func _save_path() -> String:
	return TEST_SAVE_PATH if is_test_mode() else SAVE_PATH

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	_update_energy()
	_last_tick = int(Time.get_unix_time_from_system())

func _process(_delta: float) -> void:
	var now: int = int(Time.get_unix_time_from_system())
	if now == _last_tick:
		return
	_last_tick = now
	_update_energy(now)

func _new_profile() -> Dictionary:
	var hero_xp: Dictionary = {}
	for hero_key: String in HERO_KEYS:
		hero_xp[hero_key] = 0
	return {
		"version": SAVE_VERSION,
		"energy": ENERGY_MAX,
		"energy_epoch": int(Time.get_unix_time_from_system()),
		"gold": 0,
		"champion_xp": hero_xp,
		"practice_xp": {},
		"champion_loadouts": {"rostam": [], "tahmineh": [], "afrasiab": []},
		"active_champion": "rostam",
		"spent_match_ids": [],
		"settled_match_ids": [],
		"wins": 0,
		"losses": 0,
		"offline_wins": 0,
		"offline_losses": 0
	}

func _load() -> void:
	_profile = _new_profile()
	if not FileAccess.file_exists(_save_path()):
		_save()
		return
	var file: FileAccess = FileAccess.open(_save_path(), FileAccess.READ)
	if file == null:
		push_warning("Meta save could not be opened; using defaults.")
		return
	var decoded: Variant = JSON.parse_string(file.get_as_text())
	if not (decoded is Dictionary):
		push_warning("Meta save is invalid JSON; using defaults.")
		return
	var stored: Dictionary = decoded as Dictionary
	if int(stored.get("version", -1)) != SAVE_VERSION:
		push_warning("Unknown meta save version; using defaults.")
		return
	_profile["energy"] = clampi(int(stored.get("energy", ENERGY_MAX)), 0, ENERGY_MAX)
	_profile["energy_epoch"] = maxi(0, int(stored.get("energy_epoch", 0)))
	_profile["gold"] = maxi(0, int(stored.get("gold", 0)))
	_profile["wins"] = maxi(0, int(stored.get("wins", 0)))
	_profile["losses"] = maxi(0, int(stored.get("losses", 0)))
	_profile["offline_wins"] = maxi(0, int(stored.get("offline_wins", 0)))
	_profile["offline_losses"] = maxi(0, int(stored.get("offline_losses", 0)))
	var old_xp: Dictionary = stored.get("champion_xp", {}) as Dictionary
	for hero_key: String in HERO_KEYS:
		_profile["champion_xp"][hero_key] = maxi(0, int(old_xp.get(hero_key, 0)))
		if windows_practice() and stored.get("practice_xp") is Dictionary:
			_profile["practice_xp"][hero_key] = int(stored["practice_xp"].get(hero_key,0))
	var stored_loadouts: Dictionary = stored.get("champion_loadouts", {}) as Dictionary
	for hero_key: String in HERO_KEYS:
		var raw: Array = stored_loadouts.get(hero_key, []) as Array
		var valid: Array[String] = []
		for skill_id: Variant in raw:
			var key: String = String(skill_id)
			if not CHAMPION_SKILLS.get_skill(hero_key, key).is_empty() and not valid.has(key):
				valid.append(key)
		_profile["champion_loadouts"][hero_key] = valid
	var current: String = String(stored.get("active_champion", "rostam"))
	if HERO_KEYS.has(current):
		_profile["active_champion"] = current
	for receipt_key: String in ["spent_match_ids", "settled_match_ids"]:
		var receipts: Array = stored.get(receipt_key, []) as Array
		var filtered: Array[String] = []
		for item: Variant in receipts:
			var value: String = String(item)
			if not value.is_empty() and not filtered.has(value):
				filtered.append(value)
		while filtered.size() > RECEIPT_LIMIT:
			filtered.pop_front()
		_profile[receipt_key] = filtered

func _save() -> void:
	var file: FileAccess = FileAccess.open(_save_path(), FileAccess.WRITE)
	if file == null:
		push_error("Meta progression save failed: %s" % _save_path())
		return
	file.store_string(JSON.stringify(_profile, "  "))

func _update_energy(now: int = -1) -> void:
	if now < 0:
		now = int(Time.get_unix_time_from_system())
	var current: int = int(_profile.get("energy", ENERGY_MAX))
	var anchor: int = int(_profile.get("energy_epoch", now))
	if current >= ENERGY_MAX:
		if anchor != now:
			_profile["energy_epoch"] = now
		return
	if anchor <= 0 or now < anchor:
		_profile["energy_epoch"] = now
		_save()
		return
	var ticks: int = (now - anchor) / ENERGY_REGEN_SECONDS
	if ticks <= 0:
		return
	var after: int = mini(ENERGY_MAX, current + ticks)
	_profile["energy"] = after
	_profile["energy_epoch"] = now if after == ENERGY_MAX else anchor + (after - current) * ENERGY_REGEN_SECONDS
	_save()
	changed.emit()

func get_energy() -> int:
	_update_energy()
	return int(_profile["energy"])

func get_energy_wait_seconds() -> int:
	if get_energy() >= ENERGY_MAX:
		return 0
	var now: int = int(Time.get_unix_time_from_system())
	return maxi(0, ENERGY_REGEN_SECONDS - (now - int(_profile["energy_epoch"])))

func get_energy_countdown() -> String:
	var remaining: int = get_energy_wait_seconds()
	if remaining == 0:
		return "FULL"
	return "%02d:%02d" % [remaining / 60, remaining % 60]

func get_gold() -> int:
	return int(_profile["gold"])

func can_enter_pvp() -> bool:
	return get_energy() >= ENERGY_PVP_COST

func refill_energy_with_gold() -> bool:
	_update_energy()
	if get_energy() >= ENERGY_MAX or get_gold() < ENERGY_REFILL_GOLD:
		return false
	_profile["gold"] = get_gold() - ENERGY_REFILL_GOLD
	var before: int = get_energy()
	_profile["energy"] = mini(ENERGY_MAX, before + ENERGY_REFILL_AMOUNT)
	if int(_profile["energy"]) == ENERGY_MAX:
		_profile["energy_epoch"] = int(Time.get_unix_time_from_system())
	_save()
	changed.emit()
	return true

func has_spent_for_match(match_id: String) -> bool:
	return not match_id.is_empty() and (_profile["spent_match_ids"] as Array).has(match_id)

func reserve_energy_for_online_match(match_id: String) -> bool:
	# Charge once when the server allocates a real match, NOT when queueing.
	if match_id.is_empty():
		push_warning("Online match has no match_id; cannot debit energy safely.")
		return false
	if has_spent_for_match(match_id):
		return true
	if not can_enter_pvp():
		return false
	var before: int = get_energy()
	_profile["energy"] = before - ENERGY_PVP_COST
	if before == ENERGY_MAX:
		_profile["energy_epoch"] = int(Time.get_unix_time_from_system())
	_remember_receipt("spent_match_ids", match_id)
	_save()
	changed.emit()
	return true

func champion_id_from_hero(hero: HeroDefinition) -> String:
	if hero == null:
		return ""
	match hero.hero_kind:
		HeroDefinition.HeroKind.ROSTAM:
			return "rostam"
		HeroDefinition.HeroKind.TAHMINEH:
			return "tahmineh"
		HeroDefinition.HeroKind.AFRASIAB:
			return "afrasiab"
	return ""

func select_champion(hero_key: String) -> void:
	if not HERO_KEYS.has(hero_key) or String(_profile["active_champion"]) == hero_key:
		return
	_profile["active_champion"] = hero_key
	_save()
	changed.emit()

func get_active_champion() -> String:
	return String(_profile["active_champion"])

func get_champion_total_xp(hero_key: String) -> int:
	var bonus := int(_profile["practice_xp"].get(hero_key,0)) if windows_practice() else 0
	return maxi(0, _account_xp(hero_key) + bonus)

func _account_xp(hero_key: String) -> int:
	return int((_profile["champion_xp"] as Dictionary).get(hero_key, 0))

func xp_required_for_level(level: int) -> int:
	# TUNABLE PLACEHOLDER: the design CSV defines MAX level, not an XP curve.
	return 100 + (level - 1) * 25

func get_champion_progress(hero_key: String) -> Dictionary:
	return _progress(get_champion_total_xp(hero_key))

func _progress(total: int) -> Dictionary:
	var remaining := total
	var level: int = 1
	while level < MAX_CHAMPION_LEVEL:
		var requirement: int = xp_required_for_level(level)
		if remaining < requirement:
			break
		remaining -= requirement
		level += 1
	var needed: int = 0 if level == MAX_CHAMPION_LEVEL else xp_required_for_level(level)
	return {"level": level, "current_xp": 0 if needed == 0 else remaining, "required_xp": needed, "total_xp": total}

# Skill loadouts are stored per Champion in the same account profile as XP.
# Newly locked skills and over-capacity builds are never applied to matches.
func get_notch_capacity(hero_key: String) -> int:
	return CHAMPION_SKILLS.capacity(int(get_champion_progress(hero_key)["level"]))

func get_champion_loadout(hero_key: String, online := false) -> Array[String]:
	var result: Array[String] = []
	if not HERO_KEYS.has(hero_key):
		return result
	var selected: Array = (_profile["champion_loadouts"] as Dictionary).get(hero_key, []) as Array
	var progress := _progress(_account_xp(hero_key)) if online else get_champion_progress(hero_key)
	var level := int(progress["level"])
	for id_variant: Variant in selected:
		var id: String = String(id_variant)
		if CHAMPION_SKILLS.get_skill(hero_key, id).is_empty():
			continue
		if int(CHAMPION_SKILLS.get_skill(hero_key, id)["level"]) <= level and not result.has(id):
			result.append(id)
		if result.size() >= MAX_EQUIPPED_SKILLS:
			break
	# When XP is reduced by the test lab, drop over-budget skills in order.
	while CHAMPION_SKILLS.notch_cost(hero_key, result) > CHAMPION_SKILLS.capacity(level) and not result.is_empty():
		result.pop_back()
	return result

func get_used_notches(hero_key: String) -> int:
	return CHAMPION_SKILLS.notch_cost(hero_key, get_champion_loadout(hero_key))

func set_champion_skill_equipped(hero_key: String, skill_id: String, equip: bool) -> bool:
	if not HERO_KEYS.has(hero_key):
		return false
	var skill: Dictionary = CHAMPION_SKILLS.get_skill(hero_key, skill_id)
	if skill.is_empty():
		return false
	var raw: Array[String] = get_champion_loadout(hero_key)
	if equip and not raw.has(skill_id):
		raw.append(skill_id)
	elif not equip:
		raw.erase(skill_id)
	if raw.size() > MAX_EQUIPPED_SKILLS or not CHAMPION_SKILLS.is_valid_loadout(hero_key, int(get_champion_progress(hero_key)["level"]), raw):
		return false
	(_profile["champion_loadouts"] as Dictionary)[hero_key] = raw
	_save()
	changed.emit()
	return true

# Atomic Loadout operations for the equipped skills above each Hero.
# Only unlocked skills and total Notch budget are accepted. Failed attempts never
# edit the profile or emit changed; the UI can safely ask for confirmation first.
func insert_champion_skill_at(hero_key: String, skill_id: String, slot: int) -> bool:
	if not HERO_KEYS.has(hero_key):
		return false
	var current: Array[String] = get_champion_loadout(hero_key)
	if current.has(skill_id) or current.size() >= MAX_EQUIPPED_SKILLS or slot != current.size():
		return false
	current.append(skill_id)
	if not CHAMPION_SKILLS.is_valid_loadout(hero_key, int(get_champion_progress(hero_key)["level"]), current):
		return false
	(_profile["champion_loadouts"] as Dictionary)[hero_key] = current
	_save()
	changed.emit()
	return true

func replace_champion_loadout_skill(hero_key: String, old_skill_id: String, new_skill_id: String) -> bool:
	if not HERO_KEYS.has(hero_key) or old_skill_id == new_skill_id:
		return false
	var current: Array[String] = get_champion_loadout(hero_key)
	var index: int = current.find(old_skill_id)
	if index == -1 or current.has(new_skill_id):
		return false
	current[index] = new_skill_id
	if not CHAMPION_SKILLS.is_valid_loadout(hero_key, int(get_champion_progress(hero_key)["level"]), current):
		return false
	(_profile["champion_loadouts"] as Dictionary)[hero_key] = current
	_save()
	changed.emit()
	return true

func record_online_result(match_id: String, won: bool, hero_key: String, draw: bool = false) -> Dictionary:
	# Idempotent receipts. PvP only; the caller must wait for server result commit.
	if match_id.is_empty() or not has_spent_for_match(match_id):
		return {"awarded": false, "reason": "missing_match_receipt"}
	if (_profile["settled_match_ids"] as Array).has(match_id):
		return {"awarded": false, "reason": "already_settled"}
	_remember_receipt("settled_match_ids", match_id)
	if draw:
		_save()
		return {"awarded": false, "reason": "draw_reward_not_specified"}
	var gold_reward: int = WIN_GOLD if won else LOSS_GOLD
	var xp_reward: int = WIN_CHAMPION_XP if won else LOSS_CHAMPION_XP
	if not HERO_KEYS.has(hero_key):
		# Rush has no Hero; award gold, but never put XP on an unrelated Hero.
		xp_reward = 0
	_profile["gold"] = get_gold() + gold_reward
	if xp_reward > 0:
		var xp_table: Dictionary = _profile["champion_xp"] as Dictionary
		xp_table[hero_key] = int(xp_table.get(hero_key, 0)) + xp_reward
	_profile["wins" if won else "losses"] = int(_profile["wins" if won else "losses"]) + 1
	_save()
	changed.emit()
	var reward: Dictionary = {"awarded": true, "gold": gold_reward, "champion_xp": xp_reward, "champion": hero_key, "won": won}
	online_match_rewarded.emit(reward)
	return reward

# Offline matches are ONLY eligible in the opt-in developer test environment.
# This does not spend PvP energy, modify PvP wins/losses, or accept a client
# result as an authenticated online match. The match controller calls it once.
func record_offline_test_result(won: bool, hero_key: String, draw: bool = false) -> Dictionary:
	if not are_offline_test_rewards_enabled():
		return {"awarded": false, "reason": "test_disabled"}
	if draw:
		return {"awarded": false, "reason": "draw"}
	var gold_reward: int = WIN_GOLD if won else LOSS_GOLD
	var xp_reward: int = WIN_CHAMPION_XP if won else LOSS_CHAMPION_XP
	if not HERO_KEYS.has(hero_key):
		xp_reward = 0  # Rush mode has no Hero.
	if windows_practice():
		if xp_reward == 0: return {"awarded": false}
		gold_reward = 0
	_profile["gold"] = get_gold() + gold_reward
	if xp_reward > 0:
		var xp_table: Dictionary = _profile["practice_xp" if windows_practice() else "champion_xp"] as Dictionary
		xp_table[hero_key] = int(xp_table.get(hero_key, 0)) + xp_reward
	var counter: String = "offline_wins" if won else "offline_losses"
	_profile[counter] = int(_profile.get(counter, 0)) + 1
	_save()
	changed.emit()
	var reward: Dictionary = {"awarded": true, "gold": gold_reward, "champion_xp": xp_reward, "champion": hero_key, "won": won}
	offline_match_rewarded.emit(reward)
	return reward

func get_offline_record() -> Dictionary:
	return {"wins": int(_profile.get("offline_wins", 0)), "losses": int(_profile.get("offline_losses", 0))}

func total_xp_for_champion_level(level: int) -> int:
	var target_level: int = clampi(level, 1, MAX_CHAMPION_LEVEL)
	var total: int = 0
	for step: int in range(1, target_level):
		total += xp_required_for_level(step)
	return total

# All debug mutations are hard-gated. No debug button is required by these APIs.
func debug_adjust_champion_xp(hero_key: String, delta: int) -> bool:
	if not is_debug_panel_enabled() or not HERO_KEYS.has(hero_key):
		return false
	return _set_local_xp(hero_key, clampi(get_champion_total_xp(hero_key)+delta,0,total_xp_for_champion_level(MAX_CHAMPION_LEVEL)))

func debug_set_champion_level(hero_key: String, level: int) -> bool:
	if not is_debug_panel_enabled() or not HERO_KEYS.has(hero_key):
		return false
	return _set_local_xp(hero_key,total_xp_for_champion_level(level))

func _set_local_xp(hero_key: String, amount: int) -> bool:
	if windows_practice():
		_profile["practice_xp"][hero_key] = amount - _account_xp(hero_key)
	else:
		_profile["champion_xp"][hero_key] = amount
	_save()
	changed.emit()
	return true

func debug_adjust_gold(delta: int) -> bool:
	if not is_test_mode() or not is_debug_panel_enabled():
		return false
	_profile["gold"] = clampi(get_gold() + delta, 0, 1000000000)
	_save()
	changed.emit()
	return true

func debug_set_energy(amount: int) -> bool:
	if not is_test_mode() or not is_debug_panel_enabled():
		return false
	_profile["energy"] = clampi(amount, 0, ENERGY_MAX)
	_profile["energy_epoch"] = int(Time.get_unix_time_from_system())
	_save()
	changed.emit()
	return true

func debug_reset_test_profile() -> bool:
	if not is_test_mode() or not is_debug_panel_enabled():
		return false
	_profile = _new_profile()
	_save()
	changed.emit()
	return true

func get_record() -> Dictionary:
	return {"wins": int(_profile["wins"]), "losses": int(_profile["losses"])}

func _remember_receipt(key: String, match_id: String) -> void:
	var receipts: Array = _profile[key] as Array
	if receipts.has(match_id):
		return
	receipts.append(match_id)
	while receipts.size() > RECEIPT_LIMIT:
		receipts.pop_front()

# Preserve local test levels. Release progression comes from the authenticated account.
func sync_online_account(account: Dictionary, spent_id: String = "") -> void:
	if not account.has("champion_xp"):
		return
	_profile["energy"] = clampi(int(account["energy"]), 0, ENERGY_MAX)
	_profile["energy_epoch"] = int(account["energy_epoch"])
	if not is_test_mode():
		for key in ["gold", "wins", "losses"]:
			_profile[key] = maxi(0, int(account[key]))
		for hero in HERO_KEYS:
			_profile["champion_xp"][hero] = maxi(0, int(account["champion_xp"].get(hero, 0)))
	if not spent_id.is_empty() and not has_spent_for_match(spent_id):
		_remember_receipt("spent_match_ids", spent_id)
	_save()
	changed.emit()
