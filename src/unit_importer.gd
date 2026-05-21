class_name RTS_UnitImporterEngine

const COMPONENT_LINKER_SCRIPT_PATH = "res://addons/godot-rts-entity-controller/components/scripts/RTS_ComponentLinker.gd"

func _get_importer_name():
	return "rts.unit.importer"

func _get_visible_name():
	return "RTS Unit (with TOML config)"

func _get_recognized_extensions():
	return ["glb", "gltf"]

func _get_save_extension():
	return "tscn"

func _get_resource_type():
	return "PackedScene"

func _get_preset_count():
	return 1

func _get_preset_name(preset):
	return "RTS Unit Preset"

func _get_import_options(path, preset_index):
	return []

func import_unit(source_file: String, save_path: String) -> String:
	var packed_scene = _build_scene(source_file)
	if packed_scene == null:
		return ""
	var scene_path = save_path
	ResourceSaver.save(packed_scene, scene_path)
	return scene_path

func _import(source_file, save_path, options, platform_variants, gen_files):
	var packed_scene = _build_scene(source_file)
	if packed_scene == null:
		return ERR_FILE_CORRUPT
	var scene_path = "%s.%s" % [save_path, _get_save_extension()]
	var error = ResourceSaver.save(packed_scene, scene_path)
	if error != OK:
		return error
	gen_files[scene_path] = scene_path
	return OK

