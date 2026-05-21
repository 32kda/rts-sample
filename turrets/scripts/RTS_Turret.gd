class_name RTS_Turret
extends RTS_Component

# =============================================================================
# RTS_Turret - Turret rotation controller for RTS units.
#
# Drives the visual turret (yaw/pitch) to track enemy targets and movement
# waypoints. Integrates with RTS_Entity's AttackComponent for automatic
# target acquisition and with RTS_Movable for path-following behaviour.
#
# Node setup in the scene:
#   TurretYaw (Node3D, identity)    ← rotate this around Y for yaw
#     └── turret (MeshInstance3D)    ← baked 90° Y rotation from model
#           └── Muzzle (Node3D)      ← barrel tip for VFX origin
# =============================================================================

# -- Exported node references (set in scene or editor) ------------------------

## The pivot node whose rotation.y drives turret yaw. Must be a direct or
## indirect child of the unit model with identity or known initial rotation.
@export var turret_yaw_node: Node3D

## Optional barrel pitch node (child of yaw node). Rotated around X.
@export var turret_pitch_node: Node3D

## Configuration resource (turn rates, limits, idle behaviour).
@export var turret_data: TurretAIData

## Optional reference transform for angle calculations. Falls back to entity.
@export var reference_node: Node3D

## Barrel-tip marker, exposed for weapon/VFX scripts to read.
@export var muzzle_node: Node3D

# -- Signals ------------------------------------------------------------------

signal turret_rotated(old_angle: float, new_angle: float)
signal turret_pitched(old_pitch: float, new_pitch: float)
signal target_acquired(target: Node3D)
signal target_lost()

# -- Internal state -----------------------------------------------------------

## Current yaw angle (radians) — this is what gets written to turret_yaw_node.rotation.y.
var current_angle: float = 0.0
## Current pitch angle (radians) — written to turret_pitch_node.rotation.x.
var current_pitch: float = 0.0

## When non-null, the turret prioritises aiming at this object (an enemy entity).
var target_object: Node3D = null
## Fallback aim point (e.g. movement-path waypoint). Ignored while target_object is set.
var target_position: Vector3 = Vector3.ZERO
## Reserved for future use (forces attack even outside range).
var force_attacking: bool = false

# -- Finite state machine -----------------------------------------------------
# State flow:
#   IDLE -> IDLE_SCAN -> IDLE   (periodic scanning, only when do_idle_scan)
#   any  -> AIM                 (enemy enters scan radius)
#   AIM  -> HOLD -> RECENTER -> IDLE   (enemy lost, cooldown before recentering)
#   HOLD -> AIM                 (enemy re-acquired during hold window)

enum State { IDLE, IDLE_SCAN, AIM, RECENTER, HOLD }
var state: State = State.IDLE
## Seconds remaining in HOLD state before transitioning.
var hold_timer: float = 0.0

## Random countdown to the next idle scan sweep.
var _scan_timer: float = 0.0
## Target yaw angle for the current idle scan sweep.
var _scan_target_angle: float = 0.0
## Cached final waypoint from the last movement order. Used to resume
## path-tracking after an enemy is killed mid-route.
var _last_path_point: Vector3 = Vector3.ZERO

# =============================================================================
# Lifecycle
# =============================================================================

func _ready():
	super._ready()

	# Fallback config if none assigned in the scene.
	if not turret_data:
		turret_data = TurretAIData.new()

	# Start at the configured natural (centered) angles.
	current_angle = turret_data.natural_turret_angle
	current_pitch = turret_data.natural_turret_pitch

	# Respect the "start disabled" flag.
	if turret_data.initially_disabled and component_is_active:
		set_component_inactive()

	# Seed the idle-scan timer so it doesn't fire immediately on spawn.
	_reset_scan_timer()

	# Hook into the unit's movement system so we can point the turret
	# at the final waypoint while the unit is pathfinding.
	if entity and entity.movable:
		entity.movable.after_targets_added.connect(_on_movable_targets_added)
		entity.movable.final_target_reached.connect(_on_movable_target_reached)


func _process(delta: float):
	if not component_is_active or not turret_yaw_node:
		return

	# Each frame, check if the AttackComponent has a target for us.
	# This is how the turret automatically locks onto enemies.
	_update_target_from_entity()

	# Tick the finite state machine.
	_update_state(delta)

# =============================================================================
# Public API — called by external systems (entity, abilities, etc.)
# =============================================================================

## Point the turret at a specific entity (enemy). Takes priority over positions.
func set_target_object(victim: Node3D):
	if victim:
		# Enemy target always wins over a waypoint target.
		target_object = victim
		target_position = Vector3.ZERO
		force_attacking = false
		_set_state(State.AIM)
		target_acquired.emit(victim)
	else:
		# nil means "stop tracking the current object target".
		_clear_target()


