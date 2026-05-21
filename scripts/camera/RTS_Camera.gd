class_name RTS_Camera extends Node3D

enum ScrollMode { SCROLL_NONE, SCROLL_KEY, SCROLL_RMB, SCROLL_SCREENEDGE }
enum ShakeIntensity { SUBTLE, NORMAL, STRONG, SEVERE, CINE_EXTREME, CINE_INSANE }

signal camera_bookmark_saved(index: int)
signal camera_bookmark_restored(index: int)
signal camera_home_pressed
signal camera_backspace_pressed
signal camera_shutter_triggered
signal camera_fade_requested(duration: float, direction: int)
signal camera_enabled_changed(enabled: bool)

@export_group("Camera Node")
@export var camera: Camera3D

@export_group("Orbit Parameters")
@export var focus_point: Vector3 = Vector3.ZERO
@export var _distance: float = 40.0
@export var _yaw: float = 45.0
@export var _pitch: float = 45.0

@export_group("Limits")
@export var min_distance: float = 10.0
@export var max_distance: float = 80.0
@export var min_pitch: float = 15.0
@export var max_pitch: float = 75.0

@export_group("Pan")
@export var pan_speed: float = 50.0
@export var pan_inertia: float = 0.92

@export_group("Rotation")
@export var rotation_speed: float = 120.0
@export var rotation_inertia: float = 0.90

@export_group("Zoom")
@export var zoom_speed: float = 20.0
@export var zoom_inertia: float = 0.90
@export var horizontal_scroll_speed_factor: float = 1.0
@export var vertical_scroll_speed_factor: float = 1.0

@export_group("Edge Pan")
@export var edge_margin: float = 15.0
@export var edge_pan_speed: float = 50.0

@export_group("Keyboard")
@export var keyboard_pan_speed: float = 60.0
@export var keyboard_scroll_factor: float = 1.5

@export_group("Audio")
@export var audio_listener: AudioListener3D
@export var audio_listener_max_height: float = 10.0

@export_group("Shake")
@export var shake_intensities: Dictionary = {
	ShakeIntensity.SUBTLE: 0.5,
	ShakeIntensity.NORMAL: 1.0,
	ShakeIntensity.STRONG: 2.0,
	ShakeIntensity.SEVERE: 4.0,
	ShakeIntensity.CINE_EXTREME: 8.0,
	ShakeIntensity.CINE_INSANE: 16.0
}
@export var max_shake_intensity: float = 10.0
@export var max_shake_range: float = 100.0
@export var camera_adjust_speed: float = 4.0

@export_group("Input")
@export var disable_camera_movement: bool = false

var enabled: bool = true:
	set(val):
		enabled = val
		camera_enabled_changed.emit(enabled)

var current_scroll_mode: ScrollMode = ScrollMode.SCROLL_SCREENEDGE
var _pressed_keys: Dictionary = {}
var velocity: Vector3 = Vector3.ZERO
var zoom_velocity: float = 0.0
var yaw_velocity: float = 0.0
var pitch_velocity: float = 0.0
var screen_size: Vector2i = Vector2i.ZERO

var rmb_dragging: bool = false
var rmb_anchor: Vector2 = Vector2.ZERO
var rmb_start_yaw: float = 0.0
var rmb_start_pitch: float = 0.0

var mmb_dragging: bool = false
var mmb_anchor: Vector2 = Vector2.ZERO
var mmb_start_focus: Vector3 = Vector3.ZERO
var mmb_was_drag: bool = false

var bookmarks: Dictionary = {}

var boundaries: Array[Area3D] = []
var bounding_box: AABB = AABB()
var use_bounding_box: bool = false

var _tween: Tween
var _shake_offset: Vector3 = Vector3.ZERO
var _shake_decay: float = 0.0
var _shake_active: bool = false

var _following_target: Node3D = null
var _following_offset: Vector3 = Vector3.ZERO

