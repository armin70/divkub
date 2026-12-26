extends CanvasLayer

const CARD_ALPHA_SHADER: Shader = preload(
	"res://game/ui/fixed_card_alpha.gdshader"
)

const HAND_SCALE_MULTIPLIER: float = 2
const HAND_SCREEN_DOWN_WORLD: float = -1.5

var _controller: Node

var _hand_layout_applied: bool = false
var _hand_origin: Node3D


var _card_alpha_materials: Dictionary = {}




func _process(_delta: float) -> void:
	_resolve_match_nodes()

	if not is_instance_valid(_controller):
		return

	_apply_hand_layout_once()
	_refresh_card_alpha_fix()
	
func _resolve_match_nodes() -> void:
	if is_instance_valid(_controller):
		return

	_controller = get_tree().get_first_node_in_group(&"match_controller")

	_hand_layout_applied = false
	_hand_origin = null
	_card_alpha_materials.clear()

func _apply_hand_layout_once() -> void:
	if _hand_layout_applied:
		return
	if not is_instance_valid(_controller):
		return

	var layout_variant: Variant = _controller.get("game_layout")
	if not (layout_variant is Node):
		return
	var layout := layout_variant as Node

	var hand_variant: Variant = layout.get("player_hand_origin")
	if not (hand_variant is Node3D):
		return
	_hand_origin = hand_variant as Node3D

	# Slightly enlarge the whole local hand while keeping controller placement,
	# dragging and return_home logic intact.
	_hand_origin.scale *= HAND_SCALE_MULTIPLIER

	# Move the hand down in screen direction using the actual gameplay camera.
	# This is more reliable than guessing a board X/Z axis.
	var camera_variant: Variant = _controller.get("camera_3d")
	if camera_variant is Camera3D:
		var camera := camera_variant as Camera3D
		var screen_up_world := camera.global_transform.basis.y.normalized()
		_hand_origin.global_position -= screen_up_world * HAND_SCREEN_DOWN_WORLD
	else:
		# Fallback for unusual test scenes.
		_hand_origin.position.z += HAND_SCREEN_DOWN_WORLD

	_hand_layout_applied = true

	# Existing cards may have cached old home transforms. Ask the controller to
	# regenerate them once from the updated PlayerHand origin.
	if _controller.has_method("_refresh_hand_positions"):
		_controller.call_deferred("_refresh_hand_positions")


func _refresh_card_alpha_fix() -> void:
	if not is_instance_valid(_controller):
		return

	var views_variant: Variant = _controller.get("card_views")
	if not (views_variant is Dictionary):
		return

	var views: Dictionary = views_variant as Dictionary
	var alive_ids: Dictionary = {}

	for raw_id: Variant in views.keys():
		var card_variant: Variant = views.get(raw_id, null)
		if not (card_variant is Node):
			continue

		var card_view := card_variant as Node
		if not is_instance_valid(card_view):
			continue

		alive_ids[raw_id] = true

		var art := card_view.get_node_or_null("CardArt") as MeshInstance3D
		if art == null:
			continue

		# The old clean-alpha presentation intentionally had no opaque card box
		# behind CardArt. Keep it that way for every card.
		var body := card_view.get_node_or_null("CardBody") as MeshInstance3D
		if body != null:
			body.visible = false

		art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# If Card3D already uses its own ShaderMaterial, leave it alone. This
		# makes the patch compatible with the earlier card_alpha.gdshader build.
		var source_variant: Variant = card_view.get("card_material")
		if source_variant is ShaderMaterial:
			continue

		var source_material := source_variant as StandardMaterial3D
		if source_material == null:
			continue

		var fixed_material: ShaderMaterial = _card_alpha_materials.get(
			raw_id,
			null
		) as ShaderMaterial

		if fixed_material == null:
			fixed_material = ShaderMaterial.new()
			fixed_material.shader = CARD_ALPHA_SHADER
			_card_alpha_materials[raw_id] = fixed_material

		fixed_material.set_shader_parameter(
			"texture_albedo",
			source_material.albedo_texture
		)
		fixed_material.set_shader_parameter(
			"fade_alpha",
			source_material.albedo_color.a
		)

		if art.material_override != fixed_material:
			art.material_override = fixed_material

	# Drop materials for cards that were removed from the match.
	for raw_id: Variant in _card_alpha_materials.keys():
		if not alive_ids.has(raw_id):
			_card_alpha_materials.erase(raw_id)
