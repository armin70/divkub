class_name HeroCard3D
extends Area3D


signal drag_requested(
	card_view,
	screen_position: Vector2
)

signal inspect_requested(
	card_view
)


@export_category("Hero Texture")
@export var back_texture: Texture2D


@export_category("Hero Art Stretch")
@export_range(0.50, 2.00, 0.01)
var rostam_art_width: float = 1.15

@export_range(0.50, 2.00, 0.01)
var rostam_art_height: float = 1.00


@export_category("Hero HP Offset")
@export var rostam_hp_offset: Vector3 = Vector3.ZERO
@export var tahmineh_hp_offset: Vector3 = Vector3.ZERO
@export var afrasiab_hp_offset: Vector3 = Vector3.ZERO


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
var keep_selected: bool = false


# Root rotation/scale exactly as authored in hero_card_3d.tscn.
var _authored_root_basis: Basis = Basis.IDENTITY
var _card_art_base_scale: Vector3 = Vector3.ONE
var _hero_hp_base_position: Vector3 = Vector3.ZERO


@onready var card_art: Node3D = \
	get_node_or_null("CardArt") as Node3D

@onready var hero_hp_label: Label3D = \
	get_node_or_null("HeroHPLabel") as Label3D

@onready var hero_type_icon: Sprite3D = \
	get_node_or_null("HeroTypeIcon") as Sprite3D

@onready var hero_status_label: Label3D = \
	get_node_or_null("HeroStatusLabel") as Label3D

@onready var disabled_card: Node3D = \
	get_node_or_null("Disabled_card") as Node3D

@onready var shield_badge: Node3D = \
	get_node_or_null("ShieldBadge") as Node3D

@onready var shield_count_label: Label3D = \
	get_node_or_null("ShieldBadge/ShieldCount") as Label3D


const HERO_TYPE_ROCK: Texture2D = preload(
	"res://assets/hero_type_icons/rock.png"
)

const HERO_TYPE_PAPER: Texture2D = preload(
	"res://assets/hero_type_icons/paper.png"
)

const HERO_TYPE_SCISSORS: Texture2D = preload(
	"res://assets/hero_type_icons/scissors.png"
)


var _scene_front_texture: Texture2D
var _mesh_art_material: StandardMaterial3D

var _inspect_press_active: bool = false
var _inspect_press_position: Vector2 = Vector2.ZERO
var _inspect_press_serial: int = 0


func _ready() -> void:
	# Preserve the exact root scale/rotation authored in the Hero scene.
	_authored_root_basis = transform.basis

	if card_art != null:
		_card_art_base_scale = card_art.scale
		if card_art is Sprite3D:
			# This is the image assigned to CardArt in the individual scene.
			_scene_front_texture = (card_art as Sprite3D).texture

	collision_layer = 1
	collision_mask = 0
	input_ray_pickable = true

	if hero_hp_label != null:
		hero_hp_label.font = preload("res://ui/menu/menu_skin.gd").FONT
		_hero_hp_base_position = hero_hp_label.position
		hero_hp_label.visible = false

	if hero_type_icon != null:
		hero_type_icon.visible = false
		hero_type_icon.cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if hero_status_label != null:
		hero_status_label.visible = false
		hero_status_label.position = Vector3(0,0.20,0.85)
		hero_status_label.rotation.x = -PI/2
		hero_status_label.font = preload("res://ui/menu/fonts/Lalezar-Regular.ttf")
		hero_status_label.font_size = 42
		hero_status_label.pixel_size = 0.004
		hero_status_label.outline_size = 12
		hero_status_label.modulate = Color("b8faff")

	if disabled_card != null:
		disabled_card.visible = false

	if shield_badge != null:
		ShieldVisual.setup(shield_badge, shield_count_label)
		shield_badge.visible = false

	_prepare_mesh_art_material()


func setup(
	new_card_instance: CardInstance,
	new_home_transform: Transform3D,
	new_is_draggable: bool,
	start_face_up: bool = true
) -> void:
	card_instance = new_card_instance
	home_transform = new_home_transform
	is_draggable = new_is_draggable

	_apply_home_transform()
	set_face_up(start_face_up)

	_refresh_hero_hp_visual()
	_refresh_gesture_override_label()


func move_home(
	new_home_transform: Transform3D
) -> void:
	home_transform = new_home_transform
	_apply_home_transform()


func return_home() -> void:
	_apply_home_transform()


func set_keep_selected(value: bool) -> void:
	# Compatibility with the current controller.
	# Hero cards normally never live in the hand.
	keep_selected = value


func _apply_home_transform() -> void:
	# Board provides position/rotation only.
	# Scene provides Hero size and root-relative rotation/scale.
	var board_basis: Basis = \
		home_transform.basis.orthonormalized()

	global_transform = Transform3D(
		board_basis * _authored_root_basis,
		home_transform.origin
	)