var _time_multiplier: float = 1.0
var _unscaled_delta: float = 0.0
var _last_frame_time: int = -1

func _enter_tree():
	if RTS_EventBus.has_signal("set_camera_boundary"):
		RTS_EventBus.set_camera_boundary.connect(_on_set_camera_boundary)
	if RTS_EventBus.has_signal("set_camera_start_position"):
		RTS_EventBus.set_camera_start_position.connect(_on_camera_start_position)

func _ready():
	if not camera:
		camera = get_node_or_null("Camera3D") as Camera3D
	if not camera:
		camera = get_node_or_null("%Camera3D") as Camera3D
	if not camera:
		camera = get_viewport().get_camera_3d()

	var viewport = get_viewport()
	if viewport:
		screen_size = viewport.get_visible_rect().size
	_update_camera_transform()
	_update_audio_listener()

func set_focus_point(value: Vector3):
	focus_point = value
	_update_camera_transform()

func set_distance(value: float):
	_distance = clamp(value, min_distance, max_distance)
	_update_camera_transform()

func set_yaw(value: float):
	_yaw = wrap(value, 0.0, 360.0)
	_update_camera_transform()

func set_pitch(value: float):
	_pitch = clamp(value, min_pitch, max_pitch)
	_update_camera_transform()

func _update_camera_transform():
	if not camera:
		return
	var pitch_rad = deg_to_rad(_pitch)
	var yaw_rad = deg_to_rad(_yaw)

	var offset = Vector3(
		_distance * cos(pitch_rad) * sin(yaw_rad),
		_distance * sin(pitch_rad),
		_distance * cos(pitch_rad) * cos(yaw_rad)
	)
	camera.global_position = focus_point + offset + _shake_offset
	camera.look_at(focus_point)

func get_forward_vector() -> Vector3:
	var yaw_rad = deg_to_rad(_yaw)
	return Vector3(sin(yaw_rad), 0.0, cos(yaw_rad)).normalized()

func get_right_vector() -> Vector3:
	var yaw_rad = deg_to_rad(_yaw)
	return Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad)).normalized()

func _input(event: InputEvent):
	if disable_camera_movement or not enabled:
		return

	if event is InputEventMouseButton:
		_mouse_button_input(event)
	elif event is InputEventMouseMotion:
		_mouse_motion_input(event)
	elif event is InputEventKey:
		_keyboard_input(event)

func _mouse_button_input(event: InputEventMouseButton):
	if event.button_index == MOUSE_BUTTON_MIDDLE:
		if event.pressed:
			mmb_dragging = true
			mmb_was_drag = false
			mmb_anchor = event.position
			mmb_start_focus = focus_point
		else:
			mmb_dragging = false
			if not mmb_was_drag:
				reset_to_defaults()

	elif event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and not Input.is_action_pressed("rts_shift"):
			rmb_dragging = true
			rmb_anchor = event.position
			rmb_start_yaw = _yaw
			rmb_start_pitch = _pitch
		else:
			rmb_dragging = false

	if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
		zoom_in()
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
		zoom_out()

func _mouse_motion_input(event: InputEventMouseMotion):
	if mmb_dragging:
		var drag_dist = event.position.distance_to(mmb_anchor)
		if drag_dist > 3.0:
			mmb_was_drag = true
		var delta = event.position - mmb_anchor
		var world_delta = get_right_vector() * (-delta.x * 0.05 * (_distance / 40.0)) + \
						  get_forward_vector() * (delta.y * 0.05 * (_distance / 40.0))
		velocity = world_delta * 10.0

	if rmb_dragging:
		var delta = event.position - rmb_anchor
		_yaw = rmb_start_yaw - delta.x * 0.15
		_pitch = clamp(rmb_start_pitch + delta.y * 0.15, min_pitch, max_pitch)
		_update_camera_transform()