## Point the turret at a world-space position (e.g. a path waypoint).
## Has NO effect while an object target (enemy) is active — enemies take priority.
func set_target_position(pos: Vector3):
	if target_object:
		return   # don't overwrite an active enemy target
	target_position = pos
	target_object = null
	force_attacking = false
	_set_state(State.AIM)


## Force the turret to return to its natural (centered) angle.
func recenter_turret():
	_set_state(State.RECENTER)

# =============================================================================
# Movement callbacks
# =============================================================================

## Fired when the unit receives new movement orders.
## We grab the FINAL waypoint so the turret looks ahead to the destination.
func _on_movable_targets_added(_movable: RTS_Movable, targets: Array):
	if targets.size() > 0:
		_last_path_point = targets[-1].pos
		# Only track the path if idle-scan behaviour is enabled.
		if turret_data.do_idle_scan:
			set_target_position(_last_path_point)


## Fired when the unit arrives at its final destination.
## Stop tracking the path and go back to idle / recentering.
func _on_movable_target_reached(_movable: RTS_Movable):
	_last_path_point = Vector3.ZERO
	if not target_object:
		if turret_data.do_idle_scan:
			_set_state(State.IDLE)
		else:
			_set_state(State.RECENTER)

# =============================================================================
# Target management helpers
# =============================================================================

## Called when the current aim target (object or position) is no longer valid.
## Decides what to do next based on do_idle_scan and cached movement state.
func _clear_target():
	if target_object:
		target_object = null
		target_lost.emit()

	if not turret_data.do_idle_scan:
		# No scanning behaviour — always recenter after losing target.
		_set_state(State.HOLD)
		hold_timer = turret_data.recenter_time
	elif _last_path_point != Vector3.ZERO:
		# Unit is still moving — resume tracking the final waypoint.
		target_position = _last_path_point
		_set_state(State.AIM)
	elif target_position != Vector3.ZERO:
		# Still have a valid position target, keep aiming.
		_set_state(State.AIM)
	else:
		# Nothing to track — start the "hold then recenter" sequence.
		_set_state(State.HOLD)
		hold_timer = turret_data.recenter_time


## Acquire the attack target from the entity's AttackComponent.
## Returns the target entity's Node3D, or null if no valid attack target.
func _get_attack_target_node() -> Node3D:
	var attack = entity.attack
	# Access current_target with .get() to avoid static type errors if the
	# AttackComponent is not the exact RTS_AttackComponent class at runtime.
	if attack.get("current_target") and is_instance_valid(attack.current_target):
		return attack.current_target.entity
	return null


## Each frame, poll the entity's AttackComponent. If it acquired an enemy,
## override whatever we were aiming at. If it lost the enemy, clear our
## object target so we can fall back to a position or idle.
func _update_target_from_entity():
	if not entity or not entity.attack:
		return
	var attack_target = _get_attack_target_node()
	if attack_target:
		# AttackComponent has a live enemy — lock onto it.
		if not target_object or target_object != attack_target:
			set_target_object(attack_target)
	elif target_object:
		# AttackComponent no longer has a target, but we're still
		# tracking an old one — release it.
		_clear_target()

# =============================================================================
# Finite state machine dispatcher
# =============================================================================

func _update_state(delta: float):
	match state:
		State.IDLE:
			_state_idle(delta)
		State.IDLE_SCAN:
			_state_idle_scan(delta)
		State.AIM:
			_state_aim(delta)
		State.RECENTER:
			_state_recenter(delta)
		State.HOLD:
			_state_hold(delta)


func _set_state(new_state: State):
	state = new_state
	# Reset the idle-scan timer every time we enter IDLE so scanning
	# doesn't start immediately — gives a natural pause.
	if state == State.IDLE:
		_reset_scan_timer()


func _reset_scan_timer():
	var interval = randf_range(
		turret_data.min_idle_scan_interval,
		turret_data.max_idle_scan_interval
	)
	_scan_timer = interval

# =============================================================================
# State: IDLE  (centered, waiting)
# =============================================================================

## While idle and do_idle_scan is enabled, count down to the next random
## scan sweep. When do_idle_scan is false the turret stays locked at its
## natural position indefinitely.
func _state_idle(delta: float):
	if not turret_data.do_idle_scan:
		return   # stay centered forever

	_scan_timer -= delta
	if _scan_timer <= 0.0:
		var min_a = turret_data.min_idle_scan_angle
		var max_a = turret_data.max_idle_scan_angle
		if min_a != 0.0 or max_a != 0.0:
			# Pick a random offset within the configured scan arc.
			var offset = randf_range(min_a, max_a)
			if randf() < 0.5:
				offset = -offset
			_scan_target_angle = turret_data.natural_turret_angle + offset
			_set_state(State.IDLE_SCAN)
		else:
			# Scan arc is zero — just reset the timer and stay idle.
			_reset_scan_timer()

