@tool
class_name RTS_ExtendedObstacle extends RTS_NavigationObstacle

@export var auto_generate_on_ready: bool = false
@export var height_offset: float = 0.0

@export_tool_button("Rebuild Array", "Reload") var rebuild_action = rebuild_array

func rebuild_array():
	calculate_from_parent()

func _get_property_list():
	var properties = []
	properties.append({
		"name": "calculate_button",
		"type": TYPE_NIL,
		"usage": PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_GROUP,
		"hint_string": "Calculate from Parent"
	})
	return properties

func _property_can_revert(property: StringName) -> bool:
	return property == "calculate_button"

func _property_get_revert(property: StringName):
	if property == "calculate_button":
		calculate_from_parent()
	return null

func calculate_from_parent():
	if not get_parent():
		push_warning("NavigationObstacle3D: No parent node found")
		return
	
	var vertices = PackedVector3Array()
	var height = 0.0
	
	# Search for geometry in parent and its children
	vertices = collect_geometry_vertices(get_parent(), height)
	
	if vertices.size() >= 3:
		# Center the vertices around origin
		vertices = center_vertices(vertices)
		self.vertices = vertices
		
		# Set obstacle height from bounds
		var bounds = get_bounds_from_vertices(vertices)
		self.height = bounds.y
		
		# Position obstacle at correct Y level
		var world_bounds = get_world_bounds_from_parent(get_parent())
		global_position.y = world_bounds.position.y + bounds.y / 2.0 + height_offset
		
		print("NavigationObstacle3D: Generated polygon with ", vertices.size(), " vertices")
	else:
		push_warning("NavigationObstacle3D: Not enough vertices found (need at least 3)")

func collect_geometry_vertices(node: Node, total_height: float) -> PackedVector3Array:
	var all_vertices = PackedVector3Array()
	
	# Check MeshInstance3D
	if node is MeshInstance3D and node.mesh:
		var mesh_vertices = get_vertices_from_mesh(node.mesh)
		all_vertices.append_array(mesh_vertices)
	
	# Check CollisionShape3D
	elif node is CollisionShape3D and node.shape:
		var shape_vertices = get_vertices_from_shape(node.shape)
		all_vertices.append_array(shape_vertices)
	
	# Check CollisionPolygon3D
	elif node is CollisionPolygon3D:
		var poly = node as CollisionPolygon3D
		if poly.polygon.size() >= 3:
			for point in poly.polygon:
				# Convert 2D polygon points to 3D with depth
				all_vertices.append(Vector3(point.x, 0, point.y))
	
	# Recursively check children
	for child in node.get_children():
		var child_vertices = collect_geometry_vertices(child, total_height)
		if child is Node3D:
			for v in child_vertices:
				all_vertices.append(child.transform * v)
		else:
			all_vertices.append_array(child_vertices)
	
	return all_vertices

func get_vertices_from_mesh(mesh: Mesh) -> PackedVector3Array:
	var vertices = PackedVector3Array()
	var aabb = mesh.get_aabb()
	var min_point = aabb.position
	var max_point = aabb.position + aabb.size
	
	# Create outline from AABB (8 corners projected to XZ plane with extremes)
	var outline_points = [
		Vector3(min_point.x, 0, min_point.z),
		Vector3(max_point.x, 0, min_point.z),
		Vector3(max_point.x, 0, max_point.z),
		Vector3(min_point.x, 0, max_point.z),
	]
	
	# Add more points for complex meshes (optional)
	#if mesh is ArrayMesh:
		#var arrays = mesh.surface_get_arrays(0)
		#if arrays.size() > Mesh.ARRAY_VERTEX:
			#var mesh_vertices = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			#var unique_xz = {}
			#
			## Sample vertices to find outline extremes
			#for v in mesh_vertices:
				#var key = Vector2(v.x, v.z).snapped(Vector2(0.1, 0.1))
				#if not unique_xz.has(key):
					#unique_xz[key] = true
					#vertices.append(Vector3(v.x, 0, v.z))
			#
			#if vertices.size() > 0:
				#return simplify_vertices(vertices, 0.2)
	
	return outline_points