func _keyboard_input(event: InputEventKey):
	var just_pressed = event.pressed and not event.echo
	var just_released = not event.pressed and not event.echo

	if event.keycode == KEY_HOME and just_pressed:
		camera_home_pressed.emit()
	if event.keycode == KEY_BACKSPACE and just_pressed:
		camera_backspace_pressed.emit()
	if event.ctrl_pressed and event.keycode >= KEY_F1 and event.keycode <= KEY_F8 and just_pressed:
		var index = event.keycode - KEY_F1 + 1
		_save_bookmark(index)
	if not event.ctrl_pressed and event.keycode >= KEY_F1 and event.keycode <= KEY_F8 and just_pressed:
		var index = event.keycode - KEY_F1 + 1
		_restore_bookmark(index)

	var key = event.keycode
	if key == KEY_LEFT or key == KEY_A or key == KEY_RIGHT or key == KEY_D or key == KEY_UP or key == KEY_W or key == KEY_DOWN or key == KEY_S:
		if just_pressed:
			_pressed_keys[key] = true
		if just_released:
			_pressed_keys.erase(key)

func _process(delta):
	if not camera or disable_camera_movement or not enabled:
		return
	if not DisplayServer.window_is_focused():
		return

	_unscaled_delta = _calculate_unscaled_delta(delta)
	var effective_delta = _unscaled_delta * _time_multiplier

	_process_scroll(effective_delta)
	_process_inertia(effective_delta)
	_process_shake(effective_delta)
	_process_follow(effective_delta)

	_update_camera_transform()
	_update_audio_listener()

func _calculate_unscaled_delta(delta: float) -> float:
	if Engine.time_scale != 0:
		return delta / Engine.time_scale
	var now = Time.get_ticks_usec()
	if _last_frame_time < 0:
		_last_frame_time = now
		return delta
	var elapsed = (now - _last_frame_time) / 1000000.0
	_last_frame_time = now
	return clamp(elapsed, 0.0, 0.1)

func _process_scroll(delta):
	if rmb_dragging or mmb_dragging:
		return

	var direction = Vector3.ZERO
	var speed = 0.0

	if current_scroll_mode == ScrollMode.SCROLL_SCREENEDGE:
		var viewport = camera.get_viewport()
		if viewport:
			var mouse_pos = viewport.get_mouse_position()
			screen_size = viewport.get_visible_rect().size

			if mouse_pos.x < edge_margin:
				direction -= get_right_vector()
			elif mouse_pos.x > screen_size.x - edge_margin:
				direction += get_right_vector()

			if mouse_pos.y < edge_margin:
				direction += get_forward_vector()
			elif mouse_pos.y > screen_size.y - edge_margin:
				direction -= get_forward_vector()

			if direction != Vector3.ZERO:
				speed = edge_pan_speed * horizontal_scroll_speed_factor * (_distance / 40.0)
				if mouse_pos.y < edge_margin or mouse_pos.y > screen_size.y - edge_margin:
					speed *= vertical_scroll_speed_factor

	elif current_scroll_mode == ScrollMode.SCROLL_KEY:
		if _pressed_keys.has(KEY_LEFT) or _pressed_keys.has(KEY_A):
			direction -= get_right_vector()
		if _pressed_keys.has(KEY_RIGHT) or _pressed_keys.has(KEY_D):
			direction += get_right_vector()
		if _pressed_keys.has(KEY_UP) or _pressed_keys.has(KEY_W):
			direction += get_forward_vector()
		if _pressed_keys.has(KEY_DOWN) or _pressed_keys.has(KEY_S):
			direction -= get_forward_vector()

		if direction != Vector3.ZERO:
			speed = keyboard_pan_speed * keyboard_scroll_factor * (_distance / 40.0)

	if direction != Vector3.ZERO and speed > 0.0:
		velocity += direction.normalized() * speed * delta * 20.0

