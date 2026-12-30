class_name HeroPowerControl
extends Control

signal active_power_requested
signal skill_requested(skill_id: String)

const ACTIVE_BUTTON_LEFT_FROM_CENTER: float = -790.0
const ACTIVE_BUTTON_RIGHT_FROM_CENTER: float = -570.0
const ACTIVE_BUTTON_TOP_FROM_BOTTOM: float = -112.0
const ACTIVE_BUTTON_BOTTOM_FROM_BOTTOM: float = -50.0

var engine: MatchEngine
var player_id: int = 1
var active_button: Button
var skills_button: Button
var status_label: Label
var last_signature: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_ui()
	set_process(true)

func bind_match(new_engine: MatchEngine, new_player_id: int) -> void:
	engine = new_engine
	player_id = new_player_id
	last_signature = ""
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
	skills_button.text = "مهارت‌ها"
	skills_button.add_theme_font_override("font",preload("res://ui/menu/menu_skin.gd").FONT)
	skills_button.position = Vector2(231, 0)
	skills_button.size = Vector2(190, 62)
	skills_button.focus_mode = Control.FOCUS_NONE
	skills_button.add_theme_font_size_override("font_size", 20)
	skills_button.pressed.connect(_toggle_skills)
	add_child(skills_button)

	status_label = Label.new()
	status_label.position = Vector2(0, -407)
	status_label.size = Vector2(500, 44)
	status_label.add_theme_font_size_override("font_size", 15)
	status_label.visible = false
	add_child(status_label)

func _toggle_skills() -> void:
	var controller := get_tree().get_first_node_in_group("match_controller")
	if controller == null or engine == null or engine.state == null:
		return
	var player := engine.state.get_player(player_id)
	if player == null or player.hero == null:
		return
	var view: Node = controller.card_views.get(player.hero.instance_id)
	if is_instance_valid(view) and view.has_method("_open_first_ability_popup"):
		view.call("_open_first_ability_popup")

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
