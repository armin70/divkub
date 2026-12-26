## Makes imported 3D mesh materials instance-specific, without modifying the
## shared Mesh resource. Only Material resources are duplicated; image/normal/
## AO/height textures stay referenced and all existing shader properties remain.
## See: https://www.reddit.com/r/godot/comments/17gaq6c/
extends RefCounted


static func isolate_tree(root: Node) -> int:
	var isolated_material_count: int = 0
	if root is MeshInstance3D:
		isolated_material_count += _isolate_mesh(root as MeshInstance3D)

	for child: Node in root.get_children():
		isolated_material_count += isolate_tree(child)

	return isolated_material_count


static func _isolate_mesh(mesh_instance: MeshInstance3D) -> int:
	# Node-specific Material Override always has precedence over mesh surfaces.
	# Do not change the shared mesh or replace its PBR maps with a flat material.
	if mesh_instance.material_override != null:
		var unique_override: Material = (
			mesh_instance.material_override.duplicate(false) as Material
		)
		if unique_override == null:
			return 0
		mesh_instance.material_override = unique_override
		return 1

	if mesh_instance.mesh == null:
		return 0

	var duplicated_count: int = 0
	for surface_index: int in range(mesh_instance.mesh.get_surface_count()):
		var source_material: Material = (
			mesh_instance.get_surface_override_material(surface_index)
		)
		if source_material == null:
			source_material = mesh_instance.mesh.surface_get_material(surface_index)
		if source_material == null:
			continue

		# Shallow copy: material parameters are private to this MeshInstance3D,
		# but all original Albedo/Normal/AO/Height texture resources are reused.
		var unique_material: Material = source_material.duplicate(false) as Material
		if unique_material == null:
			continue
		mesh_instance.set_surface_override_material(surface_index, unique_material)
		duplicated_count += 1

	return duplicated_count
