extends Area3D

var controller: MatchController3D
var button_enabled: bool = false


func _ready() -> void:
	input_ray_pickable = true

	controller = get_tree().get_first_node_in_group(
		&"match_controller"
	) as MatchController3D

	_refresh_button_state()


func _process(_delta: float) -> void:
	if not is_instance_valid(controller):
		controller = get_tree().get_first_node_in_group(
			&"match_controller"
		) as MatchController3D

	_refresh_button_state()


func _refresh_button_state() -> void:
	if not is_instance_valid(controller):
		_set_enabled(false)
		return

	if controller.state == null:
		_set_enabled(false)
		return

	var player: PlayerState = controller.state.get_player(
		controller.local_player_id
	)

	if player == null:
		_set_enabled(false)
		return

	var should_enable: bool = (
		not controller.interaction_locked
		and controller.state.phase == MatchPhase.Type.MAIN
		and not player.is_ready
	)

	_set_enabled(should_enable)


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
			_press_battle()

	elif event is InputEventScreenTouch:
		if event.pressed:
			_press_battle()


func _press_battle() -> void:
	if not button_enabled:
		return

	if not is_instance_valid(controller):
		return

	# همان لحظه بعد از کلیک غیرفعالش کن
	_set_enabled(false)

	controller._on_end_turn_pressed()
