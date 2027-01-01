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
var _shown := 0.0
var _clock := 0.0
var _flights: Array[Vector2] = []
var _base_scale: Vector3
var _pulse := 0.0
var _tracked_state_id: int = 0
var _button_enabled: bool = false


func _ready() -> void:
	add_to_group("duel_charge")
	_base_scale = active_visual.scale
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


func _process(delta: float) -> void:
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
		_shown = 0
		_flights.clear()
		_pulse = 0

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

	_clock += delta
	var pending := 0.0
	for i in range(_flights.size()-1,-1,-1):
		if _flights[i].x <= _clock:
			_flights.remove_at(i)
			_pulse = 1.0
			DuelFX.world("charge", active_visual.global_position)
		else:
			pending += _flights[i].y
	var capacity := float(MatchEngine.MAX_ENERGY_POINTS)
	var target := clampf((player.energy_points-pending)/capacity,0,1)
	var was_full := _shown >= 0.999
	_shown = move_toward(_shown,target,delta*1.65) if target > _shown else target
	var full := _shown >= 0.999
	_set_visual_state(_shown,full)
	if full and not was_full:
		DuelFX.world("ready", active_visual.global_position)
	_pulse = maxf(0,_pulse-delta*2.6)
	var wave := 0.5+0.5*sin(_clock*4.2)
	var intensity := 1.18 if DuelFX.exaggerated else 1.0
	active_visual.scale = _base_scale*(1.0+(0.065*wave+0.15*_pulse)*intensity)
	active_visual.modulate = Color(1.0+wave*0.48,1.0+wave*0.32,1.0,1)
	deactive_visual.modulate = Color(1.0+_pulse,1.0+_pulse*0.7,1,1)
	_set_button_enabled((full or controller.tutorial_enabled) and controller.engine.can_use_special_attack(local_player_id) and not controller.interaction_locked)


func queue_charge(amount: int, travel: float) -> void:
	_flights.append(Vector2(_clock+travel,amount))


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

	_set_button_enabled(false)
	controller._on_special_attack_requested()