# =============================================================================
# State: IDLE_SCAN  (casually rotating within the scan arc)
# =============================================================================

## Smoothly rotates the turret toward the randomly-chosen scan angle.
## Returns to IDLE when the angle is reached.
func _state_idle_scan(delta: float):
	var yaw_done = turn_towards_angle(_scan_target_angle, 0.5, delta)
	var pitch_done = true
	if turret_data.allows_pitch and turret_pitch_node:
		pitch_done = turn_towards_pitch(turret_data.natural_turret_pitch, 0.5, delta)
	if yaw_done and pitch_done:
		_set_state(State.IDLE)

# =============================================================================
# State: AIM  (actively tracking a target — enemy or waypoint)
# =============================================================================

func _state_aim(delta: float):
	var aim_pos = _get_current_aim_position()
	if aim_pos == Vector3.INF:
		# No valid target at all — release.
		_clear_target()
		return
	_aim_at_global_position(aim_pos, delta)


## Returns the world-space point the turret should currently aim at.
## Priority: object target (enemy) > position target (waypoint) > nothing.
func _get_current_aim_position() -> Vector3:
	if target_object and is_instance_valid(target_object):
		return target_object.global_position
	if target_position != Vector3.ZERO:
		return target_position
	# Vector3.INF is used as a sentinel — any valid target position is finite.
	return Vector3.INF


## Core aiming math — rotates the turret yaw (and optionally pitch) toward
## a world-space point.
##
## Uses the turret-yaw-node's own local frame so that the math stays correct
## regardless of entity rotation, world position, or the node's current yaw.
##
## Coordinate note:
##   The turret mesh (child of TurretYaw) has a baked -90° Y rotation
##   from the GLB import. The gun barrel extends in mesh-local -X —
##   verified by Muzzle at position X=-5.42 in the mesh's local space.
##   At TurretYaw.rotation.y = 0 this maps to parent -Z (Godot forward).
##   At yaw = theta the gun direction is (-sin(theta), 0, -cos(theta)).
##
##   Given a target at local-space direction (dx, 0, dz), the angle
##   that makes the gun face it is:  theta = atan2(-dx, -dz)
func _aim_at_global_position(global_pos: Vector3, delta: float):
	# ---- YAW ----
	# Convert the world-space target into the yaw-node's local frame.
	# to_local() undoes the node's current rotation, so the resulting
	# position tells us the OFFSET from the current yaw to the target.
	var local_target = turret_yaw_node.to_local(global_pos)
	var flat_yaw = Vector2(local_target.x, local_target.z)
	if flat_yaw.length_squared() > 0.0001:
		# Gun barrel at yaw=theta points along (-sin(theta), 0, -cos(theta)).
		# In local space, the target direction (dx, dz) requires the gun
		# to rotate by:  local_angle = atan2(-dx, -dz)
		var local_angle = atan2(-flat_yaw.x, -flat_yaw.y)
		# Convert the relative offset to an absolute desired yaw.
		var desired_yaw = _normalize_angle(current_angle + local_angle)
		turn_towards_angle(desired_yaw, 1.0, delta)

	# ---- PITCH (optional, e.g. artillery) ----
	if turret_data.allows_pitch and turret_pitch_node:
		var pitch_local = turret_pitch_node.to_local(global_pos)
		var horizontal = sqrt(pitch_local.x * pitch_local.x + pitch_local.z * pitch_local.z)
		if horizontal > 0.0001:
			var desired_pitch = atan2(pitch_local.y, horizontal)
			desired_pitch = clampf(desired_pitch, turret_data.min_pitch, PI * 0.5)
			turn_towards_pitch(desired_pitch, 1.0, delta)

# =============================================================================
# State: RECENTER  (returning to natural / centered position)
# =============================================================================

## Smoothly rotates back to the configured natural angles.
## Transitions to IDLE when aligned.
func _state_recenter(delta: float):
	var yaw_done = turn_towards_angle(turret_data.natural_turret_angle, 0.5, delta)
	var pitch_done = true
	if turret_data.allows_pitch and turret_pitch_node:
		pitch_done = turn_towards_pitch(turret_data.natural_turret_pitch, 0.5, delta)
	if yaw_done and pitch_done:
		_set_state(State.IDLE)

# =============================================================================
# State: HOLD  (brief pause after losing target, before recentering)
# =============================================================================