func get_vertices_from_shape(shape: Shape3D) -> PackedVector3Array:
	var vertices = PackedVector3Array()
	
	if shape is BoxShape3D:
		var half = shape.size * 0.5
		vertices = PackedVector3Array([
			Vector3(-half.x, 0, -half.z),
			Vector3( half.x, 0, -half.z),
			Vector3( half.x, 0,  half.z),
			Vector3(-half.x, 0,  half.z)
		])
	
	elif shape is SphereShape3D:
		var radius = shape.radius
		var segments = 12
		for i in range(segments):
			var angle = i * PI * 2 / segments
			vertices.append(Vector3(cos(angle) * radius, 0, sin(angle) * radius))
	
	elif shape is CylinderShape3D:
		var radius = shape.radius
		var segments = 12
		for i in range(segments):
			var angle = i * PI * 2 / segments
			vertices.append(Vector3(cos(angle) * radius, 0, sin(angle) * radius))
	
	elif shape is CapsuleShape3D:
		var radius = shape.radius
		var segments = 12
		for i in range(segments):
			var angle = i * PI * 2 / segments
			vertices.append(Vector3(cos(angle) * radius, 0, sin(angle) * radius))
	
	return vertices

func center_vertices(vertices: PackedVector3Array) -> PackedVector3Array:
	if vertices.is_empty():
		return vertices
	
	# Find bounds
	var min_x = INF
	var max_x = -INF
	var min_z = INF
	var max_z = -INF
	var min_y = INF
	var max_y = -INF
	
	for v in vertices:
		min_x = min(min_x, v.x)
		max_x = max(max_x, v.x)
		min_z = min(min_z, v.z)
		max_z = max(max_z, v.z)
		min_y = min(min_y, v.y)
		max_y = max(max_y, v.y)
	
	var center_x = (min_x + max_x) / 2.0
	var center_z = (min_z + max_z) / 2.0
	
	# Center the vertices
	var centered = PackedVector3Array()
	for v in vertices:
		centered.append(Vector3(v.x - center_x, v.y, v.z - center_z))
	
	return simplify_vertices(centered, 0.1)

func simplify_vertices(vertices: PackedVector3Array, tolerance: float) -> PackedVector3Array:
	if vertices.size() <= 3:
		return vertices
	
	# Simple Douglas-Peucker-like simplification for XZ plane
	var simplified = PackedVector3Array()
	simplified.append(vertices[0])
	
	var last_angle = 0.0
	for i in range(1, vertices.size() - 1):
		var prev = vertices[i-1]
		var curr = vertices[i]
		var next = vertices[i+1]
		
		var angle1 = atan2(curr.z - prev.z, curr.x - prev.x)
		var angle2 = atan2(next.z - curr.z, next.x - curr.x)
		var angle_diff = abs(angle2 - angle1)
		
		if angle_diff > tolerance:
			simplified.append(curr)
	
	simplified.append(vertices[-1])
	
	# Remove duplicate close points
	var cleaned = PackedVector3Array()
	for v in simplified:
		if cleaned.is_empty() or cleaned[-1].distance_squared_to(v) > 0.01:
			cleaned.append(v)
	
	return cleaned

func get_bounds_from_vertices(vertices: PackedVector3Array) -> Vector3:
	if vertices.is_empty():
		return Vector3.ZERO
	
	var min_x = INF
	var max_x = -INF
	var min_z = INF
	var max_z = -INF
	var min_y = INF
	var max_y = -INF
	
	for v in vertices:
		min_x = min(min_x, v.x)
		max_x = max(max_x, v.x)
		min_z = min(min_z, v.z)
		max_z = max(max_z, v.z)
		min_y = min(min_y, v.y)
		max_y = max(max_y, v.y)
	
	return Vector3(max_x - min_x, max_y - min_y, max_z - min_z)

func get_world_bounds_from_parent(parent: Node) -> AABB:
	var min_bounds = Vector3(INF, INF, INF)
	var max_bounds = Vector3(-INF, -INF, -INF)
	
	# Simple world bounds collection
	return collect_bounds(parent, min_bounds, max_bounds)
	
	return AABB(min_bounds, max_bounds - min_bounds)

func collect_bounds(node: Node, min_bounds: Vector3, max_bounds: Vector3) -> AABB: 
	if node is MeshInstance3D and node.mesh:
		var aabb = node.mesh.get_aabb()
		var global_min = node.to_global(aabb.position)
		var global_max = node.to_global(aabb.position + aabb.size)
		min_bounds = min_bounds.min(global_min)
		max_bounds = max_bounds.max(global_max)
	
	for child in node.get_children():
		var child_aabb = collect_bounds(child, min_bounds, max_bounds)
		min_bounds = min_bounds.min(child_aabb.position)
		max_bounds = max_bounds.max(child_aabb.position + child_aabb.size)
	return AABB(min_bounds, max_bounds - min_bounds)

func _ready():
	if Engine.is_editor_hint():
		return  # Don't run in editor
	
	if auto_generate_on_ready and vertices.is_empty():
		calculate_from_parent()
