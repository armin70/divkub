class_name CardPlace3D
extends Area3D


enum Kind {
	PLAYER_BOARD,
	DEALER,
	HAND
}


@export var kind: Kind = Kind.PLAYER_BOARD
@export_range(0, 2, 1) var owner_id: int = 0
@export var logical_id: int = -1


@onready var card_anchor: Marker3D = $CardAnchor
@onready var slot_mesh: MeshInstance3D = $SlotMesh

enum HighlightKind {
	NORMAL,
	VALID_COVER,
	INVALID_COVER
}


var slot_mesh_home_transform: Transform3D = Transform3D.IDENTITY
var glow := ShaderMaterial.new()
var invalid_flash_tween: Tween

func _ready() -> void:
	input_ray_pickable = false
	slot_mesh_home_transform = slot_mesh.transform
	slot_mesh.hide()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.8, 2.6)
	slot_mesh.mesh = plane
	glow.shader = preload("res://game/table/slot_glow.gdshader")
	glow.render_priority = 20
	slot_mesh.material_override = glow
	slot_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _set_highlight_material(kind: HighlightKind) -> void:
	if invalid_flash_tween and invalid_flash_tween.is_valid():
		invalid_flash_tween.kill()
	glow.set_shader_parameter("tint", [Color("27dfeb"), Color("ffb52b"), Color("ff454f")][kind])
	glow.set_shader_parameter("opacity", 1.0)
	glow.set_shader_parameter("exaggerated", get_node("/root/DuelFX").exaggerated)


func show_drop_highlight(
	world_transform: Transform3D,
	highlight_kind: HighlightKind = HighlightKind.NORMAL
) -> void:
	if slot_mesh == null:
		return

	var highlight_transform: Transform3D = world_transform
	highlight_transform.origin += Vector3.UP * 0.018

	_set_highlight_material(highlight_kind)
	slot_mesh.global_transform = highlight_transform
	slot_mesh.visible = true


func flash_invalid_drop(
	world_transform: Transform3D,
	duration: float = 0.22
) -> void:
	if slot_mesh == null:
		return

	if invalid_flash_tween != null:
		if invalid_flash_tween.is_valid():
			invalid_flash_tween.kill()

	show_drop_highlight(
		world_transform,
		HighlightKind.INVALID_COVER
	)

	slot_mesh.scale = Vector3.ONE
	invalid_flash_tween = create_tween()
	invalid_flash_tween.tween_property(
		slot_mesh,
		"scale",
		Vector3(1.10, 1.0, 1.10),
		0.06
	).set_trans(
		Tween.TRANS_BACK
	).set_ease(
		Tween.EASE_OUT
	)

	invalid_flash_tween.tween_property(
		slot_mesh,
		"scale",
		Vector3.ONE,
		0.07
	)

	invalid_flash_tween.tween_interval(
		maxf(0.0, duration - 0.17)
	)

	invalid_flash_tween.tween_property(glow, "shader_parameter/opacity", 0.0, 0.06)

	invalid_flash_tween.tween_callback(
		hide_drop_highlight
	)


func hide_drop_highlight() -> void:
	if slot_mesh == null:
		return

	slot_mesh.visible = false
	slot_mesh.scale = Vector3.ONE
	slot_mesh.transform = slot_mesh_home_transform
