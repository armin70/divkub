class_name SpecialButton3D
extends Area3D


const SPECIAL_MAX_ENERGY: float = 60.0


@onready var deactive_visual: Node3D = \
	get_node_or_null("deactive") as Node3D

@onready var active_visual: Node3D = \
	get_node_or_null("active") as Node3D

@onready var charge_ring: Node3D = \
	get_node_or_null("ChargeRing") as Node3D


var controller: MatchController3D
var button_enabled: bool = false

# The current build can expose Special charge through cumulative score.
# This baseline makes the visible 0..60 cycle return to zero after use.
var _special_score_cycle_base: float = 0.0
var _special_force_empty: bool = false
var _special_energy_before_use: float = 0.0


func _ready() -> void:
	input_ray_pickable = true
	controller = get_tree().get_first_node_in_group(
		&"match_controller"
	) as MatchController3D

	_set_visual_state(false, 0.0)
	_refresh_special_state()


func _process(_delta: float) -> void:
	if not is_instance_valid(controller):
		controller = get_tree().get_first_node_in_group(
			&"match_controller"
		) as MatchController3D

	_refresh_special_state()


func _refresh_special_state() -> void:
	if not is_instance_valid(controller):
		visible = false
		_set_enabled(false)
		return

	if controller.rush_mode_enabled:
		visible = false
		_set_enabled(false)
		return

	if controller.state == null or controller.engine == null:
		visible = false
		_set_enabled(false)
		return

	visible = true

	var local_player_id: int = controller.local_player_id
	var ready: bool = controller.engine.can_use_special_attack(
		local_player_id
	)

	var snapshot: Dictionary = \
		_get_local_special_energy_snapshot(local_player_id)

	var energy_value: float = float(
		snapshot.get("value", 0.0)
	)
	var maximum: float = float(
		snapshot.get("maximum", SPECIAL_MAX_ENERGY)
	)
	var uses_score: bool = bool(
		snapshot.get("uses_score", false)
	)

	if maximum <= 0.0:
		maximum = SPECIAL_MAX_ENERGY

	var energy_ratio: float = 0.0

	if uses_score:
		energy_ratio = clampf(
			(energy_value - _special_score_cycle_base) / maximum,
			0.0,
			1.0
		)
	else:
		if _special_force_empty:
			if (
				energy_value
				< _special_energy_before_use - 0.001
				or not ready
			):
				_special_force_empty = false
			else:
				energy_ratio = 0.0

		if not _special_force_empty:
			energy_ratio = clampf(
				energy_value / maximum,
				0.0,
				1.0
			)

	var is_full: bool = energy_ratio >= 0.999
	_set_visual_state(is_full, energy_ratio)

	var should_enable: bool = (
		is_full
		and ready
		and not controller.interaction_locked
	)
	_set_enabled(should_enable)


func _set_visual_state(
	is_full: bool,
	energy_ratio: float
) -> void:
	# These two nodes already exist in the separate SpecialButton scene.
	# deactive = normal image
	# active   = fully charged image
	if deactive_visual != null:
		deactive_visual.visible = not is_full

	if active_visual != null:
		active_visual.visible = is_full

	if (
		charge_ring != null
		and charge_ring.has_method("set_progress_ratio")
	):
		charge_ring.call(
			"set_progress_ratio",
			energy_ratio
		)


func _set_enabled(value: bool) -> void:
	button_enabled = value
	input_ray_pickable = value


func _input_event(
	_camera: Camera3D,
	event: InputEvent,
	_event_position: Vector3,
	_normal: Vector3,
	_shape_idx: int
) -> void:
	if not button_enabled:
		return

	if event is InputEventMouseButton:
		if (
			event.button_index == MOUSE_BUTTON_LEFT
			and event.pressed
		):
			_press_special()

	elif event is InputEventScreenTouch:
		if event.pressed:
			_press_special()


func _press_special() -> void:
	if not button_enabled:
		return

	if not is_instance_valid(controller):
		return

	var local_player_id: int = controller.local_player_id
	var snapshot: Dictionary = \
		_get_local_special_energy_snapshot(local_player_id)
	var current_value: float = float(
		snapshot.get("value", 0.0)
	)

	if bool(snapshot.get("uses_score", false)):
		_special_score_cycle_base = current_value
		_special_force_empty = false
	else:
		_special_energy_before_use = current_value
		_special_force_empty = true

	# Change back to the deactive image and empty ring immediately.
	_set_enabled(false)
	_set_visual_state(false, 0.0)

	controller._on_special_attack_requested()


func _get_local_special_energy_snapshot(
	local_player_id: int
) -> Dictionary:
	if not is_instance_valid(controller):
		return {
			"value": 0.0,
			"maximum": SPECIAL_MAX_ENERGY,
			"uses_score": false
		}

	var state: MatchState = controller.state
	if state == null:
		return {
			"value": 0.0,
			"maximum": SPECIAL_MAX_ENERGY,
			"uses_score": false
		}

	var player: PlayerState = state.get_player(local_player_id)
	if player == null:
		return {
			"value": 0.0,
			"maximum": SPECIAL_MAX_ENERGY,
			"uses_score": false
		}

	var maximum: float = _read_numeric_property(
		player,
		[
			"hero_energy_max",
			"max_energy",
			"special_energy_max",
			"energy_max"
		],
		SPECIAL_MAX_ENERGY
	)

	if maximum <= 0.0:
		maximum = SPECIAL_MAX_ENERGY

	var dedicated_names: Array[String] = [
		"hero_energy",
		"current_energy",
		"special_energy",
		"energy"
	]

	var available: Dictionary = {}
	for property_info: Dictionary in player.get_property_list():
		available[String(
			property_info.get("name", "")
		)] = true

	for candidate: String in dedicated_names:
		if not available.has(candidate):
			continue

		var value: Variant = player.get(candidate)
		if value is int or value is float:
			return {
				"value": float(value),
				"maximum": maximum,
				"uses_score": false
			}

	# Current fallback used by the old Special ring:
	# the visible charge cycle comes from score.
	return {
		"value": float(player.score),
		"maximum": maximum,
		"uses_score": true
	}


func _read_numeric_property(
	object: Object,
	candidate_names: Array[String],
	fallback: float
) -> float:
	if object == null:
		return fallback

	var available: Dictionary = {}
	for property_info: Dictionary in object.get_property_list():
		available[String(
			property_info.get("name", "")
		)] = true

	for candidate: String in candidate_names:
		if not available.has(candidate):
			continue

		var value: Variant = object.get(candidate)
		if value is int or value is float:
			return float(value)

	return fallback