func set_face_up(value: bool) -> void:
	is_face_up = value
	if shield_badge:
		shield_badge.visible = value and displayed_shield_count > 0

	if not value:
		if card_art != null:
			card_art.scale = _card_art_base_scale

		_cancel_inspect_hold()
		if back_texture != null:
			_set_card_art_texture(back_texture)
			card_art.visible = true
		elif card_art is Sprite3D:
			# Do not accidentally show the hero face to the opponent.
			card_art.visible = false

		if hero_hp_label != null:
			hero_hp_label.visible = false

		if hero_type_icon != null:
			hero_type_icon.visible = false

		if hero_status_label != null:
			hero_status_label.visible = false

		return

	_set_front_texture()
	_refresh_hero_hp_visual()
	_refresh_gesture_override_label()


func refresh_front_visual() -> void:
	if not is_face_up:
		return

	_set_front_texture()
	_refresh_hero_hp_visual()
	_refresh_gesture_override_label()


func _set_front_texture() -> void:
	if card_art == null:
		return

	if card_art is Sprite3D:
		# Restore the artwork saved from CardArt in _ready().
		# Never replace the scene's picture with CardDefinition.front_texture.
		var sprite: Sprite3D = card_art as Sprite3D
		sprite.texture = _scene_front_texture
		sprite.visible = _scene_front_texture != null
		sprite.scale = _card_art_base_scale
		return

	# Old MeshInstance3D hero scenes can still use their resource artwork.
	if card_instance != null and card_instance.definition != null:
		_set_card_art_texture(card_instance.definition.front_texture)


func _prepare_mesh_art_material() -> void:
	if not (card_art is MeshInstance3D):
		return

	var mesh_art := card_art as MeshInstance3D

	var source_material := \
		mesh_art.material_override as StandardMaterial3D

	if source_material != null:
		_mesh_art_material = \
			source_material.duplicate(true) as StandardMaterial3D
	else:
		_mesh_art_material = StandardMaterial3D.new()
		_mesh_art_material.shading_mode = \
			BaseMaterial3D.SHADING_MODE_UNSHADED
		_mesh_art_material.cull_mode = \
			BaseMaterial3D.CULL_DISABLED
		_mesh_art_material.transparency = \
			BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_mesh_art_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	mesh_art.material_override = _mesh_art_material


func _set_card_art_texture(texture: Texture2D) -> void:
	if card_art == null:
		return

	# Preferred Hero setup: CardArt is Sprite3D.
	# Texture aspect ratio stays native and the Scene controls size entirely.
	if card_art is Sprite3D:
		var sprite := card_art as Sprite3D
		sprite.texture = texture
		return

	# Compatibility with a MeshInstance3D CardArt.
	# Only the material texture changes here.
	# Position, rotation, scale and QuadMesh size are NEVER modified.
	if card_art is MeshInstance3D:
		if _mesh_art_material == null:
			_prepare_mesh_art_material()

		if _mesh_art_material != null:
			_mesh_art_material.albedo_texture = texture


func refresh_gesture_override_label() -> void:
	_refresh_gesture_override_label()


func _refresh_gesture_override_label() -> void:
	if hero_type_icon == null:
		return

	if (
		card_instance == null
		or not card_instance.is_hero()
		or not is_face_up
	):
		hero_type_icon.visible = false
		return

	var texture: Texture2D = \
		_hero_type_texture(
			card_instance.get_gesture()
		)

	if texture == null:
		hero_type_icon.visible = false
		return

	# Only Texture changes. Scene owns transform and size.
	hero_type_icon.texture = texture
	hero_type_icon.visible = true


func _hero_type_texture(
	gesture: CardGesture.Type
) -> Texture2D:
	match gesture:
		CardGesture.Type.ROCK:
			return HERO_TYPE_ROCK

		CardGesture.Type.PAPER:
			return HERO_TYPE_PAPER

		CardGesture.Type.SCISSORS:
			return HERO_TYPE_SCISSORS

	return null


func _apply_hero_hp_offset() -> void:
	if hero_hp_label == null:
		return

	var offset: Vector3 = Vector3.ZERO

	if card_instance != null:
		var hero_definition: HeroDefinition = \
			card_instance.get_hero_definition()

		if hero_definition != null:
			match hero_definition.hero_kind:
				HeroDefinition.HeroKind.ROSTAM:
					offset = rostam_hp_offset

				HeroDefinition.HeroKind.TAHMINEH:
					offset = tahmineh_hp_offset

				HeroDefinition.HeroKind.AFRASIAB:
					offset = afrasiab_hp_offset

	hero_hp_label.position = (
		_hero_hp_base_position
		+ offset
	)


