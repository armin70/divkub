class_name Card3D
extends Area3D


signal drag_requested(
	card_view: Card3D,
	screen_position: Vector2
)

signal inspect_requested(
	card_view: Card3D
)


@export var back_texture: Texture2D

# Sprite3D uses pixels as geometry; keep its art within the original 1.6 x 2.4 quad.
@export_category("Sprite Card Art")
@export var sprite_fit_to_card: bool = true
@export_range(0.1, 5.0, 0.05) var sprite_max_width: float = 1.6
@export_range(0.1, 5.0, 0.05) var sprite_max_height: float = 2.4

@export_category("Card Inspect")
@export_range(0.20, 1.50, 0.05)
var inspect_hold_time: float = 0.45

@export_range(4.0, 80.0, 1.0)
var inspect_move_cancel_distance: float = 18.0


var card_instance: CardInstance
var home_transform: Transform3D
var is_draggable: bool = false
var is_disabled: bool = false
var is_face_up: bool = true


@onready var card_body: MeshInstance3D = $CardBody
@onready var card_art: GeometryInstance3D = $CardArt
@onready var card_name: Label3D = $CardName
@onready var mana_label: Label3D = $ManaLabel
@onready var mana: Sprite3D = $mana
@onready var disabled_label: Label3D = $DisabledLabel
@onready var disabled_card: MeshInstance3D = $Disabled_card
# Each status has a separate artist-editable child scene.
@onready var rooted_effect: Node3D = get_node_or_null("RootedEffect") as Node3D
@onready var debuffed_effect: Node3D = get_node_or_null("DebuffedEffect") as Node3D
@onready var rooted_badge: Label3D = get_node_or_null("RootedEffect/Badge") as Label3D
@onready var debuffed_badge: Label3D = get_node_or_null("DebuffedEffect/Badge") as Label3D

@onready var shield_badge: Node3D = %ShieldBadge
@onready var shield_count_label: Label3D = %ShieldCount


const KEEP_RAISE_HEIGHT: float = 0.18

# Local player's cards are enlarged only while they are in HAND.
# Board cards and opponent hand cards keep their normal size.
const HAND_CARD_SCALE: float = 1.45
# Screen-space downward offset for the local player's hand cards.
const HAND_CARD_SCREEN_DOWN: float = 0.10


# Disabled-card visual pulse. Uses the existing Disabled_card node and its
# shader from card_3d.tscn; no extra runtime node is created.
const DISABLED_EFFECT_REVEAL_TIME: float = 0.14
const DISABLED_EFFECT_SETTLE_TIME: float = 0.30
const DISABLED_EFFECT_START_DECAY: float = 0.98
const DISABLED_EFFECT_FLASH_DECAY: float = 0.05
const DISABLED_EFFECT_IDLE_DECAY: float = 0.62
const DISABLED_EFFECT_PULSE_SCALE := Vector3(1.06, 1.0, 1.06)




var keep_selected: bool = false
var displayed_shield_count: int = 0

var card_material: StandardMaterial3D
var card_status_label: Label3D
var displayed_card_status: String = ""
var disabled_card_material: ShaderMaterial
var disabled_effect_tween: Tween
var _last_status_turn: int = -1
var _displayed_root_state: int = 0
var _displayed_debuff_state: int = 0

var _inspect_press_active: bool = false
var _inspect_press_position: Vector2 = Vector2.ZERO
var _inspect_press_serial: int = 0


func _ready() -> void:
	ShieldVisual.setup(shield_badge, shield_count_label)
	shield_badge.visible = false

	collision_layer = 1
	collision_mask = 0
	input_ray_pickable = true

	_create_card_material()
	_prepare_disabled_card_effect()
	_prepare_status_effect_material(rooted_effect)
	_prepare_status_effect_material(debuffed_effect)
	_build_card_status_label()

	card_name.visible = false
	mana_label.font = preload("res://ui/menu/menu_skin.gd").FONT
	mana_label.visible = false
	mana.visible = false


func _refresh_hand_mana_label() -> void:
	if mana_label == null:
		return

	var show_mana: bool = (
		card_instance != null
		and card_instance.definition != null
		and is_face_up
		and is_draggable
		and card_instance.zone == CardZone.Type.HAND
		and not card_instance.is_hero()
	)

	mana_label.visible = show_mana
	mana.visible = show_mana
	if not show_mana:
		return

	mana_label.text = preload("res://ui/menu/menu_skin.gd").digits(card_instance.get_mana_cost())


