extends RefCounted

static func setup(badge: Node3D, label: Label3D) -> void:
	badge.position = Vector3(-0.48,0.22,0.53)
	badge.get_node("Sprite3D").hide()
	var plate := MeshInstance3D.new()
	var face := QuadMesh.new()
	face.size = Vector2(0.63,0.69)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/vfx/shield_badge.gdshader")
	mat.render_priority = 8
	face.material = mat
	plate.mesh = face
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.rotation.x = -PI/2
	badge.add_child(plate)
	label.position = Vector3(0,0.02,-0.01)
	label.rotation.x = -PI/2
	label.font = preload("res://ui/menu/menu_skin.gd").FONT
	label.font_size = 72
	label.pixel_size = 0.005
	label.outline_size = 12
	label.no_depth_test = true
	label.render_priority = 10
	label.outline_render_priority = 9

static func update(badge: Node3D, label: Label3D, count: int, animate: bool) -> void:
	var previous := int(badge.get_meta("count",0))
	badge.set_meta("count",count)
	badge.visible = count > 0
	label.text = preload("res://ui/menu/menu_skin.gd").digits(count)
	if count == previous:
		return
	var old := badge.get_meta("pulse",null) as Tween if badge.has_meta("pulse") else null
	if old and old.is_valid():
		old.kill()
	badge.scale = Vector3.ONE
	if animate and count > 0:
		var tween := badge.create_tween()
		badge.set_meta("pulse",tween)
		tween.tween_property(badge,"scale",Vector3.ONE,0.38).from(Vector3.ONE*1.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
