extends Node3D

@export_category("Special Charge")
@export_range(1.0, 200.0, 1.0)
var fallback_max_energy: float = 60.0

@onready var deactive_visual: Sprite3D = $deactive
@onready var active_visual: Sprite3D = $active
@onready var charge_ring: MeshInstance3D = $ChargeRing
@onready var hit_area: Area3D = $HitArea

var controller: MatchController3D
var _ring_material: ShaderMaterial
var _score_cycle_base: float = 0.0
var _force_empty: bool = false
var _energy_before_use: float = 0.0
var _tracked_state_id: int = 0
var _button_enabled: bool = false


func _ready() -> void:
	# IMPORTANT: this script never changes this node's transform or the authored
	# transforms of deactive/active. Their placement stays exactly as saved in
	# ruins_1_ap_4.tscn.
	_prepare_ring_material()
	_prepare_hit_area()
	_resolve_controller()
	_set_visual_state(0.0, false)
	set_process(true)


func _prepare_hit_area() -> void:
	if hit_area == null:
		return

	hit_area.collision_layer = 1
	hit_area.collision_mask = 0
	hit_area.input_ray_pickable = true

	if not hit_area.input_event.is_connected(_on_hit_area_input_event):
		hit_area.input_event.connect(_on_hit_area_input_event)


func _process(_delta: float) -> void:
	if not is_instance_valid(controller):
		_resolve_controller()

	if not is_instance_valid(controller):
		_set_button_enabled(false)
		_set_visual_state(0.0, false)
		return

	if controller.state == null or controller.engine == null:
		_set_button_enabled(false)
		_set_visual_state(0.0, false)
		return

	var state_id: int = controller.state.get_instance_id()
	if state_id != _tracked_state_id:
		_tracked_state_id = state_id
		_score_cycle_base = 0.0
		_force_empty = false
		_energy_before_use = 0.0

	if controller.rush_mode_enabled or controller.state.rush_mode_enabled:
		visible = false
		_set_button_enabled(false)
		return

	visible = true

	var local_player_id: int = controller.local_player_id
	var player: PlayerState = controller.state.get_player(local_player_id)
	if player == null:
		_set_button_enabled(false)
		_set_visual_state(0.0, false)
		return

	var ready: bool = controller.engine.can_use_special_attack(local_player_id)
	var snapshot: Dictionary = _get_special_energy_snapshot(player)
	var energy_value: float = float(snapshot.get("value", 0.0))
	var maximum: float = float(snapshot.get("maximum", fallback_max_energy))
	var uses_score: bool = bool(snapshot.get("uses_score", false))

	if maximum <= 0.0:
		maximum = fallback_max_energy

	var energy_ratio: float = 0.0

	if uses_score:
		energy_ratio = clampf(
			(energy_value - _score_cycle_base) / maximum,
			0.0,
			1.0
		)
	else:
		if _force_empty:
			if energy_value < _energy_before_use - 0.001 or not ready:
				_force_empty = false
			else:
				energy_ratio = 0.0

		if not _force_empty:
			energy_ratio = clampf(
				energy_value / maximum,
				0.0,
				1.0
			)

	var display_ready: bool = (
		ready
		and energy_ratio >= 0.999
		and not _force_empty
	)

	_set_visual_state(energy_ratio, display_ready)

	var can_press: bool = (
		display_ready
		and not controller.interaction_locked
		and controller.state.phase == MatchPhase.Type.MAIN
	)
	_set_button_enabled(can_press)


func _resolve_controller() -> void:
	controller = get_tree().get_first_node_in_group(
		&"match_controller"
	) as MatchController3D


func _prepare_ring_material() -> void:
	if charge_ring == null:
		return

	var source_material: ShaderMaterial = \
		charge_ring.material_override as ShaderMaterial

	if source_material == null:
		return

	_ring_material = source_material.duplicate(true) as ShaderMaterial
	charge_ring.material_override = _ring_material


func _set_visual_state(
	energy_ratio: float,
	ready: bool
) -> void:
	energy_ratio = clampf(energy_ratio, 0.0, 1.0)

	# Only visibility changes. The two Sprite3D transforms stay exactly as they
	# are authored in ruins_1_ap_4.tscn.
	if deactive_visual != null:
		deactive_visual.visible = not ready

	if active_visual != null:
		active_visual.visible = ready

	if charge_ring != null:
		charge_ring.visible = not ready

	if _ring_material != null:
		_ring_material.set_shader_parameter(
			"progress",
			energy_ratio
		)


func _set_button_enabled(value: bool) -> void:
	_button_enabled = value
	if hit_area != null:
		hit_area.input_ray_pickable = value


func _get_special_energy_snapshot(
	player: PlayerState
) -> Dictionary:
	var maximum: float = _read_numeric_property(
		player,
		[
			"hero_energy_max",
			"max_energy",
			"special_energy_max",
			"energy_max"
		],
		fallback_max_energy
	)

	if maximum <= 0.0:
		maximum = fallback_max_energy

	var dedicated_names: Array[String] = [
		"hero_energy",
		"current_energy",
		"special_energy",
		"energy"
	]

	if controller.tutorial_enabled:
		dedicated_names.push_front("energy_points")

	var available: Dictionary = {}
	for property_info: Dictionary in player.get_property_list():
		available[String(property_info.get("name", ""))] = true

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
		available[String(property_info.get("name", ""))] = true

	for candidate: String in candidate_names:
		if not available.has(candidate):
			continue

		var value: Variant = object.get(candidate)
		if value is int or value is float:
			return float(value)

	return fallback


func _on_hit_area_input_event(
	_camera: Node,
	event: InputEvent,
	_event_position: Vector3,
	_normal: Vector3,
	_shape_idx: int
) -> void:
	if not _button_enabled:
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
	if not _button_enabled:
		return

	if not is_instance_valid(controller):
		return

	if controller.state == null or controller.engine == null:
		return

	var player: PlayerState = controller.state.get_player(
		controller.local_player_id
	)
	if player == null:
		return

	var snapshot: Dictionary = _get_special_energy_snapshot(player)
	var current_value: float = float(snapshot.get("value", 0.0))

	if bool(snapshot.get("uses_score", false)):
		_score_cycle_base = current_value
		_force_empty = false
	else:
		_energy_before_use = current_value
		_force_empty = true

	_set_button_enabled(false)
	_set_visual_state(0.0, false)
	controller._on_special_attack_requested()
