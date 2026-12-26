extends Node3D

# Standalone F6 test scene. It does NOT run the MatchController or change combat.
@onready var clash: RPSArtistClashStage3D = $Clash

func _ready() -> void:
    if clash != null:
        clash.prepare_scene_preview()
