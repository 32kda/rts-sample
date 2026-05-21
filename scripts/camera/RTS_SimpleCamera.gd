class_name RTS_SimpleCamera extends Camera3D


@export_group("Defaults")
@export var fov_default: float = 40.0
@export var yaw_default: float = 0.0
@export var pitch_default: float = -60.0
@export var distance_default: float = 50.0
@export var pivot_default: Vector3 = Vector3.ZERO

@export_group("Zoom")
@export var min_distance: float = 5.0
@export var max_distance: float = 200.0
@export var zoom_speed: float = 5.0
@export var zoom_inertia: float = 0.90

@export_group("Pan")
@export var pan_speed: float = 60.0
@export var pan_inertia: float = 0.92

@export_group("Edge Pan")
@export var edge_margin: float = 15.0
@export var edge_pan_speed: float = 50.0
@export var edge_pan_enabled: bool = true

@export_group("Rotation")
@export var yaw_rotation_speed: float = 0.3
@export var mmb_drag_threshold: float = 3.0


var pivot_point: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var pitch: float = -60.0
var distance: float = 50.0

var _velocity: Vector3 = Vector3.ZERO
var _zoom_velocity: float = 0.0
var _pressed_keys: Dictionary = {}

var _mmb_dragging: bool = false
var _mmb_anchor: Vector2 = Vector2.ZERO
var _mmb_start_yaw: float = 0.0
var _mmb_was_drag: bool = false


func _ready() -> void:
	fov = fov_default
	reset_to_defaults()


func _process(delta: float) -> void:
	if not DisplayServer.window_is_focused():
		return

	_process_scroll_input(delta)
	_process_inertia(delta)
	_update_camera_transform()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_mouse_button_input(event)
	elif event is InputEventMouseMotion:
		_mouse_motion_input(event)
	elif event is InputEventKey:
		_keyboard_input(event)


func _mouse_button_input(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_MIDDLE:
		if event.pressed:
			_mmb_dragging = true
			_mmb_was_drag = false
			_mmb_anchor = event.position
			_mmb_start_yaw = yaw
		else:
			_mmb_dragging = false
			if not _mmb_was_drag:
				reset_to_defaults()

	if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
		_zoom_velocity -= zoom_speed
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
		_zoom_velocity += zoom_speed


func _mouse_motion_input(event: InputEventMouseMotion) -> void:
	if _mmb_dragging:
		var drag_dist: float = event.position.distance_to(_mmb_anchor)
		if drag_dist > mmb_drag_threshold:
			_mmb_was_drag = true
		var delta: Vector2 = event.position - _mmb_anchor
		yaw = wrap(_mmb_start_yaw - delta.x * yaw_rotation_speed, 0.0, 360.0)


func _keyboard_input(event: InputEventKey) -> void:
	var just_pressed: bool = event.pressed and not event.echo
	var just_released: bool = not event.pressed and not event.echo

	var key: Key = event.keycode
	if key == KEY_LEFT or key == KEY_A or key == KEY_RIGHT or key == KEY_D or \
	   key == KEY_UP or key == KEY_W or key == KEY_DOWN or key == KEY_S:
		if just_pressed:
			_pressed_keys[key] = true
		if just_released:
			_pressed_keys.erase(key)


func _process_scroll_input(delta: float) -> void:
	if _mmb_dragging:
		return

	var direction: Vector3 = Vector3.ZERO

	if _pressed_keys.has(KEY_LEFT) or _pressed_keys.has(KEY_A):
		direction -= get_right_vector()
	if _pressed_keys.has(KEY_RIGHT) or _pressed_keys.has(KEY_D):
		direction += get_right_vector()
	if _pressed_keys.has(KEY_UP) or _pressed_keys.has(KEY_W):
		direction += get_forward_vector()
	if _pressed_keys.has(KEY_DOWN) or _pressed_keys.has(KEY_S):
		direction -= get_forward_vector()

	if direction != Vector3.ZERO:
		direction = direction.normalized()
		_velocity += direction * pan_speed * delta * 20.0
		return

	if edge_pan_enabled:
		var viewport: Viewport = get_viewport()
		if viewport:
			var mouse_pos: Vector2 = viewport.get_mouse_position()
			var screen_size: Vector2i = viewport.get_visible_rect().size

			if mouse_pos.x < edge_margin:
				direction -= get_right_vector()
			elif mouse_pos.x > screen_size.x - edge_margin:
				direction += get_right_vector()

			if mouse_pos.y < edge_margin:
				direction += get_forward_vector()
			elif mouse_pos.y > screen_size.y - edge_margin:
				direction -= get_forward_vector()

			if direction != Vector3.ZERO:
				direction = direction.normalized()
				_velocity += direction * edge_pan_speed * delta * 20.0


func _process_inertia(delta: float) -> void:
	if _velocity.length() > 0.01:
		pivot_point += _velocity * delta
		_velocity *= pan_inertia
	else:
		_velocity = Vector3.ZERO

	if abs(_zoom_velocity) > 0.01:
		distance = clamp(distance + _zoom_velocity * delta, min_distance, max_distance)
		_zoom_velocity *= zoom_inertia
	else:
		_zoom_velocity = 0.0


func _update_camera_transform() -> void:
	var elev_rad: float = deg_to_rad(-pitch)
	var yaw_rad: float = deg_to_rad(yaw)

	var offset: Vector3 = Vector3(
		distance * cos(elev_rad) * sin(yaw_rad),
		distance * sin(elev_rad),
		distance * cos(elev_rad) * cos(yaw_rad)
	)

	global_position = pivot_point + offset
	look_at(pivot_point)


func get_forward_vector() -> Vector3:
	var yaw_rad: float = deg_to_rad(yaw)
	return Vector3(sin(yaw_rad), 0.0, cos(yaw_rad)).normalized()


func get_right_vector() -> Vector3:
	var yaw_rad: float = deg_to_rad(yaw)
	return Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad)).normalized()


func reset_to_defaults() -> void:
	fov = fov_default
	pivot_point = pivot_default
	yaw = yaw_default
	pitch = pitch_default
	distance = distance_default
	_velocity = Vector3.ZERO
	_zoom_velocity = 0.0
	_update_camera_transform()
