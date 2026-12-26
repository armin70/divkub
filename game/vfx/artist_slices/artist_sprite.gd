extends Sprite2D
# Artist sprite sheet scene: exact original frame keyframes from vfx.zip,
# but textures are resolved only at runtime from the user's FLAT res://VFX/artist_flat folder.
# Intentionally no preload/ExtResource for missing large PNGs.
@export var asset_basename: String = ""

func _ready() -> void:
    if asset_basename.is_empty():
        return
    var root_path: String = "res://VFX/artist_flat"
    var wanted_path: String = root_path.path_join(asset_basename)
    if not ResourceLoader.exists(wanted_path):
        # Filesystem names on Linux/Android are case-sensitive.
        # Also support a Windows folder containing artist filenames in other case.
        if DirAccess.dir_exists_absolute(root_path):
            for filename: String in DirAccess.get_files_at(root_path):
                if filename.to_lower() == asset_basename.to_lower():
                    wanted_path = root_path.path_join(filename)
                    break
    if ResourceLoader.exists(wanted_path):
        texture = load(wanted_path) as Texture2D
    else:
        push_warning("Artist VFX missing: " + wanted_path + "; copy FLAT image files to res://VFX/artist_flat/")
