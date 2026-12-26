class_name ClashVisualStage3D
extends Node3D

# Artist-based clash stage.
# Tuned so the two cards appear larger, closer together, and closer to the visual reference.
@export var flat_asset_directory: String = "res://VFX/artist_flat"
@export var show_bw: bool = true
@export var show_side_lines: bool = true
@export var clash_card_height: float = 5.6
@export var left_rest_rotation_z: float = -5.0
@export var right_rest_rotation_z: float = 5.0

@onready var left_card: Sprite3D = get_node("LeftCard(Clash)") as Sprite3D
@onready var right_card: Sprite3D = get_node("RightCard(Clash)") as Sprite3D

# Much closer than the old values, so the clash reads as one focused event.
var left_home: Vector3 = Vector3(-2.05, 2.288, 0.12)
var right_home: Vector3 = Vector3(2.05, 2.288, 0.12)


func configure_cards(left_texture: Texture2D, right_texture: Texture2D) -> bool:
    if left_texture == null or right_texture == null:
        return false
    _apply_card_texture(left_card, left_texture)
    _apply_card_texture(right_card, right_texture)
    _prepare_artist_effects()
    apply_rest_pose()
    return true


func apply_rest_pose() -> void:
    left_card.position = left_home
    right_card.position = right_home
    left_card.rotation_degrees = Vector3(0.0, 0.0, left_rest_rotation_z)
    right_card.rotation_degrees = Vector3(0.0, 0.0, right_rest_rotation_z)


func _apply_card_texture(sprite: Sprite3D, tex: Texture2D) -> void:
    sprite.texture = tex
    sprite.alpha_cut = 1
    sprite.no_depth_test = false
    sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
    sprite.pixel_size = clash_card_height / maxf(float(tex.get_height()), 1.0)


func _prepare_artist_effects() -> void:
    var bw: Sprite3D = get_node("B&W") as Sprite3D
    var bw2: Sprite3D = get_node("B&W2") as Sprite3D
    var rline: Sprite3D = get_node("LineRight") as Sprite3D
    var lline: Sprite3D = get_node("LineLeft") as Sprite3D
    _assign_effect(bw, ["MovingB&W.png"], show_bw, Color(1, 1, 1, 0.60))
    _assign_effect(bw2, ["MovingB&W.png"], show_bw, Color(1, 1, 1, 0.60))
    _assign_effect(rline, ["YellowLine.tres", "YellowLine.png"], show_side_lines, Color(1, 1, 1, 0.50))
    _assign_effect(lline, ["BlueLine.tres", "BlueLine.png"], show_side_lines, Color(1, 1, 1, 0.50))


func _assign_effect(sprite: Sprite3D, filenames: Array[String], enabled: bool, tint: Color) -> void:
    sprite.visible = false
    if not enabled:
        return
    var texture: Texture2D = null
    for filename: String in filenames:
        var location: String = flat_asset_directory.path_join(filename)
        if ResourceLoader.exists(location):
            texture = load(location) as Texture2D
            if texture != null:
                break
    if texture == null:
        return
    sprite.texture = texture
    sprite.modulate = tint
    sprite.alpha_cut = 1
    sprite.no_depth_test = false
    sprite.visible = true
    # Normalize each frame, not the whole sheet.
    var fw: float = float(texture.get_width()) / maxf(sprite.hframes, 1)
    var fh: float = float(texture.get_height()) / maxf(sprite.vframes, 1)
    var sx: float = maxf(sprite.transform.basis.x.length(), 0.01)
    var sy: float = maxf(sprite.transform.basis.y.length(), 0.01)
    sprite.pixel_size = minf(4.0 / maxf(fw * sx, 1.0), 5.5 / maxf(fh * sy, 1.0))
    var animator: AnimationPlayer = sprite.get_node_or_null("AnimationPlayer") as AnimationPlayer
    if animator != null and animator.has_animation("Idle"):
        animator.play("Idle")