func _process_inertia(delta):
	if velocity.length() > 0.01:
		var new_pos = focus_point + velocity * delta
		if _is_inside_boundaries(new_pos):
			focus_point = new_pos
		else:
			focus_point = _constrain_to_boundaries(focus_point + velocity * delta)
		velocity *= pan_inertia
	else:
		velocity = Vector3.ZERO

	if abs(zoom_velocity) > 0.01:
		_distance = clamp(_distance + zoom_velocity * delta, min_distance, max_distance)
		zoom_velocity *= zoom_inertia
	else:
		zoom_velocity = 0.0

	if abs(pitch_velocity) > 0.01:
		_pitch = clamp(_pitch + pitch_velocity * delta, min_pitch, max_pitch)
		pitch_velocity *= rotation_inertia
	else:
		pitch_velocity = 0.0

func _process_shake(delta):
	if not _shake_active:
		return
	if _shake_decay > 0:
		_shake_offset = Vector3(
			randf_range(-max_shake_intensity, max_shake_intensity),
			randf_range(-max_shake_intensity, max_shake_intensity),
			randf_range(-max_shake_intensity, max_shake_intensity)
		) * _shake_decay
		_shake_decay = max(_shake_decay - delta * camera_adjust_speed, 0.0)
	else:
		_shake_active = false
		_shake_offset = Vector3.ZERO

func _process_follow(delta):
	if _following_target and is_instance_valid(_following_target):
		var target_pos = _following_target.global_position + _following_offset
		focus_point = focus_point.lerp(target_pos, 3.0 * delta)
		if focus_point.distance_to(target_pos) < 0.1:
			focus_point = target_pos

func zoom_in():
	zoom_velocity -= zoom_speed * keyboard_scroll_factor

func zoom_out():
	zoom_velocity += zoom_speed * keyboard_scroll_factor

func _save_bookmark(index: int):
	bookmarks[index] = {
		"focus": focus_point,
		"distance": _distance,
		"yaw": _yaw,
		"pitch": _pitch
	}
	camera_bookmark_saved.emit(index)

func _restore_bookmark(index: int):
	var bookmark = bookmarks.get(index)
	if not bookmark:
		return
	focus_point = bookmark["focus"]
	_distance = bookmark["distance"]
	_yaw = bookmark["yaw"]
	_pitch = bookmark["pitch"]
	velocity = Vector3.ZERO
	_update_camera_transform()
	camera_bookmark_restored.emit(index)

func set_scroll_mode(mode: ScrollMode):
	current_scroll_mode = mode

func _is_inside_boundaries(point: Vector3) -> bool:
	if use_bounding_box:
		return bounding_box.has_point(point)
	if boundaries.is_empty():
		return true
	for boundary in boundaries:
		if _is_point_in_boundary_area(point, boundary):
			return true
	return false

func _is_point_in_boundary_area(point: Vector3, boundary: Area3D) -> bool:
	var collision_shape = boundary.get_node_or_null("CollisionShape3D")
	if not collision_shape:
		return false
	var shape = collision_shape.shape as BoxShape3D
	if not shape:
		return false
	var point_in_local = collision_shape.to_local(point)
	var half = shape.size / 2.0
	return abs(point_in_local.x) <= half.x and abs(point_in_local.z) <= half.z

func _constrain_to_boundaries(point: Vector3) -> Vector3:
	if use_bounding_box:
		return Vector3(
			clamp(point.x, bounding_box.position.x, bounding_box.position.x + bounding_box.size.x),
			point.y,
			clamp(point.z, bounding_box.position.z, bounding_box.position.z + bounding_box.size.z)
		)
	for boundary in boundaries:
		var collision_shape = boundary.get_node_or_null("CollisionShape3D")
		if not collision_shape:
			continue
		var shape = collision_shape.shape as BoxShape3D
		if not shape:
			continue
		var point_in_local = collision_shape.to_local(point)
		var half = shape.size / 2.0
		if abs(point_in_local.x) <= half.x and abs(point_in_local.z) <= half.z:
			return point
	if boundaries.is_empty():
		return point
	var closest = boundaries[0]
	var closest_dist = INF
	for boundary in boundaries:
		var pos = boundary.global_position
		var d = point.distance_to(pos)
		if d < closest_dist:
			closest = boundary
			closest_dist = d
	var shape_node = closest.get_node_or_null("CollisionShape3D")
	if shape_node:
		var shape = shape_node.shape as BoxShape3D
		if shape:
			var local = shape_node.to_local(point)
			var half = shape.size / 2.0
			local.x = clamp(local.x, -half.x, half.x)
			local.z = clamp(local.z, -half.z, half.z)
			return shape_node.to_global(local)
	return point

