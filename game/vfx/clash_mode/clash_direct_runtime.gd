class_name RPSDirectClashOverlay
extends CanvasLayer

# Uses the *existing* hidden Main/Clash node. Does not instantiate any
# presentation, camera or 3D Clash scene and does not change transforms.
@export var show_duration_seconds: float = 3.2


func play_direct_clash(left_view: Node3D, right_view: Node3D) -> bool:
	if not is_instance_valid(left_view) or not is_instance_valid(right_view):
		push_warning("[CLASH] Cannot show: one or both battle card views are invalid.")
		queue_free()
		return false

	var clash: Node3D = _find_existing_clash()
	if clash == null:
		push_warning("[CLASH] Main/Clash not found in the ACTIVE game scene. Make sure main.tscn is instanced in the running scene.")
		queue_free()
		return false

	var left_card: Sprite3D = clash.get_node_or_null("LeftCard(Clash)") as Sprite3D
	var right_card: Sprite3D = clash.get_node_or_null("RightCard(Clash)") as Sprite3D
	if left_card == null or right_card == null:
		push_warning("[CLASH] Existing Main/Clash is missing its LeftCard(Clash) or RightCard(Clash) Sprite3D.")
		queue_free()
		return false

	var left_tex: Texture2D = _card_texture(left_view)
	var right_tex: Texture2D = _card_texture(right_view)
	if left_tex == null or right_tex == null:
		push_warning("[CLASH] Missing texture of one or both fighting cards.")
		queue_free()
		return false

	# Only the pictures change. Position/rotation/scale/pixel_size stay exactly
	# as authored in Main's instanced clash.tscn.
	left_card.texture = left_tex
	right_card.texture = right_tex
	clash.visible = true

	# Autoplay may already have run while Main/Clash was hidden on startup;
	# restart only existing Idle animations when making Clash visible.
	for rel_path: String in [
		"B&W/AnimationPlayer",
		"B&W2/AnimationPlayer",
		"LineRight/AnimationPlayer",
		"LineLeft/AnimationPlayer"
	]:
		var player: AnimationPlayer = clash.get_node_or_null(rel_path) as AnimationPlayer
		if player != null and player.has_animation("Idle"):
			player.stop()
			player.play("Idle")

	print("[CLASH] Made existing Main/Clash visible. No positions or sizes changed.")
	await get_tree().create_timer(show_duration_seconds).timeout
	if is_instance_valid(clash):
		clash.visible = false
	queue_free()
	return true


func _find_existing_clash() -> Node3D:
	var root: Node = get_tree().current_scene
	if root == null:
		root = get_tree().root
	var matches: Array[Node] = root.find_children("Clash", "Node3D", true, false)
	# Prefer the instance under a node actually named Main.
	for node: Node in matches:
		if node.get_parent() != null and node.get_parent().name == "Main":
			if node.has_node("LeftCard(Clash)") and node.has_node("RightCard(Clash)"):
				return node as Node3D
	for node: Node in matches:
		if node.has_node("LeftCard(Clash)") and node.has_node("RightCard(Clash)"):
			return node as Node3D
	return null


func _card_texture(card_view: Node3D) -> Texture2D:
	var art: Sprite3D = card_view.get_node_or_null("CardArt") as Sprite3D
	if art != null and art.texture != null:
		return art.texture
	var raw_instance: Variant = card_view.get("card_instance")
	if raw_instance is CardInstance:
		var card: CardInstance = raw_instance as CardInstance
		if card.definition != null:
			return card.definition.front_texture
	return null
