extends CanvasLayer
# Animated 2D cinematic overlays. Leaves the real Card3D instances, their
# collision, slot ownership, status effects and battle results untouched.
# Uses extracted artist keyframe animations and external flat PNGs in res://VFX/artist_flat.

const BLACK_SHADE: PackedScene = preload("res://game/vfx/artist_slices/black_shade.tscn")
const BW_LEFT: PackedScene = preload("res://game/vfx/artist_slices/bw_left.tscn")
const BW_RIGHT: PackedScene = preload("res://game/vfx/artist_slices/bw_right.tscn")
const VS_LINE: PackedScene = preload("res://game/vfx/artist_slices/versus_line.tscn")
const KILLER_SMOKE: PackedScene = preload("res://game/vfx/artist_slices/killer_smoke.tscn")
const YELLOW_LINE: PackedScene = preload("res://game/vfx/artist_slices/yellow_line.tscn")

var _active: Control
var _sequence_id: int = 0

func _ready() -> void:
    layer = 30

func show_single(source_view: Node3D, duration: float, effect_kind: String = "") -> void:
    if _active != null or not is_instance_valid(source_view):
        return
    var source_texture: Texture2D = _card_texture(source_view)
    if source_texture == null:
        return
    var stage: Control = _make_stage()
    var size: Vector2 = get_viewport().get_visible_rect().size
    var target: Vector2 = size * Vector2(0.5, 0.53)
    var origin: Vector2 = _screen_point(source_view, target)
    var portrait: TextureRect = _make_portrait(stage, source_texture, origin, size.y * 0.43)
    var final_pos: Vector2 = target - portrait.size * 0.5
    var t: Tween = create_tween()
    t.tween_property(portrait, "position", final_pos, 0.23).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    # Safety hotfix: do not draw artist's unverified white-backed sprites
    # over the card. They will be reintroduced when their alpha/mask and
    # screen-space geometry are tested with the actual texture files.
    _finish_after(stage, maxf(duration, 0.6))

func show_clash(left_view: Node3D, right_view: Node3D, duration: float) -> void:
    if _active != null or not is_instance_valid(left_view) or not is_instance_valid(right_view):
        return
    # A routine card-versus-card attack must NEVER trigger a full-screen
    # cinematic. The current temporary whitelist is hero-versus-hero only.
    # Other special Clash events (e.g. Abyss) need explicit combat signals.
    var left_card: Variant = left_view.get("card_instance")
    var right_card: Variant = right_view.get("card_instance")
    if left_card == null or right_card == null:
        return
    if not left_card.is_hero() or not right_card.is_hero():
        return
    var left_texture: Texture2D = _card_texture(left_view)
    var right_texture: Texture2D = _card_texture(right_view)
    if left_texture == null or right_texture == null:
        return
    var stage: Control = _make_stage()
    var size: Vector2 = get_viewport().get_visible_rect().size
    var center_left: Vector2 = size * Vector2(0.35, 0.53)
    var center_right: Vector2 = size * Vector2(0.65, 0.53)
    var left: TextureRect = _make_portrait(stage, left_texture, _screen_point(left_view, center_left), size.y * 0.39)
    var right: TextureRect = _make_portrait(stage, right_texture, _screen_point(right_view, center_right), size.y * 0.39)
    # Simple black-and-white cards for safe inspection. The artist B&W/VS
    # frame sheets remain installed but are not drawn until alpha is correct.
    var grayscale_shader: Shader = Shader.new()
    grayscale_shader.code = "shader_type canvas_item;\nvoid fragment() {\n  vec4 c = texture(TEXTURE, UV);\n  float g = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));\n  COLOR = vec4(vec3(g), c.a);\n}\n"
    var grayscale_material: ShaderMaterial = ShaderMaterial.new()
    grayscale_material.shader = grayscale_shader
    left.material = grayscale_material
    right.material = grayscale_material
    var t: Tween = create_tween()
    t.set_parallel(true)
    t.tween_property(left, "position", center_left - left.size * 0.5, 0.23).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    t.tween_property(right, "position", center_right - right.size * 0.5, 0.23).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    # Disabled huge screen-space white VS and B&W textures from V1.
    _finish_after(stage, maxf(duration, 0.6))

func _make_stage() -> Control:
    var stage: Control = Control.new()
    stage.name = "ArtistCinematicStage"
    stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(stage)
    # Parentless CanvasLayer's new child gets layout size after entering tree.
    stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _active = stage
    _sequence_id += 1
    var dim: ColorRect = ColorRect.new()
    dim.color = Color(0.0, 0.0, 0.0, 0.48)
    dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    stage.add_child(dim)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    # One dark backdrop is sufficient. Do not double-darken the scene.
    return stage

func _make_portrait(stage: Control, tex: Texture2D, start_center: Vector2, height: float) -> TextureRect:
    var portrait: TextureRect = TextureRect.new()
    portrait.name = "CinematicCard"
    portrait.texture = tex
    portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var aspect: float = float(tex.get_width()) / maxf(float(tex.get_height()), 1.0)
    portrait.custom_minimum_size = Vector2(height * aspect, height)
    portrait.size = portrait.custom_minimum_size
    portrait.position = start_center - portrait.size * 0.5
    stage.add_child(portrait)
    return portrait

func _add_sprite(stage: Control, scene: PackedScene, center: Vector2, drawn_size: Vector2, clip: String) -> Sprite2D:
    var sprite: Sprite2D = scene.instantiate() as Sprite2D
    if sprite == null:
        return null
    stage.add_child(sprite)
    if sprite.texture == null:
        sprite.queue_free()
        return null
    sprite.position = center
    var frame_size: Vector2 = Vector2(sprite.texture.get_size()) / Vector2(sprite.hframes, sprite.vframes)
    sprite.scale = Vector2(drawn_size.x / maxf(frame_size.x, 1.0), drawn_size.y / maxf(frame_size.y, 1.0))
    var player: AnimationPlayer = sprite.get_node_or_null("AnimationPlayer") as AnimationPlayer
    if player != null and not clip.is_empty() and player.has_animation(clip):
        player.play(clip)
    return sprite

func _card_texture(view: Node3D) -> Texture2D:
    var art: Node = view.get_node_or_null("CardArt")
    if art is Sprite3D:
        return (art as Sprite3D).texture
    if art is MeshInstance3D:
        var mesh: MeshInstance3D = art as MeshInstance3D
        var material: Material = mesh.material_override
        if material == null and mesh.mesh != null and mesh.mesh.get_surface_count() > 0:
            material = mesh.mesh.surface_get_material(0)
        if material is BaseMaterial3D:
            return (material as BaseMaterial3D).albedo_texture
    return null

func _screen_point(view: Node3D, fallback: Vector2) -> Vector2:
    var camera: Camera3D = get_viewport().get_camera_3d()
    if camera == null or camera.is_position_behind(view.global_position):
        return fallback
    return camera.unproject_position(view.global_position)

func _finish_after(stage: Control, duration: float) -> void:
    var serial: int = _sequence_id
    await get_tree().create_timer(duration).timeout
    if not is_instance_valid(stage):
        return
    if _sequence_id != serial:
        return
    var fade: Tween = create_tween()
    fade.tween_property(stage, "modulate:a", 0.0, 0.18)
    await fade.finished
    if is_instance_valid(stage):
        stage.queue_free()
    if _active == stage:
        _active = null
