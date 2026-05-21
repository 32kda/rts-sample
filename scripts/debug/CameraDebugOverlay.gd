extends Control

@export var camera_node: Camera3D
@export var rig_node: RTS_RaycastRig

var _label: Label

func _ready():
	_label = Label.new()
	_label.position = Vector2(16, 16)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(0, 1, 0.3, 0.9))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_label.add_theme_constant_override("outline_size", 2)
	add_child(_label)

func _process(_delta):
	if not camera_node:
		return

	var pos = camera_node.global_position
	var rot = camera_node.rotation_degrees
	var pitch = -rot.x
	var yaw = rot.y

	var lines = PackedStringArray()
	lines.append("Camera Pos:  (%.1f,  %.1f,  %.1f)" % [pos.x, pos.y, pos.z])
	lines.append("Pitch: %.1f   Yaw: %.1f" % [pitch, yaw])

	if rig_node:
		var rig_pos = rig_node.global_position
		lines.append("Rig Pos:    (%.1f,  %.1f,  %.1f)" % [rig_pos.x, rig_pos.y, rig_pos.z])

	_label.text = "\n".join(lines)