func _build_card_status_label() -> void:
	if card_status_label != null:
		return

	card_status_label = Label3D.new()
	card_status_label.name = "CardStatusLabel"
	card_status_label.position = Vector3(0.0, 0.16, 0.05)
	card_status_label.font_size = 15
	card_status_label.outline_size = 6
	card_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	card_status_label.no_depth_test = true
	card_status_label.visible = false
	add_child(card_status_label)


# Read from the real CardInstance flags. Two effects may coexist; neither
# overrides the other. A pending effect is dim and says NEXT until active.
func get_status_flags(turn_number: int) -> Dictionary:
	var rooted_turn: int = -1
	var debuff_turn: int = -1
	if card_instance != null:
		rooted_turn = card_instance.rooted_by_card_turn
		debuff_turn = card_instance.debuffed_no_win_turn
	return {
		"disabled": is_disabled,
		"rooted": turn_number >= 0 and rooted_turn == turn_number,
		"root_next": turn_number >= 0 and rooted_turn == turn_number + 1,
		"debuffed": turn_number >= 0 and debuff_turn == turn_number,
		"debuff_next": turn_number >= 0 and debuff_turn == turn_number + 1,
	}


func _prepare_status_effect_material(effect: Node3D) -> void:
	if effect == null:
		return
	var surface: MeshInstance3D = effect.get_node_or_null("Surface") as MeshInstance3D
	if surface == null:
		return
	var source: ShaderMaterial = surface.material_override as ShaderMaterial
	if source != null:
		# Separate instance: changing a status on one card must not tint all cards.
		surface.material_override = source.duplicate(true)


func _set_status_effect_strength(effect: Node3D, strength: float) -> void:
	if effect == null:
		return
	var surface: MeshInstance3D = effect.get_node_or_null("Surface") as MeshInstance3D
	if surface == null:
		return
	var mat: ShaderMaterial = surface.material_override as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("status_strength", strength)


func _play_status_effect_pulse(effect: Node3D) -> void:
	if effect == null:
		return
	effect.scale = Vector3(1.08, 1.0, 1.08)
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(effect, "scale", Vector3.ONE, 0.28)


func _update_status_badge_positions() -> void:
	# Arrange only the visible badges, so concurrent statuses remain legible.
	var badges: Array[Label3D] = []
	if disabled_label != null and disabled_label.visible:
		badges.append(disabled_label)
	if rooted_badge != null and rooted_effect != null and rooted_effect.visible:
		badges.append(rooted_badge)
	if debuffed_badge != null and debuffed_effect != null and debuffed_effect.visible:
		badges.append(debuffed_badge)
	for index: int in range(badges.size()):
		var label: Label3D = badges[index]
		label.position = Vector3(0.0, 0.17, -0.94 + 0.27 * float(index))


func refresh_card_status(
	turn_number: int,
	animate_change: bool = true
) -> void:
	_last_status_turn = turn_number
	if card_status_label == null:
		_build_card_status_label()

	var show: bool = card_instance != null and is_face_up and turn_number >= 0
	var status: Dictionary = get_status_flags(turn_number)
	var root_state: int = 2 if show and status["rooted"] else (1 if show and status["root_next"] else 0)
	var debuff_state: int = 2 if show and status["debuffed"] else (1 if show and status["debuff_next"] else 0)

	if rooted_effect != null:
		rooted_effect.visible = root_state > 0
		_set_status_effect_strength(rooted_effect, 1.0 if root_state == 2 else 0.42)
	if rooted_badge != null:
		rooted_badge.text = "ROOT" if root_state == 2 else "ROOT NEXT"
	if debuffed_effect != null:
		debuffed_effect.visible = debuff_state > 0
		_set_status_effect_strength(debuffed_effect, 1.0 if debuff_state == 2 else 0.42)
	if debuffed_badge != null:
		debuffed_badge.text = "DEBUFF" if debuff_state == 2 else "DEBUFF NEXT"

	if disabled_label != null:
		disabled_label.visible = show and is_disabled

	if animate_change and root_state > 0 and root_state != _displayed_root_state:
		_play_status_effect_pulse(rooted_effect)
	if animate_change and debuff_state > 0 and debuff_state != _displayed_debuff_state:
		_play_status_effect_pulse(debuffed_effect)
	_displayed_root_state = root_state
	_displayed_debuff_state = debuff_state
	_update_status_badge_positions()

	# Legacy fallback if the status scenes are not installed yet.
	var parts: Array[String] = []
	if show and is_disabled:
		parts.append("DISABLED")
	if root_state == 2:
		parts.append("ROOT")
	elif root_state == 1:
		parts.append("ROOT NEXT")
	if debuff_state == 2:
		parts.append("DEBUFF")
	elif debuff_state == 1:
		parts.append("DEBUFF NEXT")
	var combined: String = " + ".join(parts)
	var changed: bool = combined != displayed_card_status
	displayed_card_status = combined
	if card_status_label != null:
		card_status_label.text = combined
		card_status_label.visible = (
			show and (rooted_effect == null or debuffed_effect == null)
			and not combined.is_empty()
		)
		if animate_change and changed and card_status_label.visible:
			_play_card_status_pulse()


