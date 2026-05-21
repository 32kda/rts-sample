extends Node3D

@export var grid_step: float = 50.0
@export var grid_extent: float = 500.0
@export var height: float = 5.0
@export var font_size: int = 32
@export var label_color: Color = Color(1, 1, 1, 0.6)

func _ready():
	var x_range = range(-grid_extent, grid_extent + grid_step, grid_step)
	var z_range = range(-grid_extent, grid_extent + grid_step, grid_step)

	for x_val in x_range:
		for z_val in z_range:
			var label = Label3D.new()
			var world_x = int(global_position.x + x_val)
			var world_z = int(global_position.z + z_val)
			label.text = "(%d, %d)" % [world_x, world_z]
			label.position = Vector3(x_val, height, z_val)
			label.font_size = font_size
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.modulate = label_color
			label.no_depth_test = true
			add_child(label)