func _build_scene(source_file: String) -> PackedScene:
	var gltf_scene = load(source_file)
	if gltf_scene == null:
		return null

	var gltf_instance = gltf_scene.instantiate()

	var toml_path = source_file.get_base_dir() + "/" + source_file.get_basename().get_file() + ".toml"
	var unit_config = _parse_toml(toml_path) if FileAccess.file_exists(toml_path) else _get_default_config()

	var root = RTS_Entity.new()
	root.name = source_file.get_basename().get_file().capitalize()

	for child in gltf_instance.get_children():
		gltf_instance.remove_child(child)
		root.add_child(child)
		child.owner = root
		_set_owner_recursive(child, root)

	gltf_instance.queue_free()

	var chassis_mesh = _find_mesh_instance_by_name(root, "chassis")

	var linker_script = load(COMPONENT_LINKER_SCRIPT_PATH)
	var attack_range = unit_config.get("weapon", {}).get("range", 3.0)

	var box_shape = null
	var box_center = Vector3.ZERO
	if chassis_mesh:
		var aabb = chassis_mesh.mesh.get_aabb()
		var transformed_aabb = _transform_aabb(aabb, chassis_mesh.transform)
		box_shape = BoxShape3D.new()
		box_shape.size = transformed_aabb.size
		box_center = transformed_aabb.get_center()

	var entity_collision = CollisionShape3D.new()
	entity_collision.name = "CollisionShape3D"
	if box_shape:
		entity_collision.shape = box_shape
		entity_collision.transform.origin = box_center
	else:
		var fallback = SphereShape3D.new()
		fallback.radius = unit_config.get("collision", {}).get("radius", 0.35)
		entity_collision.shape = fallback
		entity_collision.transform.origin.y = 0.25
	root.add_child(entity_collision)
	entity_collision.owner = root

	var vos = VisibleOnScreenNotifier3D.new()
	vos.name = "VisibleOnScreenNotifier3D"
	if chassis_mesh:
		vos.aabb = chassis_mesh.mesh.get_aabb()
	else:
		vos.aabb = AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))
	root.add_child(vos)
	vos.owner = root

	var areas_node = Node3D.new()
	areas_node.name = "Areas"
	root.add_child(areas_node)
	areas_node.owner = root

	var steering_area = Area3D.new()
	steering_area.name = "Steering"
	steering_area.set_script(linker_script)
	areas_node.add_child(steering_area)
	steering_area.owner = areas_node

	var steering_collision = CollisionShape3D.new()
	steering_collision.name = "SteeringCollision"
	if box_shape:
		steering_collision.shape = box_shape
		steering_collision.transform.origin = box_center
	else:
		var s = SphereShape3D.new()
		s.radius = unit_config.get("collision", {}).get("radius", 0.35) * 1.2
		steering_collision.shape = s
		steering_collision.transform.origin.y = 0.25
	steering_area.add_child(steering_collision)
	steering_collision.owner = steering_area

	var defense_area = Area3D.new()
	defense_area.name = "Defense"
	defense_area.set_script(linker_script)
	areas_node.add_child(defense_area)
	defense_area.owner = areas_node

	var defense_collision = CollisionShape3D.new()
	defense_collision.name = "DefenseCollision"
	if box_shape:
		defense_collision.shape = box_shape
		defense_collision.transform.origin = box_center
	else:
		var s = SphereShape3D.new()
		s.radius = unit_config.get("collision", {}).get("radius", 0.35)
		defense_collision.shape = s
		defense_collision.transform.origin.y = 0.25
	defense_area.add_child(defense_collision)
	defense_collision.owner = defense_area

	var pickable_body = StaticBody3D.new()
	pickable_body.name = "Pickable"
	pickable_body.collision_layer = 0
	pickable_body.collision_mask = 0
	pickable_body.set_script(linker_script)
	areas_node.add_child(pickable_body)
	pickable_body.owner = areas_node

	var pickable_collision = CollisionShape3D.new()
	pickable_collision.name = "PickableCollision"
	if box_shape:
		pickable_collision.shape = box_shape
		pickable_collision.transform.origin = box_center
	else:
		var s = SphereShape3D.new()
		s.radius = unit_config.get("collision", {}).get("radius", 0.35)
		pickable_collision.shape = s
		pickable_collision.transform.origin.y = 0.25
	pickable_body.add_child(pickable_collision)
	pickable_collision.owner = pickable_body

	var scan_area = Area3D.new()
	scan_area.name = "Scan"
	scan_area.set_script(linker_script)
	areas_node.add_child(scan_area)
	scan_area.owner = areas_node

	var scan_collision = CollisionShape3D.new()
	var scan_shape = SphereShape3D.new()
	scan_shape.radius = attack_range
	scan_collision.shape = scan_shape
	scan_area.add_child(scan_collision)
	scan_collision.owner = scan_area

	var weapon_area = Area3D.new()
	weapon_area.name = "Weapon"
	weapon_area.set_script(linker_script)
	areas_node.add_child(weapon_area)
	weapon_area.owner = areas_node

	var weapon_collision = CollisionShape3D.new()
	var weapon_shape = SphereShape3D.new()
	weapon_shape.radius = attack_range
	weapon_collision.shape = weapon_shape
	weapon_area.add_child(weapon_collision)
	weapon_collision.owner = weapon_area

	var visual = RTS_VisualComponent.new()
	visual.name = "VisualComponent"
	root.add_child(visual)
	visual.owner = root

	var mesh_nodes: Array[MeshInstance3D] = []
	_collect_mesh_recursive(root, mesh_nodes)
	for mesh in mesh_nodes:
		if mesh.get_parent() == root:
			root.remove_child(mesh)
			visual.add_child(mesh)
			mesh.owner = visual
	visual.meshes = mesh_nodes

	var nav_agent = NavigationAgent3D.new()
	nav_agent.name = "NavigationAgent3D"
	nav_agent.path_desired_distance = 0.25
	nav_agent.target_desired_distance = 0.25
	nav_agent.path_height_offset = 0.2
	nav_agent.neighbor_distance = 3.0
	nav_agent.max_neighbors = 8
	root.add_child(nav_agent)
	nav_agent.owner = root

	var selection_cone = MeshInstance3D.new()
	selection_cone.name = "SelectionCone"
	root.add_child(selection_cone)
	selection_cone.owner = root

	var hover_quad = MeshInstance3D.new()
	hover_quad.name = "HoverQuad"
	hover_quad.cast_shadow = 0
	root.add_child(hover_quad)
	hover_quad.owner = root

	var selectable = RTS_Selectable.new()
	selectable.name = "Selectable"
	root.add_child(selectable)
	selectable.owner = root
	selectable.hover_quad = hover_quad
	selectable.selection_cone = selection_cone

	var pickable = RTS_PickablePhysicsComponent.new()
	pickable.name = "Pickable"
	selectable.add_child(pickable)
	pickable.owner = selectable
	pickable.selectable = selectable
	pickable.static_body = pickable_body
	pickable_body.component = pickable

	var boxable = RTS_BoxableComponent.new()
	boxable.name = "Boxable"
	selectable.add_child(boxable)
	boxable.owner = selectable
	boxable.collision_shape = pickable_collision

	selectable.pickable = pickable
	selectable.boxable = boxable

	var movable = RTS_Movable.new()
	movable.name = "Movable"
	root.add_child(movable)
	movable.owner = root
	movable.pivot = visual
	movable.steering = steering_area
	movable.nav_agent = nav_agent
	movable.speed = unit_config.get("unit", {}).get("speed", 3.5)
	movable.separation_multiplier = 10.0
	steering_area.component = movable

	var attack = RTS_AttackComponent.new()
	attack.name = "Attack"
	root.add_child(attack)
	attack.owner = root
	scan_area.component = attack
	weapon_area.component = attack

	var weapon = RTS_InstantDamageWeapon.new()
	weapon.name = "InstantDamageWeapon"
	attack.add_child(weapon)
	weapon.owner = attack
	weapon.from = root
	weapon.attack = attack
	weapon.weapon_area = weapon_area
	weapon.scan_area = scan_area
	weapon.cooldown_duration = unit_config.get("weapon", {}).get("cooldown", 0.61)
	weapon.set_component_active_on_ready = false

	var damage_dealer = RTS_DamageDealer.new()
	damage_dealer.name = "DamageDealer"
	weapon.add_child(damage_dealer)
	damage_dealer.owner = weapon
	damage_dealer.publisher = root
	damage_dealer.from = root
	damage_dealer.damage = unit_config.get("weapon", {}).get("damage", 6.0)

	weapon.damage_dealers = [damage_dealer]

	var attack_variant = RTS_DefaultAttackVariant.new()
	attack_variant.name = "DefaultAttackVariant"
	attack.add_child(attack_variant)
	attack_variant.owner = attack
	attack_variant.behaviour = attack
	attack_variant.set_component_active_on_ready = false

	attack.variant_to_activate_on_ready = attack_variant
	attack.weapon_to_activate_on_ready = weapon

	var health = Node3D.new()
	health.set_script(load("res://addons/godot-rts-entity-controller/components/scripts/RTS_Health.gd"))
	health.name = "Health"
	root.add_child(health)
	health.owner = root
	health.max_health = unit_config.get("health", {}).get("max", 100)
	health.current_health = unit_config.get("health", {}).get("max", 100)

	var defense = RTS_Defense.new()
	defense.name = "ComponentDefense"
	root.add_child(defense)
	defense.owner = root
	defense.area = defense_area
	defense_area.component = defense

	var patrol = RTS_PatrolAbility.new()
	patrol.name = "PatrolAbility"
	root.add_child(patrol)
	patrol.owner = root

	var move = RTS_MoveAbility.new()
	move.name = "MoveAbility"
	root.add_child(move)
	move.owner = root

	var stop = StopAbility.new()
	stop.name = "StopAbility"
	root.add_child(stop)
	stop.owner = root

	var hold = RTS_HoldAbility.new()
	hold.name = "HoldAbility"
	root.add_child(hold)
	hold.owner = root

	var attack_move = RTS_AttackAbility.new()
	attack_move.name = "AttackMoveAbility"
	root.add_child(attack_move)
	attack_move.owner = root

	root.selectable = selectable
	root.movable = movable
	root.defense = defense
	root.attack = attack
	root.health = health
	root.visible_on_screen = vos
	root.visuals = visual
	root.entity_collider = entity_collision

	var packed_scene = PackedScene.new()
	packed_scene.pack(root)
	root.queue_free()

	return packed_scene