func _on_set_camera_boundary(area: Area3D, value: bool):
	if value:
		if not boundaries.has(area):
			boundaries.append(area)
	else:
		boundaries.erase(area)

func _on_camera_start_position(start: Vector3):
	global_position = start
	focus_point = start
	_update_camera_transform()

func set_bounding_box(box: AABB):
	bounding_box = box
	use_bounding_box = true

func clear_bounding_box():
	use_bounding_box = false
	bounding_box = AABB()

func _update_audio_listener():
	if not audio_listener:
		return
	var zoom_percentage = (_distance - min_distance) / (max_distance - min_distance)
	var height = lerp(0.0, audio_listener_max_height, zoom_percentage)
	var pos = audio_listener.global_position
	audio_listener.global_position = Vector3(pos.x, height, pos.z)

# --- Public API: Script Actions ---

#func look_at(target: Vector3, up: Vector3 = Vector3(0, 1, 0), use_model_front: bool = false):
#	focus_point = target
#	velocity = Vector3.ZERO
#	_update_camera_transform()

func move_camera_to(target: Vector3, frames: int = 30, shutter: bool = false, orient: bool = false):
	_stop_tween()
	var duration = frames / 60.0
	_tween = create_tween()
	_tween.set_ease(Tween.EASE_IN_OUT)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ignore_time_scale(true)
	var start_focus = focus_point
	_tween.tween_method(func(t): focus_point = start_focus.lerp(target, t); _update_camera_transform(), 0.0, 1.0, duration)
	if shutter:
		_tween.tween_callback(func(): camera_shutter_triggered.emit())
	return _tween

func move_camera_along_waypoint_path(waypoints: Array[Vector3], frames: int = 60, shutter: bool = false, orient: bool = false):
	if waypoints.is_empty():
		return
	_stop_tween()
	var total_duration = frames / 60.0
	var segment_time = total_duration / waypoints.size()
	_tween = create_tween()
	_tween.set_ease(Tween.EASE_IN_OUT)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ignore_time_scale(true)
	var prev = focus_point
	for wp in waypoints:
		var start = prev
		var end = wp
		_tween.tween_method(func(t): focus_point = start.lerp(end, t); _update_camera_transform(), 0.0, 1.0, segment_time)
		prev = wp
	if shutter:
		_tween.tween_callback(func(): camera_shutter_triggered.emit())
	return _tween

func zoom_camera(final_zoom: float, ms: float = 500.0):
	_stop_tween()
	_tween = create_tween()
	_tween.set_ease(Tween.EASE_OUT)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ignore_time_scale(true)
	var start_dist = _distance
	var target_dist = clamp(final_zoom, min_distance, max_distance)
	_tween.tween_method(func(t): _distance = lerp(start_dist, target_dist, t); _update_camera_transform(), 0.0, 1.0, ms / 1000.0)
	return _tween

func pitch_camera(final_pitch: float, ms: float = 500.0):
	_stop_tween()
	_tween = create_tween()
	_tween.set_ease(Tween.EASE_OUT)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ignore_time_scale(true)
	var start_pitch = _pitch
	var target_pitch = clamp(final_pitch, min_pitch, max_pitch)
	_tween.tween_method(func(t): _pitch = lerp(start_pitch, target_pitch, t); _update_camera_transform(), 0.0, 1.0, ms / 1000.0)
	return _tween

