class_name ManaPool3D
extends Node3D


@export_category("Mana Spend VFX")
@export var mana_fly_scene: PackedScene

@export_range(0.01, 0.5, 0.01)
var pop_time: float = 0.10

@export_range(0.05, 1.0, 0.01)
var fly_time: float = 0.28

@export_range(0.0, 0.5, 0.01)
var delay_between_mana: float = 0.06


var controller: MatchController3D

@onready var mana_icons: Array[ManaOrb3D] = [
	$Mana_scene1,
	$Mana_scene2,
	$Mana_scene3,
	$Mana_scene4,
	$Mana_scene5,
	$Mana_scene6,
	$Mana_scene7,
	$Mana_scene8,
	$Mana_scene9,
	$Mana_scene10
]


var last_current_mana: int = -1
var last_mana_capacity: int = -1

var spend_animation_running: bool = false


var remaining := Label3D.new()


func _ready() -> void:
	remaining.name = "RemainingMana"
	remaining.position = mana_icons[0].position + Vector3(-0.5, 0.1, 0)
	remaining.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	remaining.font = preload("res://ui/menu/menu_skin.gd").FONT
	remaining.font_size = 52
	remaining.pixel_size = 0.006
	remaining.modulate = Color("bcf9ff")
	remaining.outline_modulate = Color("071328")
	remaining.outline_size = 12
	remaining.no_depth_test = true
	add_child(remaining)
	add_to_group(&"mana_pool_3d")
	controller = get_tree().get_first_node_in_group(
		&"match_controller"
	) as MatchController3D


func _process(_delta: float) -> void:
	if not is_instance_valid(controller):
		controller = get_tree().get_first_node_in_group(
			&"match_controller"
		) as MatchController3D
		return

	if controller.state == null:
		visible = false
		return

	var player: PlayerState = controller.state.get_player(
		controller.local_player_id
	)

	if player == null:
		visible = false
		return

	visible = true
	remaining.text = preload("res://ui/menu/menu_skin.gd").digits(player.current_mana)

	# خیلی مهم:
	# وقتی انیمیشن مصرف مانا در حال پخش است،
	# اجازه نده State همه ماناها را یک‌دفعه خاموش کند.
	if spend_animation_running:
		return

	var current_mana: int = player.current_mana
	var mana_capacity: int = player.mana_capacity

	if (
		current_mana == last_current_mana
		and mana_capacity == last_mana_capacity
	):
		return

	last_current_mana = current_mana
	last_mana_capacity = mana_capacity

	_refresh_mana(
		current_mana,
		mana_capacity
	)


func _refresh_mana(
	current_mana: int,
	mana_capacity: int
) -> void:
	current_mana = clampi(
		current_mana,
		0,
		mana_icons.size()
	)

	mana_capacity = clampi(
		mana_capacity,
		0,
		mana_icons.size()
	)

	for index: int in range(mana_icons.size()):
		var mana: ManaOrb3D = mana_icons[index]

		# بیشتر از ظرفیت فعلی اصلاً دیده نشود.
		if index >= mana_capacity:
			mana.visible = false
			continue

		# داخل ظرفیت همیشه وجود داشته باشد.
		mana.visible = true

		# مصرف‌شده‌ها Empty می‌شوند، نه Hidden.
		mana.set_filled(
			index < current_mana
		)


# =========================================================
# MANA SPEND VFX
# =========================================================

func play_spend_effect(
	source_position: Vector3,
	mana_before: int,
	mana_after: int
) -> void:
	if mana_after >= mana_before:
		return

	if spend_animation_running:
		return

	spend_animation_running = true

	var capacity: int = last_mana_capacity

	if capacity < 0:
		capacity = mana_icons.size()

	# اول مطمئن شو مانا هنوز در حالت قبل از مصرف دیده می‌شود.
	last_current_mana = mana_before

	_refresh_mana(
		mana_before,
		capacity
	)

	var amount_spent: int = (
		mana_before - mana_after
	)

	for step: int in range(amount_spent):
		var target_index: int = (
			mana_before - 1 - step
		)

		if target_index < 0:
			break

		if target_index >= mana_icons.size():
			continue

		await _fly_one_mana(
			source_position,
			target_index
		)

		if delay_between_mana > 0.0:
			await get_tree().create_timer(
				delay_between_mana
			).timeout

	last_current_mana = mana_after

	_refresh_mana(
		mana_after,
		capacity
	)

	spend_animation_running = false


func _fly_one_mana(
	source_position: Vector3,
	target_index: int
) -> void:
	if (
		target_index < 0
		or target_index >= mana_icons.size()
	):
		return

	var target_mana: ManaOrb3D = \
		mana_icons[target_index]
	DuelFX.world("mana", target_mana.global_position)

	# اگر هنوز Scene افکت نساختی،
	# سیستم همچنان کار می‌کند و فقط مانا خالی می‌شود.
	if mana_fly_scene == null:
		target_mana.set_filled(false)
		return

	var flying_mana := \
		mana_fly_scene.instantiate() as Node3D

	if flying_mana == null:
		target_mana.set_filled(false)
		return

	get_tree().current_scene.add_child(
		flying_mana
	)

	flying_mana.global_position = \
		source_position

	var target_position: Vector3 = \
		target_mana.global_position


	# -----------------------------
	# مرحله اول: بیرون آمدن از کارت
	# -----------------------------

	var pop_direction: Vector3 = Vector3.UP

	var camera := get_viewport().get_camera_3d()

	if camera != null:
		pop_direction = (
			camera.global_transform.basis.y.normalized()
		)

	var pop_position: Vector3 = (
		source_position
		+ pop_direction * 0.18
	)

	var pop_tween := create_tween()

	pop_tween.tween_property(
		flying_mana,
		"global_position",
		pop_position,
		pop_time
	).set_trans(
		Tween.TRANS_BACK
	).set_ease(
		Tween.EASE_OUT
	)

	await pop_tween.finished


	# -----------------------------
	# مرحله دوم: حرکت به سمت Mana
	# -----------------------------

	var fly_tween := create_tween()

	fly_tween.tween_property(
		flying_mana,
		"global_position",
		target_position,
		fly_time
	).set_trans(
		Tween.TRANS_QUAD
	).set_ease(
		Tween.EASE_IN
	)

	await fly_tween.finished


	# دقیقاً لحظه برخورد، این Mana خالی می‌شود.
	target_mana.set_filled(false)

	flying_mana.queue_free()
