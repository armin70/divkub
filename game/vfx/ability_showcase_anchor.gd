extends Node3D
## RPS Duel V5 - screen-space Ability Showcase + isolated 3D CardVFX.
## V5: user-adjustable position, block source/target board duplicates when rerouted.
## Attach to MatchController3D/AbilityShowcaseAnchor.
## The card on the board does NOT move. The card image and a transparent
## SubViewport rendering of the original 3D VFX fly together on screen.

@export_category("Independent Ability Showcase")
@export var enabled: bool = true
@export var match_controller: Node3D
@export var show_disabler_on_placement: bool = true
@export var show_buffer_on_activation: bool = true
@export_range(0.05, 1.5, 0.05) var fly_in_seconds: float = 0.30
@export_range(0.0, 10.0, 0.05) var hold_seconds: float = 2.0
@export_range(0.05, 1.5, 0.05) var fly_out_seconds: float = 0.25
@export_range(0.20, 2.0, 0.05) var card_scale: float = 0.95

@export_category("Raised Card Screen Position")
# Fractions of viewport: (0.5, 0.5) is the screen center.
@export var showcase_screen_center: Vector2 = Vector2(0.5, 0.5)
# Final fine-tune, in screen pixels; X+ right, Y+ down.
@export var showcase_screen_offset_px: Vector2 = Vector2.ZERO

@export_category("VFX On Raised Card")
@export var show_real_vfx: bool = true
@export var route_placed_vfx_to_showcase: bool = true
@export var route_ability_vfx_to_showcase: bool = true
@export var suppress_disabler_target_vfx_on_board: bool = true
@export_range(2.0, 12.0, 0.1) var vfx_camera_size: float = 4.2
@export_range(0.1, 3.0, 0.05) var vfx_world_scale: float = 1.0
@export_range(-180.0, 180.0, 5.0) var vfx_x_rotation_degrees: float = 90.0
@export_range(0.0, 2.0, 0.05) var effect_tail_seconds: float = 0.20

var _tracked: Dictionary = {}
var _routed_placed_ids: Dictionary = {}
var _routed_ability_ids: Dictionary = {}
var _queue: Array[Dictionary] = []
var _playing: bool = false
var _bootstrapped: bool = false
var _warned_missing_controller: bool = false


func _ready() -> void:
	if not enabled:
		set_process(false)
		set_process_input(false)
		return
	if match_controller == null:
		match_controller = get_parent() as Node3D
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	set_process_input(true)
	print("[AnchorShowcase] V5 READY | SCREEN POSITION EDITABLE | BOARD VFX ROUTING")


func _input(event: InputEvent) -> void:
	var match_node := get_tree().get_first_node_in_group("match_controller")
	if match_node and match_node.blocks_background_input():
		return
	if get_tree().paused or not RPSMeta.is_test_mode() or not enabled or not (event is InputEventKey):
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo or key.keycode != KEY_F9:
		return
	get_viewport().set_input_as_handled()
	print("[AnchorShowcase] F9 pressed")
	var views: Dictionary = _get_card_views()
	var fallback: Card3D = null
	for entry: Variant in views.values():
		var view: Card3D = entry as Card3D
		if not is_instance_valid(view) or not view.is_inside_tree():
			continue
		if view.card_instance == null or view.card_instance.definition == null or not view.is_face_up:
			continue
		if fallback == null:
			fallback = view
		var definition: CardDefinition = view.card_instance.definition
		if definition.placed_vfx != null or definition.ability_vfx != null:
			request_showcase(view, _choose_source_effect(definition), "F9 VFX preview")
			return
	if fallback != null:
		request_showcase(fallback, _choose_source_effect(fallback.card_instance.definition), "F9 card preview (no source VFX)")
	else:
		print("[AnchorShowcase] F9: no face-up card found")


func _get_card_views() -> Dictionary:
	if not is_instance_valid(match_controller):
		if not _warned_missing_controller:
			push_warning("[AnchorShowcase] MatchController missing")
			_warned_missing_controller = true
		return {}
	var data: Variant = match_controller.get("card_views")
	if data is Dictionary:
		return data
	if not _warned_missing_controller:
		push_warning("[AnchorShowcase] Controller does not expose card_views")
		_warned_missing_controller = true
	return {}


