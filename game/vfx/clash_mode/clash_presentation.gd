extends CanvasLayer

# Shows the user's ORIGINAL 3D clash scene after both real cards are already
# raised by MatchController3D. No second fly-in, no old attack before presentation.
var stage: Node3D = null
# Resolve child nodes at runtime. Previous patch revisions had mismatched
# presentation scenes; a missing result label must never crash the battle.
var dim: ColorRect = null
var stage_container: SubViewportContainer = null
var left_result: Label = null
var right_result: Label = null
var clash_title: Label = null



# Always resolve the ACTUAL 3D artist stage. Earlier presentation revisions
# had only TextureRects and therefore no StageViewport/Clash child at all.
# Runtime recovery is intentionally idempotent and only creates missing nodes.
const ARTIST_CLASH_SCENE: PackedScene = preload(
    "res://game/vfx/clash_mode/clash.tscn"
)


func _ensure_presentation_ui(root: Control) -> bool:
	# The canonical V5 .tscn already has these nodes. This repairs cases where
	# an older .tscn was kept while the new .gd was installed.
	dim = root.get_node_or_null("Dim") as ColorRect
	if dim == null:
		if root.has_node("Dim"):
			push_error("Clash: Root/Dim exists but is not a ColorRect")
			return false
		dim = ColorRect.new()
		dim.name = "Dim"
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.018, 0.023, 0.037, 0.88)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(dim)
		root.move_child(dim, 0)

	left_result = _ensure_result_label(root, "LeftResult", 0.10, 0.43)
	right_result = _ensure_result_label(root, "RightResult", 0.57, 0.90)
	if left_result == null or right_result == null:
		push_error("Clash: could not resolve result labels in Root")
		return false

	clash_title = root.get_node_or_null("ClashTitle") as Label
	if clash_title == null:
		if root.has_node("ClashTitle"):
			push_error("Clash: Root/ClashTitle has an incompatible type")
			return false
		clash_title = Label.new()
		clash_title.name = "ClashTitle"
		clash_title.anchor_left = 0.30
		clash_title.anchor_top = 0.03
		clash_title.anchor_right = 0.70
		clash_title.anchor_bottom = 0.10
		clash_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		clash_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		clash_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clash_title.add_theme_font_size_override("font_size", 30)
		root.add_child(clash_title)

	# The cinematic viewport must render behind result captions.
	return true


func _ensure_result_label(root: Control, node_name: String, left_anchor: float, right_anchor: float) -> Label:
	var label: Label = root.get_node_or_null(node_name) as Label
	if label != null:
		return label
	if root.has_node(node_name):
		push_error("Clash: Root/%s exists but is not a Label" % node_name)
		return null
	label = Label.new()
	label.name = node_name
	label.anchor_left = left_anchor
	label.anchor_right = right_anchor
	label.anchor_top = 0.82
	label.anchor_bottom = 0.96
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 48)
	label.visible = false
	root.add_child(label)
	return label


func _ensure_artist_stage() -> bool:
	var root: Control = get_node_or_null("Root") as Control
	if root == null:
		push_error("Clash: missing Root control in clash_presentation.tscn")
		return false
	if not _ensure_presentation_ui(root):
		return false

	stage_container = root.get_node_or_null("StageContainer") as SubViewportContainer
	if stage_container == null:
		stage_container = SubViewportContainer.new()
		stage_container.name = "StageContainer"
		stage_container.set_anchors_preset(Control.PRESET_FULL_RECT)
		stage_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage_container.stretch = true
		root.add_child(stage_container)
		# Overlay the dark background, but keep the result text above the 3D stage.
		if left_result != null:
			root.move_child(stage_container, left_result.get_index())

	var viewport: SubViewport = stage_container.get_node_or_null("StageViewport") as SubViewport
	if viewport == null:
		viewport = SubViewport.new()
		viewport.name = "StageViewport"
		viewport.size = Vector2i(1280, 720)
		viewport.transparent_bg = true
		viewport.own_world_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		stage_container.add_child(viewport)

	var camera: Camera3D = viewport.get_node_or_null("CinematicCamera") as Camera3D
	if camera == null:
		# Fallback only for an incompatible older presentation scene.
		camera = Camera3D.new()
		camera.name = "CinematicCamera"
		viewport.add_child(camera)
		camera.position = Vector3(0.0, 25.0, 0.0)
		camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 10.4
		camera.near = 0.05
		camera.far = 120.0
	# Preserve the artist-authored camera transform and framing when present.
	camera.current = true

	stage = viewport.get_node_or_null("Clash") as Node3D
	if stage != null and not stage.has_method("configure_cards"):
		# This is an older incompatible Clash node; replace the node, not the artwork.
		viewport.remove_child(stage)
		stage.queue_free()
		stage = null

	if stage == null:
		stage = ARTIST_CLASH_SCENE.instantiate() as Node3D
		if stage == null:
			push_error("Clash: unable to instantiate res://game/vfx/clash_mode/clash.tscn")
			return false
		stage.name = "Clash"
		viewport.add_child(stage)

	if not stage.has_method("configure_cards"):
		push_error("Clash: clash_artist_stage.gd is missing or not attached to Clash root")
		return false

	# Old V2-V4 presentations may have 2D stand-ins; keep only the original 3D stage.
	for node_name: String in ["LeftBWPanel", "RightBWPanel", "LeftCard", "RightCard"]:
		var old_layer: CanvasItem = root.get_node_or_null(node_name) as CanvasItem
		if old_layer != null:
			old_layer.visible = false
	return true