func _play_card_status_pulse() -> void:
	if card_status_label == null:
		return

	card_status_label.scale = Vector3.ONE * 1.45
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(
		card_status_label,
		"scale",
		Vector3.ONE,
		0.28
	)


func refresh_hero_status(_turn_number: int) -> void:
	# Compatibility hook. HeroCard3D overrides this.
	pass



func _create_card_material() -> void:
	# Sprite3D owns its texture/modulate. No StandardMaterial3D is needed.
	if card_art is Sprite3D:
		return
	if not (card_art is MeshInstance3D):
		return
	if card_material != null:
		return

	card_material = StandardMaterial3D.new()
	card_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	card_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	card_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	card_material.albedo_color = Color.WHITE
	card_material.use_fov_override = false

	# This material must actually be applied to CardArt.
	# Opponent hand cards are not registered in card_views, so the HUD alpha
	# compatibility pass does not apply a material for them. Without this line,
	# face-down opponent cards keep the scene's plain/white material.
	card_art.material_override = card_material


func _set_card_art_texture(texture: Texture2D) -> void:
	if not is_instance_valid(card_art):
		return

	if card_art is Sprite3D:
		var sprite: Sprite3D = card_art as Sprite3D
		# Art is NEVER scaled independently of the card. Size comes from pixel_size.
		sprite.scale = Vector3.ONE
		sprite.texture = texture
		if texture != null and sprite_fit_to_card:
			var image_size: Vector2 = texture.get_size()
			if image_size.x > 0.0 and image_size.y > 0.0:
				# Exactly 1.6 x 2.4 units when the image has a 2:3 aspect ratio.
				# For a mismatched ratio, fit within bounds without stretching/cropping.
				sprite.pixel_size = minf(
					sprite_max_width / image_size.x,
					sprite_max_height / image_size.y
				)
				if absf(image_size.x / image_size.y - sprite_max_width / sprite_max_height) > 0.002:
					push_warning("Card art aspect ratio differs from 2:3. It will fit inside 1.6 x 2.4 without distortion: %s" % texture.resource_path)
		return

	# Older MeshInstance3D scenes still work without losing their material.
	_create_card_material()
	if card_material != null:
		card_material.albedo_texture = texture


func _refresh_card_art_shape() -> void:
	if card_art == null:
		return

	# CardArt خودش هم front و هم back را نمایش می‌دهد.
	# CardBody نباید روی تصویر کارت قرار بگیرد.
	if card_body != null:
		card_body.visible = false

	card_art.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)



func setup(
	new_card_instance: CardInstance,
	new_home_transform: Transform3D,
	new_is_draggable: bool,
	start_face_up: bool = true
) -> void:
	card_instance = new_card_instance
	home_transform = new_home_transform
	is_draggable = new_is_draggable

	global_transform = home_transform

	_create_card_material()
	set_face_up(start_face_up)
	_refresh_card_art_shape()
	_refresh_gesture_override_label()
	refresh_card_status(-999, false)
	_apply_home_transform()
	_refresh_hand_mana_label()


func set_face_up(value: bool) -> void:
	is_face_up = value
	if shield_badge:
		shield_badge.visible = value and displayed_shield_count > 0

	if not value:
		_cancel_inspect_hold()

	if value:
		if (
			card_instance != null
			and card_instance.definition != null
			and card_instance.definition.front_texture != null
		):
			_set_card_art_texture(card_instance.definition.front_texture)
		else:
			_set_card_art_texture(null)
			push_warning("Card front texture is missing.")
	else:
		_set_card_art_texture(back_texture)

	_refresh_card_art_shape()
	_refresh_gesture_override_label()
	if _last_status_turn >= 0:
		refresh_card_status(_last_status_turn, false)
	else:
		if rooted_effect != null:
			rooted_effect.visible = false
		if debuffed_effect != null:
			debuffed_effect.visible = false
		if disabled_label != null:
			disabled_label.visible = false
	if not value and card_status_label != null:
		card_status_label.visible = false
	_apply_home_transform()
	_refresh_hand_mana_label()