func _process(_delta: float) -> void:
	if not enabled:
		return
	var views: Dictionary = _get_card_views()
	for entry: Variant in views.values():
		var view: Card3D = entry as Card3D
		if not is_instance_valid(view) or not view.is_inside_tree():
			continue
		if view.card_instance == null or view.card_instance.definition == null:
			continue
		var card: CardInstance = view.card_instance
		var id: int = card.instance_id
		var visible_on_board: bool = (card.zone == CardZone.Type.BOARD and view.is_face_up)
		var used: bool = card.ability_used
		var previous: Dictionary = _tracked.get(id, {"shown": false, "used": false})
		var definition: CardDefinition = card.definition
		var behavior: CardBehavior = definition.behavior
		if _bootstrapped:
			if (
				show_disabler_on_placement and visible_on_board
				and not bool(previous["shown"])
				and (behavior is DisableGestureBehavior or _card_opted_in(definition))
				and not _routed_placed_ids.has(id)
			):
				_routed_placed_ids[id] = true
				request_showcase(view, _choose_source_effect(definition), "placed/revealed fallback")
			if (
				show_buffer_on_activation and used and not bool(previous["used"])
				and behavior is FrontShieldBehavior
				and not _routed_ability_ids.has(id)
			):
				request_showcase(view, _choose_source_effect(definition), "Buffer shield activated")
		_tracked[id] = {"shown": visible_on_board, "used": used}
	_bootstrapped = true


func _card_opted_in(definition: CardDefinition) -> bool:
	for prop: Dictionary in definition.get_property_list():
		if str(prop.get("name", "")) == "showcase_on_placed":
			return bool(definition.get("showcase_on_placed"))
	return false


func _choose_source_effect(definition: CardDefinition) -> CardVFXDefinition:
	if definition.placed_vfx != null:
		return definition.placed_vfx
	if definition.ability_vfx != null:
		return definition.ability_vfx
	return null


# Called by optional controller hook BEFORE any original board-placed VFX.
# Return -1 to let the original VFX manager handle the effect normally.
func route_placed_vfx(card: Card3D) -> float:
	if not enabled or not route_placed_vfx_to_showcase:
		return -1.0
	if not is_instance_valid(card) or card.card_instance == null:
		return -1.0
	var definition: CardDefinition = card.card_instance.definition
	if definition == null or definition.placed_vfx == null:
		return -1.0
	var behavior: CardBehavior = definition.behavior
	if behavior is FrontShieldBehavior and show_buffer_on_activation:
		# Save Buffer's source/placed effect for actual shield activation.
		# Do not play it on the ground when the card is merely placed.
		print("[AnchorShowcase] BOARD PLACED VFX BLOCKED (Buffer deferred) | card=", definition.card_id)
		return 0.0
	if not ((behavior is DisableGestureBehavior and show_disabler_on_placement) or _card_opted_in(definition)):
		return -1.0
	var card_id: int = card.card_instance.instance_id
	if _routed_placed_ids.has(card_id):
		print("[AnchorShowcase] BOARD PLACED VFX BLOCKED (already routed) | card=", definition.card_id)
		return fly_in_seconds + hold_seconds + fly_out_seconds + effect_tail_seconds
	_routed_placed_ids[card_id] = true
	var count_ahead: int = _queue.size() + (1 if _playing else 0)
	request_showcase(card, definition.placed_vfx, "routed placed VFX")
	print("[AnchorShowcase] BOARD PLACED VFX BLOCKED | card=", definition.card_id)
	# Estimated duration for existing match sequencing; actual hold may be
	# longer when an effect has a longer animation/particle tail.
	return (float(count_ahead) + 1.0) * (fly_in_seconds + hold_seconds + fly_out_seconds + effect_tail_seconds)


# Called from the controller BEFORE a normal ability/source VFX is spawned.
# -1 -> preserve original board VFX; >=0 -> it was diverted to showcase.
func route_ability_vfx(card: CardInstance, source_view: Card3D) -> float:
	if not enabled or not route_ability_vfx_to_showcase:
		return -1.0
	if card == null or card.definition == null or card.definition.ability_vfx == null:
		return -1.0
	if not is_instance_valid(source_view) or not source_view.is_inside_tree():
		return -1.0
	var definition: CardDefinition = card.definition
	if not (_card_opted_in(definition) or (definition.behavior is FrontShieldBehavior and show_buffer_on_activation)):
		return -1.0
	var id: int = card.instance_id
	if not _routed_ability_ids.has(id):
		_routed_ability_ids[id] = true
		request_showcase(source_view, definition.ability_vfx, "routed ability VFX")
	print("[AnchorShowcase] BOARD ABILITY VFX BLOCKED | card=", definition.card_id)
	return fly_in_seconds + hold_seconds + fly_out_seconds + effect_tail_seconds