## Waits for the configured recenter_time, giving a chance to re-acquire
## the enemy before the turret starts recentering. This is the standard
## RTS "turret cooldown before rotating back" behaviour.
##
## When the timer expires:
##   - Moving + do_idle_scan → AIM at the cached final waypoint
##   - Stationary + do_idle_scan → IDLE (will start scanning soon)
##   - do_idle_scan disabled → RECENTER (stay centered)
func _state_hold(delta: float):
	hold_timer -= delta
	if hold_timer <= 0.0:
		var is_moving = _last_path_point != Vector3.ZERO
		if is_moving and turret_data.do_idle_scan:
			# Resume tracking the movement-path destination.
			target_position = _last_path_point
			_set_state(State.AIM)
		elif turret_data.do_idle_scan:
			# Not moving — go idle with scanning.
			_set_state(State.IDLE)
		else:
			# Scanning disabled entirely — always recenter.
			_set_state(State.RECENTER)

# =============================================================================
# Rotation helpers — step toward a target angle each frame
# =============================================================================

## Rotates turret_yaw_node.rotation.y toward desired_angle at a rate
## determined by turret_data.turn_rate * rate_modifier.
## Returns true when the angle is reached (within 0.01 rad tolerance).
func turn_towards_angle(desired_angle: float, rate_modifier: float, delta: float) -> bool:
	if not turret_yaw_node:
		return true

	desired_angle = _normalize_angle(desired_angle)
	var step = turret_data.turn_rate * rate_modifier * delta
	var diff = _normalize_angle(desired_angle - current_angle)
	var old_angle = current_angle

	if absf(diff) < step:
		current_angle = desired_angle   # snap to exact target
	else:
		current_angle += signf(diff) * step   # rotate at max speed

	current_angle = _normalize_angle(current_angle)
	turret_yaw_node.rotation.y = current_angle

	if absf(old_angle - current_angle) > 0.0001:
		turret_rotated.emit(old_angle, current_angle)

	return absf(_normalize_angle(current_angle - desired_angle)) < 0.01


## Same as turn_towards_angle but for the pitch axis (rotation.x).
func turn_towards_pitch(desired_pitch: float, rate_modifier: float, delta: float) -> bool:
	if not turret_data.allows_pitch or not turret_pitch_node:
		return true

	desired_pitch = _normalize_angle(desired_pitch)
	var step = turret_data.pitch_rate * rate_modifier * delta
	var diff = _normalize_angle(desired_pitch - current_pitch)
	var old_pitch = current_pitch

	if absf(diff) < step:
		current_pitch = desired_pitch
	else:
		current_pitch += signf(diff) * step

	current_pitch = _normalize_angle(current_pitch)
	turret_pitch_node.rotation.x = current_pitch

	if absf(old_pitch - current_pitch) > 0.0001:
		turret_pitched.emit(old_pitch, current_pitch)

	return absf(_normalize_angle(current_pitch - desired_pitch)) < 0.01


## Wraps an angle in radians to the range [-PI, PI].
func _normalize_angle(angle: float) -> float:
	return fmod(angle + PI, TAU) - PI

# =============================================================================
# Utility / query methods (used by external systems)
# =============================================================================

## Direction from the reference node (or entity) to the target, in world space.
func get_direction_to_target(target_pos: Vector3) -> Vector3:
	var ref = reference_node if reference_node else entity
	if not ref:
		return Vector3.FORWARD
	return (ref.global_transform.affine_inverse() * target_pos).normalized()


## Yaw angle from turret's reference frame to the target (radians).
func get_relative_angle_to_target(target_pos: Vector3) -> float:
	var dir = get_direction_to_target(target_pos)
	var flat = Vector3(dir.x, 0, dir.z).normalized()
	if flat.length_squared() < 0.0001:
		return 0.0
	return atan2(-flat.z, flat.x)


## Pitch angle from turret's reference frame to the target (radians).
func get_relative_pitch_to_target(target_pos: Vector3) -> float:
	var dir = get_direction_to_target(target_pos)
	var horizontal = Vector2(dir.x, dir.z).length()
	return atan2(dir.y, horizontal)


## Returns true if the given weapon slot index is assigned to this turret.
func is_weapon_slot_on_turret(slot: int) -> bool:
	return (turret_data.turret_weapon_slots & (1 << slot)) != 0


func get_sweep_angle(slot: int) -> float:
	return turret_data.turret_fire_angle_sweep.get(slot, 0.0)


func get_sweep_speed_modifier(slot: int) -> float:
	return turret_data.turret_sweep_speed_modifier.get(slot, 1.0)


## Returns the current turret target as a dictionary, for save/load and debugging.
func get_turret_target() -> Dictionary:
	if target_object and is_instance_valid(target_object):
		return {"type": 0, "object": target_object}
	if target_position != Vector3.ZERO:
		return {"type": 1, "position": target_position}
	return {"type": -1}
