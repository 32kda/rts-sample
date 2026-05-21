class_name RTS_RaycastRigEnhanced extends RTS_RaycastRig

const PITCH_MIN: float = -80.0
const PITCH_MAX: float = -40.0

@export var keyboard_pan_speed: float = 25.0
@export var pitch_clamp_min: float = PITCH_MIN
@export var pitch_clamp_max: float = PITCH_MAX

func _process(delta):
	if not lock_mouse or not RTS_Controls.is_enabled:
		return
	if not DisplayServer.window_is_focused():
		return

	if Engine.time_scale != 0:
		delta /= Engine.time_scale
	else:
		delta = RTS_Controls.time_utility.unscaled_delta

	var viewport = camera.get_viewport()
	var mouse_pos = viewport.get_mouse_position()
	screen_size = viewport.get_visible_rect().size

	var direction = Vector3.ZERO

	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direction.x -= 1
		direction.z += 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direction.x += 1
		direction.z -= 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direction.x += 1
		direction.z += 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direction.x -= 1
		direction.z -= 1

	if direction != Vector3.ZERO:
		direction = direction.normalized() * keyboard_pan_speed * delta
		var new_position = position + direction
		if is_inside_boundaries(new_position):
			position = new_position
		return

	direction = Vector3.ZERO
	if mouse_pos.x < edge_threshold:
		direction.x -= 1
		direction.z += 1
	elif mouse_pos.x > screen_size.x - edge_threshold:
		direction.x += 1
		direction.z -= 1

	if direction != Vector3.ZERO:
		direction = direction.normalized() * move_speed * delta
		var new_position = position + direction
		if is_inside_boundaries(new_position):
			position = new_position

	direction = Vector3.ZERO
	if mouse_pos.y < edge_threshold:
		direction.x += 1
		direction.z += 1
	elif mouse_pos.y > screen_size.y - edge_threshold:
		direction.x -= 1
		direction.z -= 1

	if direction != Vector3.ZERO:
		direction = direction.normalized() * move_speed * delta
		var new_position = position + direction
		if is_inside_boundaries(new_position):
			position = new_position


func _ready():
	super._ready()

func zoom_in():
	var new_size = cam_size - zoom_factor
	if new_size > min_size:
		cam_size = new_size
		camera.size = new_size
		camera.rotation.x -= 0.003
		camera.rotation.x = max(camera.rotation.x, deg_to_rad(pitch_clamp_min))
		camera.position.y = _camera_base_y * (cam_size / _camera_base_size)
		update_audio_listener_height()


func zoom_out():
	var new_size = cam_size + zoom_factor
	if new_size < max_size:
		cam_size = new_size
		camera.size = new_size
		camera.rotation.x += 0.003
		camera.rotation.x = min(camera.rotation.x, deg_to_rad(pitch_clamp_max))
		camera.position.y = _camera_base_y * (cam_size / _camera_base_size)
		update_audio_listener_height()