# Disabler hit VFX is a TARGET impact, separate from its PLACED/source VFX.
# When enabled, its BOARD visual is suppressed (gameplay status still applies).
# This does not cancel a gameplay ability, only the target impact animation.
func route_target_vfx(source_card: CardInstance) -> float:
	if not enabled or not suppress_disabler_target_vfx_on_board:
		return -1.0
	if source_card == null or source_card.definition == null:
		return -1.0
	if not (source_card.definition.behavior is DisableGestureBehavior):
		return -1.0
	if not _routed_placed_ids.has(source_card.instance_id):
		return -1.0
	print("[AnchorShowcase] BOARD TARGET VFX BLOCKED | source=", source_card.definition.card_id)
	return 0.0


func request_showcase(card: Card3D, effect: CardVFXDefinition = null, reason: String = "manual") -> void:
	if not enabled or not is_instance_valid(card):
		return
	if card.card_instance == null or card.card_instance.definition == null:
		return
	var texture: Texture2D = card.card_instance.definition.front_texture
	if texture == null:
		texture = card.back_texture
	if texture == null:
		push_warning("[AnchorShowcase] Card has no front texture")
		return
	var start_center: Vector2 = get_viewport().get_visible_rect().size * Vector2(0.5, 0.82)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if is_instance_valid(cam) and not cam.is_position_behind(card.global_position):
		start_center = cam.unproject_position(card.global_position)
	_queue.append({
		"texture": texture,
		"effect": effect,
		"reason": reason,
		"card_id": str(card.card_instance.definition.card_id),
		"start_center": start_center
	})
	print("[AnchorShowcase] QUEUED | ", reason, " | card=", card.card_instance.definition.card_id,
		  " | vfx=", effect.scene.resource_path if effect != null and effect.scene != null else "none")
	if not _playing:
		_playing = true
		_play_queue()


func _play_queue() -> void:
	while not _queue.is_empty():
		var item: Dictionary = _queue.pop_front()
		await _show_visual_copy(item)
	_playing = false