func _set_owner_recursive(node: Node, owner: Node):
	node.owner = owner
	for child in node.get_children():
		_set_owner_recursive(child, owner)

func _parse_toml(path: String) -> Dictionary:
	var file = FileAccess.open(path, FileAccess.READ)
	var content = file.get_as_text()
	var result = {}
	var current_section = ""

	for line in content.split("\n"):
		line = line.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue

		if line.begins_with("[") and line.ends_with("]"):
			current_section = line.substr(1, line.length() - 2)
			if not result.has(current_section):
				result[current_section] = {}
			continue

		if "=" in line and current_section:
			var parts = line.split("=", true, 1)
			var key = parts[0].strip_edges()
			var value_str = parts[1].strip_edges()
			result[current_section][key] = _parse_value(value_str)

	return result

func _parse_value(value_str: String):
	if value_str.begins_with('"') and value_str.ends_with('"'):
		return value_str.substr(1, value_str.length() - 2)
	elif value_str == "true":
		return true
	elif value_str == "false":
		return false
	elif value_str.is_valid_float():
		return value_str.to_float()
	elif value_str.is_valid_int():
		return value_str.to_int()
	return value_str

func _get_default_config() -> Dictionary:
	return {
		"unit": {"speed": 3.5},
		"health": {"max": 100},
		"collision": {"radius": 0.35},
		"weapon": {"damage": 6.0, "cooldown": 0.61, "range": 3.0}
	}