func refresh_front_visual() -> void:
	if not is_face_up:
		return

	if (
		card_instance != null
		and card_instance.definition != null
		and card_instance.definition.front_texture != null
	):
		_set_card_art_texture(card_instance.definition.front_texture)

	_refresh_card_art_shape()
	_refresh_gesture_override_label()
	_refresh_hand_mana_label()

func refresh_gesture_override_label() -> void:
	_refresh_gesture_override_label()


func _refresh_gesture_override_label() -> void:
	if card_name == null:
		return

	if card_instance == null or not is_face_up:
		card_name.visible = false
		return

	var gesture: CardGesture.Type = card_instance.get_gesture()

	if gesture not in [
		CardGesture.Type.ROCK,
		CardGesture.Type.PAPER,
		CardGesture.Type.SCISSORS
	]:
		card_name.visible = false
		return

	# Normal cards only show type text when a Rush/type override exists.
	# HeroCard3D overrides this and uses the physical HeroTypeIcon node.
	if not card_instance.has_gesture_override():
		card_name.visible = false
		return

	card_name.text = CardGesture.Type.keys()[gesture]
	card_name.font_size = 11
	card_name.outline_size = 4
	card_name.modulate = Color.WHITE
	card_name.visible = true



# Animate only the artwork so hit testing, drag and hand layout always use
# the same authoritative transform, including on touch devices.
var _deal_motion: Tween
var _art_home: Transform3D

func stop_deal() -> void:
	if _deal_motion and _deal_motion.is_valid():
		_deal_motion.kill()
		card_art.transform = _art_home

func spin_hand(entering: bool, delay: float, duration := 0.33) -> void:
	stop_deal()
	_art_home = card_art.transform
	_deal_motion = create_tween()
	var direction := 1.0 if is_face_up else -1.0
	var pose := func(t: float):
		var spin := -direction*t*((1.45 if entering else 0.82) + (0.24 if DuelFX.exaggerated else 0.0))
		var basis_at := Basis(Vector3.UP,spin)*_art_home.basis
		var offset := Vector3(direction*t*1.65,0.52*sin(PI*t),direction*t*0.75)
		if DuelFX.exaggerated:
			offset.y += sin(PI*t)*0.10
			basis_at = Basis(Vector3.RIGHT,0.14*sin(PI*t))*basis_at
		card_art.transform = Transform3D(basis_at.scaled(Vector3.ONE*(1.0-0.68*t)),_art_home.origin+offset)
	pose.call(1.0 if entering else 0.0)
	_deal_motion.tween_callback(func():
		if is_visible_in_tree():
			DuelFX.world("deal" if entering else "discard", global_position, self)
	).set_delay(delay)
	_deal_motion.tween_method(pose,1.0 if entering else 0.0,0.0 if entering else 1.0,duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if entering else Tween.EASE_IN)

func spin_play(duration: float) -> void:
	stop_deal()
	_art_home = card_art.transform
	_deal_motion = create_tween()
	var pose := func(t: float):
		card_art.transform = Transform3D(Basis(Vector3.UP,(0.59 if DuelFX.exaggerated else 0.48)*sin(t*PI))*_art_home.basis,_art_home.origin)
	_deal_motion.tween_method(pose,0.0,1.0,maxf(duration,0.1))

func move_home(
	new_home_transform: Transform3D
) -> void:
	home_transform = new_home_transform
	_apply_home_transform()


func return_home() -> void:
	_apply_home_transform()


func set_keep_selected(value: bool) -> void:
	keep_selected = value
	_apply_home_transform()


func _apply_home_transform() -> void:
	# Always restore the authoritative home transform first. This prevents the
	# hand scale from accumulating when move_home()/return_home() run repeatedly.
	global_transform = home_transform

	# Only the local player's hand cards are draggable. Enlarge those cards while
	# they are actually in HAND; board cards and the opponent hand are untouched.
	if (
		card_instance != null
		and card_instance.zone == CardZone.Type.HAND
		and is_draggable
	):
		scale *= HAND_CARD_SCALE

		# Move the whole local hand card downward relative to the active camera,
		# so the result is visually down on screen regardless of board rotation.
		var active_camera := get_viewport().get_camera_3d()
		if active_camera != null:
			var screen_up_world := active_camera.global_transform.basis.y.normalized()
			global_position -= screen_up_world * HAND_CARD_SCREEN_DOWN

	if (
		keep_selected
		and card_instance != null
		and card_instance.zone == CardZone.Type.HAND
	):
		global_position += Vector3.UP * KEEP_RAISE_HEIGHT

	_refresh_hand_mana_label()