func _refresh_hero_hp_visual() -> void:
	if hero_hp_label == null:
		return

	if (
		card_instance == null
		or not card_instance.is_hero()
		or not is_face_up
	):
		hero_hp_label.visible = false
		return

	_apply_hero_hp_offset()

	# Only text changes. Scene owns font/rotation/scale/pixel size.
	# Position is the authored Scene position plus the selected Hero offset.
	hero_hp_label.text = preload("res://ui/menu/menu_skin.gd").digits(
		maxi(0, card_instance.hero_health)
	)

	hero_hp_label.visible = true


func refresh_hero_status(
	turn_number: int
) -> void:
	_refresh_hero_hp_visual()
	_refresh_gesture_override_label()

	if hero_status_label == null:
		return

	if (
		card_instance == null
		or not card_instance.is_hero()
		or not is_face_up
	):
		hero_status_label.visible = false
		return

	var parts: Array[String] = []

	if card_instance.is_hero_furious(
		turn_number
	):
		parts.append("خشم ×۲")

	if card_instance.is_hero_sleeping(
		turn_number
	):
		parts.append("خواب")

	if card_instance.is_hero_rooted(
		turn_number
	):
		parts.append("ثابت")

	if card_instance.is_hero_type_locked(
		turn_number
	):
		parts.append("قفل نوع")

	if card_instance.is_hero_afrasiab_active(
		turn_number
	):
		parts.append("تلهٔ سم")

	hero_status_label.text = \
		" | ".join(parts)

	hero_status_label.visible = \
		not parts.is_empty()


func refresh_card_status(
	_turn_number: int,
	_animate_change: bool = true
) -> void:
	# Normal-card UI does not belong to HeroCard3D.
	# This exists only so the current controller can call the same method safely.
	pass


func set_disabled(
	value: bool,
	_animate_change: bool = true
) -> float:
	is_disabled = value

	if disabled_card != null:
		disabled_card.visible = value

	input_ray_pickable = true
	return 0.0


var displayed_shield_count := 0
const ShieldVisual = preload("res://game/vfx/shield_badge.gd")

func set_shield_count(new_count: int, animate_change := true) -> void:
	displayed_shield_count = maxi(0, new_count)
	if shield_badge and shield_count_label:
		ShieldVisual.update(shield_badge, shield_count_label, displayed_shield_count if is_face_up else 0, animate_change)


func play_rush_penalty_remove(
	_raise_height: float = 0.55,
	_duration: float = 0.55
) -> float:
	# Hero cards are not normal Rush hand cards.
	return 0.0


func _input_event(
	_camera: Node,
	event: InputEvent,
	_event_position: Vector3,
	_normal: Vector3,
	_shape_index: int
) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_inspect_hold(
				event.position
			)

			if is_draggable:
				drag_requested.emit(
					self,
					event.position
				)
		else:
			_cancel_inspect_hold()

	elif event is InputEventMouseButton:
		if (
			event.button_index
			!= MOUSE_BUTTON_LEFT
		):
			return

		if event.pressed:
			_begin_inspect_hold(
				event.position
			)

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
		_cancel_inspect_if_moved(
			event.position
		)

	elif event is InputEventMouseMotion:
		_cancel_inspect_if_moved(
			event.position
		)

	elif event is InputEventScreenTouch:
		if not event.pressed:
			_cancel_inspect_hold()

	elif event is InputEventMouseButton:
		if (
			event.button_index
			== MOUSE_BUTTON_LEFT
			and not event.pressed
		):
			_cancel_inspect_hold()


func _begin_inspect_hold(
	screen_position: Vector2
) -> void:
	if not is_face_up:
		return

	if card_instance == null:
		return

	if card_instance.definition == null:
		return

	_inspect_press_active = true
	_inspect_press_position = \
		screen_position

	_inspect_press_serial += 1

	var serial: int = \
		_inspect_press_serial

	_wait_for_inspect_hold(
		serial
	)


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

	# A long press on ANY visible Hero opens its skill list.
	# Other card types keep their original inspect flow.
	if card_instance != null and card_instance.is_hero():
		_open_first_ability_popup()
	else:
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


# Hero ability inspection is available in every match mode, not only tutorial.
# This uses the existing 0.45s hold detection above (mouse + touch).
const FIRST_ABILITY_POPUP_PATH: String = "res://game/ui/hero_first_ability_popup.gd"

func _open_first_ability_popup() -> void:
	if card_instance == null or not card_instance.is_hero() or not is_face_up:
		return
	var window_root: Window = get_tree().root
	var popup: CanvasLayer = window_root.get_node_or_null(
		"HeroFirstAbilityPopup"
	) as CanvasLayer
	if popup == null:
		var popup_script: Script = load(FIRST_ABILITY_POPUP_PATH) as Script
		if popup_script == null or not popup_script.can_instantiate():
			push_error("Unable to load HeroFirstAbilityPopup script")
			return
		popup = popup_script.new() as CanvasLayer
		if popup == null:
			push_error("Unable to load HeroFirstAbilityPopup")
			return
		popup.name = "HeroFirstAbilityPopup"
		window_root.add_child(popup)
	popup.call("show_hero", card_instance, self)
