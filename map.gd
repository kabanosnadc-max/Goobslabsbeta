extends RefCounted
## GoobLabs environment loaded from the supplied laboratory GLB.

const LAB_SCENE := preload("res://assets/goobslabsfinal.glb")

static func build(root: Node3D, _mirror_z: float) -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.035, 0.045, 0.055)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.78, 0.88)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	root.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 28, 0)
	sun.light_energy = 0.75
	root.add_child(sun)

	var lab := LAB_SCENE.instantiate()
	lab.name = "GoobLabsFinalMap"
	root.add_child(lab)
	_add_static_collisions(lab)

static func _add_static_collisions(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			var mesh_node := child as MeshInstance3D
			# Collision is generated from the imported static environment meshes.
			if mesh_node.mesh and _should_collide(mesh_node.name):
				mesh_node.create_trimesh_collision()
		_add_static_collisions(child)

static func _should_collide(node_name: String) -> bool:
	var name := node_name.to_lower()
	for ignored in ["glass", "light", "liquid", "details", "cable", "sign", "board", "pcstation", "helix"]:
		if ignored in name:
			return false
	for solid in ["floor", "walls", "wainscot", "pilaster", "pillar", "shell", "doorframe",
			"containmentcell", "specimentank", "mezzanine_slab", "mezzanine_stairs",
			"controlwall", "research", "table", "shelf", "machine", "pipe", "ventilation"]:
		if solid in name:
			return true
	return false