func _input_event(
	_camera: Node,
	event: InputEvent,
	_event_position: Vector3,
	_normal: Vector3,
	_shape_index: int
) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_inspect_hold(event.position)

			if is_draggable:
				drag_requested.emit(
					self,
					event.position
				)
		else:
			_cancel_inspect_hold()

	elif event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return

		if event.pressed:
			_begin_inspect_hold(event.position)

			if is_draggable:
				drag_requested.emit(
					self,
					event.position
				)
		else:
			_cancel_inspect_hold()


func _input(event: InputEvent) -> void:
	if not _inspect_press_active:
		return

	if event is InputEventScreenDrag:
		_cancel_inspect_if_moved(event.position)

	elif event is InputEventMouseMotion:
		_cancel_inspect_if_moved(event.position)

	elif event is InputEventScreenTouch:
		if not event.pressed:
			_cancel_inspect_hold()

	elif event is InputEventMouseButton:
		if (
			event.button_index == MOUSE_BUTTON_LEFT
			and not event.pressed
		):
			_cancel_inspect_hold()


func _begin_inspect_hold(
	screen_position: Vector2
) -> void:
	# Never reveal information for a face-down card.
	if not is_face_up:
		return

	if card_instance == null:
		return

	if card_instance.definition == null:
		return

	_inspect_press_active = true
	_inspect_press_position = screen_position
	_inspect_press_serial += 1

	var current_serial: int = _inspect_press_serial
	_wait_for_inspect_hold(current_serial)


func _wait_for_inspect_hold(
	serial: int
) -> void:
	await get_tree().create_timer(
		inspect_hold_time
	).timeout

	if not _inspect_press_active:
		return

	if serial != _inspect_press_serial:
		return

	if not is_face_up:
		_cancel_inspect_hold()
		return

	_inspect_press_active = false
	_inspect_press_serial += 1

	inspect_requested.emit(self)


func _cancel_inspect_if_moved(
	screen_position: Vector2
) -> void:
	if (
		screen_position.distance_to(
			_inspect_press_position
		)
		> inspect_move_cancel_distance
	):
		_cancel_inspect_hold()


func _cancel_inspect_hold() -> void:
	if not _inspect_press_active:
		return

	_inspect_press_active = false
	_inspect_press_serial += 1


func _prepare_disabled_card_effect() -> void:
	if disabled_card == null:
		return

	var source_material := disabled_card.material_override as ShaderMaterial
	if source_material != null:
		disabled_card_material = source_material.duplicate(true) as ShaderMaterial
		disabled_card.material_override = disabled_card_material
		disabled_card_material.set_shader_parameter(
			"effect_decay",
			DISABLED_EFFECT_IDLE_DECAY
		)

	#disabled_card.scale = Vector3.ONE


func _set_disabled_effect_decay(value: float) -> void:
	if disabled_card_material == null:
		return

	disabled_card_material.set_shader_parameter(
		"effect_decay",
		value
	)


func _play_disabled_hit_effect() -> float:
	if disabled_card == null:
		return 0.0

	if is_instance_valid(disabled_effect_tween):
		disabled_effect_tween.kill()

	disabled_card.visible = true
	#disabled_card.scale = Vector3.ONE
	_set_disabled_effect_decay(DISABLED_EFFECT_START_DECAY)

	disabled_effect_tween = create_tween()
	disabled_effect_tween.set_trans(Tween.TRANS_QUAD)
	disabled_effect_tween.set_ease(Tween.EASE_OUT)

	disabled_effect_tween.tween_method(
		_set_disabled_effect_decay,
		DISABLED_EFFECT_START_DECAY,
		DISABLED_EFFECT_FLASH_DECAY,
		DISABLED_EFFECT_REVEAL_TIME
	)
	disabled_effect_tween.parallel().tween_property(
		disabled_card,
		"scale",
		DISABLED_EFFECT_PULSE_SCALE,
		DISABLED_EFFECT_REVEAL_TIME
	)

	disabled_effect_tween.tween_method(
		_set_disabled_effect_decay,
		DISABLED_EFFECT_FLASH_DECAY,
		DISABLED_EFFECT_IDLE_DECAY,
		DISABLED_EFFECT_SETTLE_TIME
	)
	disabled_effect_tween.parallel().tween_property(
		disabled_card,
		"scale",
		Vector3.ONE,
		DISABLED_EFFECT_SETTLE_TIME
	)

	return (
		DISABLED_EFFECT_REVEAL_TIME
		+ DISABLED_EFFECT_SETTLE_TIME
	)