func _collect_mesh_recursive(node: Node, result: Array[MeshInstance3D]):
	if node is MeshInstance3D:
		result.append(node)
	for child in node.get_children():
		_collect_mesh_recursive(child, result)

func _find_mesh_instance_by_name(node: Node, target_name: String) -> MeshInstance3D:
	if node is MeshInstance3D and node.name.to_lower() == target_name.to_lower():
		return node
	for child in node.get_children():
		var result = _find_mesh_instance_by_name(child, target_name)
		if result:
			return result
	return null

func _transform_aabb(aabb: AABB, transform: Transform3D) -> AABB:
	var vertices = [
		transform * Vector3(aabb.position.x, aabb.position.y, aabb.position.z),
		transform * Vector3(aabb.position.x + aabb.size.x, aabb.position.y, aabb.position.z),
		transform * Vector3(aabb.position.x, aabb.position.y + aabb.size.y, aabb.position.z),
		transform * Vector3(aabb.position.x, aabb.position.y, aabb.position.z + aabb.size.z),
		transform * Vector3(aabb.position.x + aabb.size.x, aabb.position.y + aabb.size.y, aabb.position.z),
		transform * Vector3(aabb.position.x, aabb.position.y + aabb.size.y, aabb.position.z + aabb.size.z),
		transform * Vector3(aabb.position.x + aabb.size.x, aabb.position.y, aabb.position.z + aabb.size.z),
		transform * Vector3(aabb.position.x + aabb.size.x, aabb.position.y + aabb.size.y, aabb.position.z + aabb.size.z)
	]

	var new_aabb = AABB(vertices[0], Vector3.ZERO)
	for vertex in vertices:
		new_aabb = new_aabb.expand(vertex)
	return new_aabb

func _create_collision_from_mesh(mesh_instance: MeshInstance3D, config: Dictionary) -> CollisionShape3D:
	var collision_shape = CollisionShape3D.new()
	var mesh = mesh_instance.mesh

	var aabb = mesh.get_aabb()

	var transformed_aabb = _transform_aabb(aabb, mesh_instance.transform)
	var size = transformed_aabb.size
	var center = transformed_aabb.get_center()

	var collision_type = config.get("collision", {}).get("type", "auto")

	match collision_type:
		"box":
			var box_shape = BoxShape3D.new()
			box_shape.size = size
			collision_shape.shape = box_shape
			collision_shape.transform.origin = center

		"cylinder":
			var cylinder_shape = CylinderShape3D.new()
			cylinder_shape.radius = max(size.x, size.z) / 2.0
			cylinder_shape.height = size.y
			collision_shape.shape = cylinder_shape
			collision_shape.transform.origin = center

		"sphere":
			var sphere_shape = SphereShape3D.new()
			sphere_shape.radius = max(size.x, max(size.y, size.z)) / 2.0
			collision_shape.shape = sphere_shape
			collision_shape.transform.origin = center

		"capsule":
			var capsule_shape = CapsuleShape3D.new()
			capsule_shape.radius = max(size.x, size.z) / 2.0
			capsule_shape.height = size.y
			collision_shape.shape = capsule_shape
			collision_shape.transform.origin = center

		"convex":
			var convex_shape = ConvexPolygonShape3D.new()
			var mesh_data_tool = MeshDataTool.new()
			mesh_data_tool.create_from_surface(mesh, 0)

			var vertices = []
			for i in range(mesh_data_tool.get_vertex_count()):
				var vertex = mesh_data_tool.get_vertex(i)
				var transformed_vertex = mesh_instance.transform * vertex
				vertices.append(transformed_vertex)

			convex_shape.set_points(vertices)
			collision_shape.shape = convex_shape
			collision_shape.transform.origin = Vector3.ZERO

		_:
			# "auto" or unknown collision types default to box shape
			var box_shape = BoxShape3D.new()
			box_shape.size = size
			collision_shape.shape = box_shape
			collision_shape.transform.origin = center

	return collision_shape

func _create_default_collision(config: Dictionary) -> CollisionShape3D:
	var collision_shape = CollisionShape3D.new()
	var radius = config.get("collision", {}).get("radius", 0.35)
	var sphere_shape = SphereShape3D.new()
	sphere_shape.radius = radius
	collision_shape.shape = sphere_shape
	collision_shape.transform.origin.y = 0.25
	return collision_shape
