class_name ManaOrb3D
extends Node3D


@export var full_texture: Texture2D
@export var empty_texture: Texture2D

@onready var visual: Sprite3D = $Visual


func set_filled(value: bool) -> void:
	if value:
		visual.texture = full_texture
	else:
		visual.texture = empty_texture