func set_disabled(
	value: bool,
	animate_change: bool = true
) -> float:
	var was_disabled: bool = is_disabled
	is_disabled = value

	# Keep the persistent disabled overlay visible for as long as the card
	# remains disabled. The one-shot pulse is played only on the transition.
	disabled_card.visible = value
	if disabled_label != null:
		disabled_label.visible = value and is_face_up
	_update_status_badge_positions()
	input_ray_pickable = true

	if not value:
		if is_instance_valid(disabled_effect_tween):
			disabled_effect_tween.kill()
		#disabled_card.scale = Vector3.ONE
		_set_disabled_effect_decay(DISABLED_EFFECT_IDLE_DECAY)
		return 0.0

	var became_disabled: bool = value and not was_disabled
	if became_disabled and animate_change:
		return _play_disabled_hit_effect()

	_set_disabled_effect_decay(DISABLED_EFFECT_IDLE_DECAY)
	return 0.0


const ShieldVisual = preload("res://game/vfx/shield_badge.gd")

func set_shield_count(new_count: int, animate_change := true) -> void:
	displayed_shield_count = maxi(0, new_count)
	if shield_badge and shield_count_label:
		ShieldVisual.update(shield_badge, shield_count_label, displayed_shield_count if is_face_up else 0, animate_change)


# Rush unused-mana penalty presentation. The card rises out of the current
# hand and fades before MatchController rebuilds the next-turn hand.
func play_rush_penalty_remove(
	raise_height: float = 0.55,
	duration: float = 0.55
) -> float:
	is_draggable = false
	input_ray_pickable = false
	_cancel_inspect_hold()

	DuelFX.world("lose", global_position, self)
	# Preserve fading for both 3D sprite and legacy quad materials.
	var sprite: Sprite3D = card_art as Sprite3D
	if sprite == null:
		_create_card_material()
		if card_material == null:
			return 0.0

	disabled_card.visible = false
	if rooted_effect != null:
		rooted_effect.visible = false
	if debuffed_effect != null:
		debuffed_effect.visible = false
	if disabled_label != null:
		disabled_label.visible = false
	shield_badge.visible = false

	var target_position: Vector3 = global_position + Vector3.UP * raise_height
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)

	tween.tween_property(self, "global_position", target_position, duration)
	tween.tween_property(self, "scale", scale * 0.86, duration)

	if sprite != null:
		# Rush removal needs gradual alpha blending. Card art normally uses
		# alpha cut for reliable depth ordering on the board.
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		var sprite_color: Color = sprite.modulate
		sprite_color.a = 1.0
		sprite.modulate = sprite_color
		var faded_color: Color = sprite_color
		faded_color.a = 0.0
		tween.tween_property(sprite, "modulate", faded_color, duration)
	else:
		card_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var start_color: Color = card_material.albedo_color
		start_color.a = 1.0
		card_material.albedo_color = start_color
		var end_color: Color = start_color
		end_color.a = 0.0
		tween.tween_property(card_material, "albedo_color", end_color, duration)

	return duration


var _manual_showcase_running: bool = false

func play_manual_showcase() -> void:
	if _manual_showcase_running or not is_inside_tree() or not is_face_up:
		return

	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return

	_manual_showcase_running = true
	var original: Transform3D = global_transform

	var cam_basis: Basis = cam.global_transform.basis
	var target_basis := Basis(
		cam_basis.x.normalized(),
		cam_basis.z.normalized(),
		-cam_basis.y.normalized()
	).scaled(Vector3.ONE * 0.95)

	var target := Transform3D(
		target_basis,
		cam.global_position - cam_basis.z.normalized() * 4.0
	)

	var tween_in := create_tween()
	tween_in.tween_property(
		self, "global_transform", target, 0.30
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	await tween_in.finished
	await get_tree().create_timer(0.65).timeout

	if not is_inside_tree():
		return

	var tween_out := create_tween()
	tween_out.tween_property(
		self, "global_transform", original, 0.25
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	await tween_out.finished
	_manual_showcase_running = false