func play_clash(
	left_view: Node3D,
	right_view: Node3D,
	left_outcome: int,
	right_outcome: int,
	_board_camera: Camera3D,
	is_hero_duel: bool,
	_landed_hits: int = 1
) -> bool:
	if not is_instance_valid(left_view) or not is_instance_valid(right_view):
		queue_free()
		return false
	if not _ensure_artist_stage():
		queue_free()
		return false
	var left_texture: Texture2D = _front_texture(left_view)
	var right_texture: Texture2D = _front_texture(right_view)
	if left_texture == null or right_texture == null:
		push_warning("Clash: one of the card textures is missing; returning to normal combat.")
		queue_free()
		return false
	if not bool(stage.call("configure_cards", left_texture, right_texture)):
		push_warning("Clash: artist stage could not configure card textures.")
		queue_free()
		return false

	clash_title.text = "HERO CLASH" if is_hero_duel else "KILLER CLASH"
	_set_result(left_result, left_outcome)
	_set_result(right_result, right_outcome)
	left_result.visible = false
	right_result.visible = false
	left_result.modulate.a = 0.0
	right_result.modulate.a = 0.0
	var persian_font: Font = load("res://ui/menu/fonts/Lalezar-Regular.ttf") as Font
	if persian_font != null:
		left_result.add_theme_font_override("font", persian_font)
		right_result.add_theme_font_override("font", persian_font)

	# Prevent a one-frame flash of the stage before the fade-in.
	dim.modulate.a = 0.0
	stage_container.modulate.a = 0.0
	# Let the 3D viewport render with the artist's original animated sheet.
	await get_tree().process_frame
	if not is_instance_valid(left_view) or not is_instance_valid(right_view):
		queue_free()
		return false

	var left_was_visible: bool = left_view.visible
	var right_was_visible: bool = right_view.visible
	left_view.visible = false
	right_view.visible = false

	dim.modulate.a = 0.0
	stage_container.modulate.a = 0.0
	var reveal: Tween = create_tween().set_parallel(true)
	reveal.tween_property(dim, "modulate:a", 1.0, 0.20)
	reveal.tween_property(stage_container, "modulate:a", 1.0, 0.20)
	await reveal.finished

	# Both raised cards appear immediately at full size in the artist scene.
	# Only ONE impact occurs, inside this mode.
	await get_tree().create_timer(0.20).timeout
	await _impact()

	left_result.visible = true
	right_result.visible = true
	var result_tween: Tween = create_tween().set_parallel(true)
	result_tween.tween_property(left_result, "modulate:a", 1.0, 0.15)
	result_tween.tween_property(right_result, "modulate:a", 1.0, 0.15)
	await result_tween.finished
	await get_tree().create_timer(0.75).timeout

	var hide: Tween = create_tween().set_parallel(true)
	hide.tween_property(dim, "modulate:a", 0.0, 0.25)
	hide.tween_property(stage_container, "modulate:a", 0.0, 0.25)
	await hide.finished
	if is_instance_valid(left_view):
		left_view.visible = left_was_visible
	if is_instance_valid(right_view):
		right_view.visible = right_was_visible
	queue_free()
	return true


func _impact() -> void:
	if stage == null or not is_instance_valid(stage):
		return
	# The presentation controller must NEVER animate card positions. If you
	# authored a hit in clash.tscn, play that animation from the scene instead.
	var hit_player: AnimationPlayer = stage.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if hit_player != null:
		for animation_name: String in ["ClashHit", "Attack", "Hit"]:
			if hit_player.has_animation(animation_name):
				var clip: Animation = hit_player.get_animation(animation_name)
				hit_player.play(animation_name)
				if clip != null:
					await get_tree().create_timer(maxf(clip.length, 0.05)).timeout
				return
	# No authored hit animation yet. Keep the visual layout unchanged and
	# leave room for the B&W animations to play before showing the result.
	await get_tree().create_timer(0.30).timeout


func _front_texture(card_view: Node3D) -> Texture2D:
	var card_art: Sprite3D = card_view.get_node_or_null("CardArt") as Sprite3D
	if card_art != null and card_art.texture != null:
		return card_art.texture
	var card: CardInstance = card_view.get("card_instance") as CardInstance
	if card != null and card.definition != null:
		return card.definition.front_texture
	return null


func _set_result(target: Label, outcome: int) -> void:
	if target == null:
		push_error("Clash: result label is missing; outcome UI will be skipped")
		return
	match outcome:
		BattleAct.Outcome.WIN:
			target.text = "برد"
			target.add_theme_color_override("font_color", Color(0.51, 1.0, 0.64))
		BattleAct.Outcome.LOSS:
			target.text = "باخت"
			target.add_theme_color_override("font_color", Color(1.0, 0.44, 0.45))
		_:
			target.text = "مساوی"
			target.add_theme_color_override("font_color", Color(1.0, 0.88, 0.58))