func rotate_camera(rotations: float, frames: float = 60.0):
	var duration = frames / 60.0
	var total_yaw = rotations * 360.0
	_stop_tween()
	_tween = create_tween()
	_tween.set_ease(Tween.EASE_IN_OUT)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ignore_time_scale(true)
	var start_yaw = _yaw
	_tween.tween_method(func(t): _yaw = start_yaw + total_yaw * t; _update_camera_transform(), 0.0, 1.0, duration)
	return _tween

func rotate_camera_toward_object(object_id: NodePath, ms: float = 500.0, hold_ms: float = 0.0):
	var obj = get_node_or_null(object_id)
	if not obj:
		return
	var target_pos = obj.global_position
	var dir_to_target = target_pos - focus_point
	dir_to_target.y = 0.0
	if dir_to_target.length() < 0.01:
		return
	var target_yaw = rad_to_deg(atan2(dir_to_target.x, dir_to_target.z))
	_stop_tween()
	_tween = create_tween()
	_tween.set_ease(Tween.EASE_OUT)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ignore_time_scale(true)
	var start_yaw = _yaw
	_tween.tween_method(func(t): _yaw = lerp_angle_deg(start_yaw, target_yaw, t); _update_camera_transform(), 0.0, 1.0, ms / 1000.0)
	if hold_ms > 0:
		_tween.tween_interval(hold_ms / 1000.0)
	return _tween

func shake(epicenter: Vector3, intensity: ShakeIntensity = ShakeIntensity.NORMAL):
	if not _shake_active:
		_shake_active = true
	var intensity_val = shake_intensities.get(intensity, 1.0)
	var distance_to_epicenter = focus_point.distance_to(epicenter)
	if distance_to_epicenter > max_shake_range:
		return
	var distance_factor = 1.0 - (distance_to_epicenter / max_shake_range)
	_shake_decay = clamp(intensity_val * distance_factor, 0.0, max_shake_intensity)

func set_camera_lock(target: Node3D):
	_following_target = target
	if target:
		_following_offset = focus_point - target.global_position

func release_camera_lock():
	_following_target = null

func follow_unit(unit: Node3D):
	set_camera_lock(unit)

func set_fade_parameters(frames: float, direction: int):
	camera_fade_requested.emit(frames / 60.0, direction)

func set_time_multiplier(multiple: float):
	_time_multiplier = max(multiple, 0.0)

func reset_to_defaults():
	focus_point = Vector3.ZERO
	_distance = 40.0
	_yaw = 45.0
	_pitch = 45.0
	velocity = Vector3.ZERO
	zoom_velocity = 0.0
	_shake_active = false
	_shake_offset = Vector3.ZERO
	_following_target = null
	_update_camera_transform()

func _stop_tween():
	if _tween:
		_tween.kill()
		_tween = null

func lerp_angle_deg(from: float, to: float, weight: float) -> float:
	var diff = fmod(to - from, 360.0)
	if diff > 180.0:
		diff -= 360.0
	elif diff < -180.0:
		diff += 360.0
	return from + diff * weight

func teleport_to(target: Vector3):
	focus_point = target
	velocity = Vector3.ZERO
	_update_camera_transform()

func is_inside_boundaries(point: Vector3) -> bool:
	return _is_inside_boundaries(point)

func get_save_state() -> Dictionary:
	return {
		"focus": focus_point,
		"distance": _distance,
		"yaw": _yaw,
		"pitch": _pitch,
		"bookmarks": bookmarks.duplicate(true)
	}

func restore_state(state: Dictionary):
	if state.is_empty():
		return
	focus_point = state.get("focus", focus_point)
	_distance = state.get("distance", _distance)
	_yaw = state.get("yaw", _yaw)
	_pitch = state.get("pitch", _pitch)
	bookmarks = state.get("bookmarks", {})
	velocity = Vector3.ZERO
	_update_camera_transform()
