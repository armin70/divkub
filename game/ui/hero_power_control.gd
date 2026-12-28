class_name HeroPowerControl
extends Control

signal active_power_requested
signal skill_requested(skill_id: String)

const META_SKILLS = preload("res://meta/champion_skill_catalog.gd")
const ACTIVE_BUTTON_LEFT_FROM_CENTER: float = -790.0
const ACTIVE_BUTTON_RIGHT_FROM_CENTER: float = -570.0
const ACTIVE_BUTTON_TOP_FROM_BOTTOM: float = -112.0
const ACTIVE_BUTTON_BOTTOM_FROM_BOTTOM: float = -50.0

var engine: MatchEngine
var player_id: int = 1
var active_button: Button
var skills_button: Button
var skills_panel: PanelContainer
var skills_list: VBoxContainer
var status_label: Label
var _skill_buttons: Dictionary = {}
var last_signature: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_ui()
	set_process(true)

func bind_match(new_engine: MatchEngine, new_player_id: int) -> void:
	engine = new_engine
	player_id = new_player_id
	last_signature = ""
	_build_skills()
	_refresh_now()

func _process(_delta: float) -> void:
	_refresh_now()

func _build_ui() -> void:
	anchor_left = 0.5
	anchor_top = 1.0
	anchor_right = 0.5
	anchor_bottom = 1.0
	offset_left = ACTIVE_BUTTON_LEFT_FROM_CENTER
	offset_top = ACTIVE_BUTTON_TOP_FROM_BOTTOM
	offset_right = ACTIVE_BUTTON_RIGHT_FROM_CENTER + 210
	offset_bottom = ACTIVE_BUTTON_BOTTOM_FROM_BOTTOM

	active_button = Button.new()
	active_button.position = Vector2.ZERO
	active_button.size = Vector2(220, 62)
	active_button.focus_mode = Control.FOCUS_NONE
	active_button.add_theme_font_size_override("font_size", 20)
	active_button.pressed.connect(func() -> void: active_power_requested.emit())
	add_child(active_button)

	skills_button = Button.new()
	skills_button.text = "SKILLS"
	skills_button.position = Vector2(231, 0)
	skills_button.size = Vector2(190, 62)
	skills_button.focus_mode = Control.FOCUS_NONE
	skills_button.add_theme_font_size_override("font_size", 20)
	skills_button.pressed.connect(_toggle_skills)
	add_child(skills_button)

	skills_panel = PanelContainer.new()
	skills_panel.position = Vector2(160, -355)
	skills_panel.custom_minimum_size = Vector2(315, 280)
	skills_panel.visible = false
	add_child(skills_panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(315, 275)
	skills_panel.add_child(scroll)
	skills_list = VBoxContainer.new()
	skills_list.custom_minimum_size.x = 295
	scroll.add_child(skills_list)
	status_label = Label.new()
	status_label.position = Vector2(0, -407)
	status_label.size = Vector2(500, 44)
	status_label.add_theme_font_size_override("font_size", 15)
	status_label.visible = false
	add_child(status_label)

func _build_skills() -> void:
	_skill_buttons.clear()
	for item: Node in skills_list.get_children():
		skills_list.remove_child(item)
		item.queue_free()
	if engine == null or engine.state == null:
		return
	var player: PlayerState = engine.state.get_player(player_id)
	if player == null or player.hero == null:
		return
	var hero_def: HeroDefinition = player.hero.get_hero_definition()
	if hero_def == null:
		return
	var hero_key: String = hero_def.kind_name().to_lower()
	for skill: Dictionary in META_SKILLS.get_skills(hero_key):
		if not bool(skill["active"]) or not player.meta_skills.has(String(skill["id"])):
			continue
		var button := Button.new()
		button.text = "%s (2M)" % skill["name"]
		button.custom_minimum_size = Vector2(292, 46)
		button.add_theme_font_size_override("font_size", 15)
		var skill_id: String = String(skill["id"])
		button.pressed.connect(func() -> void: skill_requested.emit(skill_id))
		skills_list.add_child(button)
		_skill_buttons[skill_id] = button
	skills_button.disabled = _skill_buttons.is_empty()
	if skills_button.disabled:
		skills_panel.visible = false

func _toggle_skills() -> void:
	skills_panel.visible = not skills_panel.visible

func show_meta_feedback(value: String) -> void:
	status_label.text = value
	status_label.visible = not value.is_empty()

func _refresh_now() -> void:
	if engine == null or engine.state == null:
		visible = false
		return
	var player: PlayerState = engine.state.get_player(player_id)
	if player == null or player.hero == null or not player.hero.hero_revealed:
		visible = false
		return
	visible = true
	var hero_def: HeroDefinition = player.hero.get_hero_definition()
	if hero_def == null:
		return
	var signature: String = "%d|%d|%d|%d" % [
		player.current_mana, player.hero.hero_active_used_turn,
		engine.state.turn_number, player.meta_skill_used_turns.hash()]
	if signature == last_signature:
		return
	last_signature = signature
	active_button.text = "ACTIVE — %d MANA" % hero_def.active_mana_cost
	active_button.disabled = not engine.can_activate_hero_active(player_id)
	for id: String in _skill_buttons.keys():
		var button: Button = _skill_buttons[id]
		if is_instance_valid(button):
			button.disabled = not engine.can_activate_meta_skill(player_id, id)
