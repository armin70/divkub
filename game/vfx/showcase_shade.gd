extends RefCounted

# The card may be a 3D board card or a copy raised on a separate CanvasLayer.
# A transparent plane behind the card keeps its artwork and VFX fully lit.
static func _gradient(x: float) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0,0.47,0.57,0.72,0.87,1.0])
	gradient.colors = PackedColorArray([
		Color(0,0,0,0), Color(0,0,0,0), Color(0,0,0,0.11),
		Color(0,0,0,0.48), Color(0,0,0,0.61), Color(0,0,0,0.66)])
	var tex := GradientTexture2D.new()
	tex.width = 256
	tex.height = 2
	tex.gradient = gradient
	if x < 0.5:
		tex.fill_from = Vector2.RIGHT
		tex.fill_to = Vector2.ZERO
	return tex

static func behind_card(camera: Camera3D, target: Vector3, duration: float) -> Sprite3D:
	if camera == null or camera.is_position_behind(target):
		return null
	var shade := Sprite3D.new()
	shade.name = "RaisedCardShade"
	shade.render_priority = -80
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(shade)
	var fit := func():
		var size := camera.get_viewport().get_visible_rect().size
		var depth := -camera.to_local(target).z + 0.38
		var tl := camera.project_position(Vector2.ZERO,depth)
		var br := camera.project_position(size,depth)
		var span := camera.global_basis.inverse() * (br-tl)
		shade.texture = _gradient(camera.unproject_position(target).x / size.x)
		shade.global_position = (tl + br) * 0.5
		shade.pixel_size = 1.0
		shade.scale = Vector3(absf(span.x)/256.0,absf(span.y)/2.0,1)
	fit.call()
	# The callback disconnects as soon as the temporary sprite leaves the tree.
	var resized := camera.get_viewport().size_changed
	resized.connect(fit)
	shade.tree_exiting.connect(func(): resized.disconnect(fit), CONNECT_ONE_SHOT)
	shade.modulate.a = 0
	shade.create_tween().tween_property(shade,"modulate:a",1.0,duration)
	return shade

static func behind_copy(layer: CanvasLayer, fraction: float, duration: float) -> TextureRect:
	var shade := TextureRect.new()
	shade.name = "RaisedCardShade"
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.texture = _gradient(fraction)
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.modulate.a = 0
	shade.create_tween().tween_property(shade,"modulate:a",1.0,duration)
	return shade

static func dismiss(shade: Node, duration: float) -> void:
	if not is_instance_valid(shade):
		return
	var tween := shade.create_tween()
	tween.tween_property(shade,"modulate:a",0.0,duration)
	tween.tween_callback(shade.queue_free)
