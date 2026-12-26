## Manual/headless Godot 4.6 regression test:
## godot --headless --path . --script res://tests/material_instance_isolator_test.gd
extends SceneTree

const ISOLATOR: Script = preload("res://game/render/material_instance_isolator.gd")


func _initialize() -> void:
	var original_material := StandardMaterial3D.new()
	original_material.albedo_color = Color(0.8, 0.3, 0.2, 1.0)
	original_material.normal_enabled = true
	original_material.heightmap_enabled = true
	original_material.ao_enabled = true

	var shared_mesh := PlaneMesh.new()
	shared_mesh.material = original_material

	var parent_node := Node3D.new()
	var first := MeshInstance3D.new()
	var second := MeshInstance3D.new()
	first.mesh = shared_mesh
	second.mesh = shared_mesh
	parent_node.add_child(first)
	parent_node.add_child(second)

	var count: int = ISOLATOR.isolate_tree(parent_node)
	var first_material := first.get_surface_override_material(0) as StandardMaterial3D
	var second_material := second.get_surface_override_material(0) as StandardMaterial3D
	assert(count == 2)
	assert(first.mesh == second.mesh)
	assert(shared_mesh.material == original_material)
	assert(first_material != null and second_material != null)
	assert(first_material != second_material)
	assert(first_material != original_material)
	assert(second_material != original_material)
	assert(first_material.normal_enabled)
	assert(first_material.heightmap_enabled)
	assert(first_material.ao_enabled)

	first_material.albedo_color = Color.GREEN
	assert(second_material.albedo_color == original_material.albedo_color)
	assert(original_material.albedo_color == Color(0.8, 0.3, 0.2, 1.0))

	# Check existing GeometryInstance3D material overrides too.
	var third := MeshInstance3D.new()
	third.mesh = shared_mesh
	third.material_override = original_material
	parent_node.add_child(third)
	assert(ISOLATOR.isolate_tree(third) == 1)
	assert(third.material_override != original_material)
	assert(third.material_override.albedo_color == original_material.albedo_color)

	print("PASS: Per-instance material overrides preserve PBR maps and shared meshes.")
	quit(0)