func _show_visual_copy(item: Dictionary) -> void:
	var texture: Texture2D = item["texture"] as Texture2D
	if texture == null:
		return
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	if viewport_size.x < 10.0 or viewport_size.y < 10.0:
		return
	var texture_size: Vector2 = texture.get_size()
	var ratio: float = 2.0 / 3.0
	if texture_size.x > 0.0 and texture_size.y > 0.0:
		ratio = texture_size.x / texture_size.y
	var card_h: float = minf(viewport_size.y * 0.52, viewport_size.x * 0.38 / maxf(ratio, 0.01))
	var card_size: Vector2 = Vector2(card_h * ratio, card_h)
	var origin: Vector2 = item["start_center"]
	origin.x = clampf(origin.x, card_size.x * 0.15, viewport_size.x - card_size.x * 0.15)
	origin.y = clampf(origin.y, card_size.y * 0.15, viewport_size.y - card_size.y * 0.15)
	var start_pos: Vector2 = origin - card_size * 0.5
	var target_center: Vector2 = Vector2(
		clampf(showcase_screen_center.x, 0.0, 1.0) * viewport_size.x,
		clampf(showcase_screen_center.y, 0.0, 1.0) * viewport_size.y
	) + showcase_screen_offset_px
	var target_pos: Vector2 = target_center - card_size * 0.5

	var layer := CanvasLayer.new()
	layer.name = "AbilityShowcaseScreenOverlay"
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)

	var shade := preload("res://game/vfx/showcase_shade.gd").behind_copy(layer,target_center.x/viewport_size.x,fly_in_seconds)

	# Single animated parent keeps the transparent 3D VFX exactly aligned
	# with the raised card during fly in, hold and fly out.
	var visual := Control.new()
	visual.name = "ShowcaseCardAndVFX"
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual.size = card_size
	visual.position = start_pos
	visual.pivot_offset = card_size * 0.5
	visual.scale = Vector2.ONE * 0.16
	visual.modulate.a = 0.45
	layer.add_child(visual)

	var card_image := TextureRect.new()
	card_image.name = "CardFront"
	card_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card_image.stretch_mode = TextureRect.STRETCH_SCALE
	card_image.texture = texture
	card_image.size = card_size
	visual.add_child(card_image)

	var effect: CardVFXDefinition = item["effect"] as CardVFXDefinition
	var effect_viewport: SubViewport = null
	var effect_manager: CardVFXManager3D = null
	if show_real_vfx and effect != null and effect.scene != null:
		effect_viewport = SubViewport.new()
		effect_viewport.name = "ShowcaseVFXViewport"
		effect_viewport.set_meta("duel_center", target_center)
		effect_viewport.size = Vector2i(512, 768)
		effect_viewport.transparent_bg = true
		effect_viewport.own_world_3d = true
		effect_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		effect_viewport.process_mode = Node.PROCESS_MODE_ALWAYS
		layer.add_child(effect_viewport)

		var vfx_world := Node3D.new()
		vfx_world.name = "IsolatedVFXWorld"
		vfx_world.process_mode = Node.PROCESS_MODE_ALWAYS
		effect_viewport.add_child(vfx_world)

		var vfx_camera := Camera3D.new()
		vfx_camera.name = "VFXPreviewCamera"
		vfx_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		vfx_camera.size = vfx_camera_size
		vfx_camera.position = Vector3(0.0, 0.0, 8.0)
		vfx_camera.current = true
		vfx_world.add_child(vfx_camera)

		var spawn := Node3D.new()
		spawn.name = "RaisedCardVFXAnchor"
		spawn.rotation_degrees.x = vfx_x_rotation_degrees
		spawn.scale = Vector3.ONE * vfx_world_scale
		vfx_world.add_child(spawn)

		effect_manager = CardVFXManager3D.new()
		effect_manager.name = "ShowcaseVFXManager"
		vfx_world.add_child(effect_manager)
		effect_manager.runtime_root = vfx_world
		effect_manager.board_anchor = spawn
		effect_manager.dealer_anchor = spawn

		var vfx_image := TextureRect.new()
		vfx_image.name = "Actual3DVFXOnRaisedCard"
		vfx_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vfx_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vfx_image.stretch_mode = TextureRect.STRETCH_SCALE
		vfx_image.texture = effect_viewport.get_texture()
		vfx_image.size = card_size
		visual.add_child(vfx_image)

	print("[AnchorShowcase] ENTER | ", item["reason"], " | card=", item["card_id"])
	var move_in: Tween = get_tree().create_tween()
	move_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	move_in.set_trans(Tween.TRANS_CUBIC)
	move_in.set_ease(Tween.EASE_OUT)
	move_in.tween_property(visual, "position", target_pos, fly_in_seconds)
	move_in.parallel().tween_property(visual, "scale", Vector2.ONE * card_scale, fly_in_seconds)
	move_in.parallel().tween_property(visual, "modulate:a", 1.0, fly_in_seconds)
	await get_tree().create_timer(fly_in_seconds + 0.04, true).timeout
	if not is_instance_valid(visual):
		if is_instance_valid(layer):
			layer.queue_free()
		return
	visual.position = target_pos
	visual.scale = Vector2.ONE * card_scale
	visual.modulate.a = 1.0
	print("[AnchorShowcase] SHOWING | ", item["reason"])

	var actual_duration: float = 0.0
	if is_instance_valid(effect_manager) and effect != null and effect.scene != null:
		# Resource duplicate prevents changing the shared .tres spawn settings.
		var preview_def: CardVFXDefinition = effect.duplicate(false) as CardVFXDefinition
		preview_def.spawn_target = CardVFXDefinition.SpawnTarget.BOARD_ANCHOR
		actual_duration = effect_manager.play_vfx(preview_def)
		print("[AnchorShowcase] VFX ON RAISED CARD | ", effect.scene.resource_path,
			  " | duration=", actual_duration)
	else:
		print("[AnchorShowcase] NO SOURCE VFX | ", item["card_id"])

	var total_hold: float = maxf(hold_seconds, actual_duration + effect_tail_seconds)
	if total_hold > 0.0:
		await get_tree().create_timer(total_hold, true).timeout
	if not is_instance_valid(visual):
		if is_instance_valid(layer):
			layer.queue_free()
		return

	var move_out: Tween = get_tree().create_tween()
	move_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	move_out.set_trans(Tween.TRANS_CUBIC)
	move_out.set_ease(Tween.EASE_IN_OUT)
	move_out.tween_property(visual, "position", start_pos, fly_out_seconds)
	move_out.parallel().tween_property(visual, "scale", Vector2.ONE * 0.16, fly_out_seconds)
	move_out.parallel().tween_property(visual, "modulate:a", 0.0, fly_out_seconds)
	move_out.parallel().tween_property(shade, "modulate:a", 0.0, fly_out_seconds)
	await get_tree().create_timer(fly_out_seconds + 0.04, true).timeout
	if is_instance_valid(layer):
		layer.queue_free()
	print("[AnchorShowcase] EXIT | ", item["reason"])
