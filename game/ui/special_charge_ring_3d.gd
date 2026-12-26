class_name SpecialChargeRing3D
extends MeshInstance3D


var _runtime_material: ShaderMaterial
var _progress_ratio: float = 0.0


func _ready() -> void:
	_prepare_runtime_material()
	set_progress_ratio(_progress_ratio)


func set_progress_ratio(value: float) -> void:
	_progress_ratio = clampf(value, 0.0, 1.0)

	if _runtime_material == null:
		_prepare_runtime_material()

	if _runtime_material != null:
		_runtime_material.set_shader_parameter(
			"progress_ratio",
			_progress_ratio
		)


func get_progress_ratio() -> float:
	return _progress_ratio


func _prepare_runtime_material() -> void:
	if _runtime_material != null:
		return

	var source_material: ShaderMaterial = \
		material_override as ShaderMaterial

	if (
		source_material == null
		and mesh != null
		and mesh.get_surface_count() > 0
	):
		source_material = \
			mesh.surface_get_material(0) as ShaderMaterial

	if source_material == null:
		push_warning(
			"SpecialChargeRing3D needs a ShaderMaterial."
		)
		return

	_runtime_material = \
		source_material.duplicate(true) as ShaderMaterial
	material_override = _runtime_material
