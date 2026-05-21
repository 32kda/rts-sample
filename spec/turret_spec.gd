# TurretAI Module Specification - Godot 3D Adaptation
#
# IMPLEMENTATION: See turrets/scripts/RTS_Turret.gd and turrets/scripts/TurretAIData.gd
# The RTS_Turret class extends RTS_Component (the addon's base component class) and
# integrates with RTS_Entity's AttackComponent for automatic target tracking.
#
# This specification describes the full turret AI system design. The current
# implementation focuses on yaw rotation, pitch rotation, idle scanning, and
# automatic target tracking via entity.attack.current_target.

## Overview

Turret AI system for Godot 3D engine inspired by C&C Game series turret logics. The turret system controls rotation, pitch aiming, weapon firing coordination, and idle scanning behaviors using Godot's transform system and vector math utilities.
Key types of turrets supported:
* Turret without separate barrel movement - e.g. tank, where barrel pitch aiming is ommited in sake of simplicity and performance
* Turret with separate barrel movement - e.g. artillery, where particle should start from it and move allong ballistic arc
* MLRS - same as artillery, but can have several muzzles firing particals
* Anti-air machineguns/miniguns - not necessary to return to "idle angle"
* Tank destroyer (WW2 style) - targeting yaw angle is much less than 180 degress, so should be able to retarget whole unit body/hull if necesary


---

## Class Hierarchy & Relationships (Godot Adapted)

```
TurretStateMachine (extends Reference/Resource)
     TurretAIIdleState
     TurretAIIdleScanState
     TurretAIAimTurretState
     TurretAIFireWeaponState
     TurretAIRecenterTurretState
     TurretAIHoldTurretState

TurretAI (extends Node or Resource)
     Contains: TurretStateMachine
     References: Node3D (owner/turret base)
     References: Node3D (turret pivot/yaw bone)
     References: Node3D (barrel pivot/pitch bone)
     References: TurretAIData (Resource configuration)

TurretAIData (extends Resource)
```

---

## Godot-Specific Concepts

### Node Types

| Godot Node | Purpose |
|------------|---------|
| `Node3D` | Any spatial node with global transform |
| `MeshInstance3D` | Visual turret representation |
| `Skeleton3D` / `BoneAttachment3D` | Animated turret bones |
| `Marker3D` | Reference points for aiming |

### Transform Hierarchy

```
Tank/Base (Node3D)
 Body (MeshInstance3D)
 TurretPivot (Node3D)       Yaw rotation for turret
    TurretMesh (MeshInstance3D)
    BarrelPivot (Node3D)   Pitch rotation for barrel
        BarrelMesh (MeshInstance3D)
 Muzzle (Node3D/Marker3D)    Fire point reference
```

### Configuration Node

Optional `Node3D` as reference point for turret orientation:
- If provided: Turret rotates relative to this node's transform
- If omitted: Turret rotates relative to origin (GLB import transform)

---

## State Machine Design

### State Enumeration

```gdscript
enum TurretStateID {
    IDLE = 0,      # Default state - waiting for targets
    IDLESCAN = 1,  # Scanning movement when idle
    AIM = 2,       # Rotating/pitching toward target
    FIRE = 3,      # Executing weapon fire
    RECENTER = 4,  # Returning to natural position
    HOLD = 5       # Pausing before recentering
}
```

### State Transition Flow

```
IDLE  IDLESCAN  HOLD  RECENTER  IDLE
  
AIM  FIRE  HOLD
   (target lost)
AIM  HOLD
```

---

## TurretAIData Resource

### Properties

```gdscript
extends Resource
class_name TurretAIData

# Movement rates (radians per second)
@export var turn_rate: float = 1.5          # ~90 degrees/sec
@export var pitch_rate: float = 1.0         # ~57 degrees/sec

# Natural position (radians)
@export var natural_turret_angle: float = 0.0
@export var natural_turret_pitch: float = 0.0

# Firing configuration (radians)
@export var fire_pitch: float = 0.0         # 0 = dynamic aim at target
@export var min_pitch: float = -0.5236      # -30 degrees
@export var ground_unit_pitch: float = 0.087 # 5 degrees

# Weapon slot control
@export var turret_weapon_slots: int = 0    # Bitmask

# Pitch movement
@export var allows_pitch: bool = true

# Idle scanning (radians)
@export var min_idle_scan_angle: float = 0.0
@export var max_idle_scan_angle: float = 0.785  # 45 degrees

# Idle timing (seconds)
@export var min_idle_scan_interval: float = 2.0
@export var max_idle_scan_interval: float = 5.0

# Hold and recenter (seconds)
@export var recenter_time: float = 2.0

# Operational flags
@export var initially_disabled: bool = false
@export var fires_while_turning: bool = false

# Per-weapon-slot configuration
@export var turret_fire_angle_sweep: Dictionary = {}  # slot: radians
@export var turret_sweep_speed_modifier: Dictionary = {}  # slot: float
```

### Configuration Example (GDScript)

```gdscript
var turret_data = TurretAIData.new()
turret_data.turn_rate = deg_to_rad(180.0)
turret_data.pitch_rate = deg_to_rad(90.0)
turret_data.turret_weapon_slots = (1 << WeaponSlot.PRIMARY) | (1 << WeaponSlot.SECONDARY)
turret_data.min_idle_scan_angle = deg_to_rad(30.0)
turret_data.max_idle_scan_angle = deg_to_rad(45.0)
```

### Resource File (.tres)

```gdscript
[gd_resource type="Resource" script_class="TurretAIData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/TurretAIData.gd" id=1]

[resource]
script = ExtResource(1)
turn_rate = 3.14159
pitch_rate = 1.5708
allows_pitch = true
min_idle_scan_interval = 2.0
max_idle_scan_interval = 5.0
```

---

## TurretAI Class (Godot Implementation)

### Class Definition

```gdscript
extends Node
class_name TurretAI

# References
@export var owner_node: Node3D              # The unit/tower owning this turret
@export var turret_yaw_node: Node3D         # Node for turret yaw rotation
@export var turret_pitch_node: Node3D       # Node for barrel pitch rotation
@export var reference_node: Node3D          # Optional custom reference transform
@export var turret_data: TurretAIData       # Configuration resource

# State
var state_machine: TurretStateMachine
var current_angle: float = 0.0              # Current yaw (radians)
var current_pitch: float = 0.0              # Current pitch (radians)
var target_type: int = TARGET_NONE
var target_object: Node3D = null
var target_position: Vector3 = Vector3.ZERO

# Operational state
var enabled: bool = true
var fires_while_turning: bool = false
var force_attacking: bool = false

# Timing
var enable_sweep_until: float = 0.0         # Time until sweep disabled
var continuous_fire_expiration: float = -1.0
var sleep_until: float = 0.0                # Godot time (seconds)

# Sound (optional)
var turret_move_sound: AudioStreamPlayer3D

# Internal flags
var did_fire: bool = false
var play_rot_sound: bool = false
var play_pitch_sound: bool = false
var positive_sweep: bool = true
var target_was_set_by_idle_mood: bool = false
var victim_initial_team = null

# Target types
enum TargetType { NONE, OBJECT, POSITION }
const WAIT_INDEFINITELY: float = INF
```

### Core Methods

```gdscript
# Lifecycle
func _ready():
    setup_state_machine()
    current_angle = get_natural_turret_angle()
    current_pitch = get_natural_turret_pitch()

func _process(delta):
    update_turret_ai(delta)

# Main update
func update_turret_ai(delta: float) -> float:
    if not enabled and state_machine.current_state != TurretStateID.RECENTER:
        return 0.0

    did_fire = false

    var sleep_frames = state_machine.update(delta)
    var sleep_time = sleep_frames / Engine.physics_ticks_per_second

    if did_fire:
        var enable_duration = 3.0 / Engine.physics_ticks_per_second
        enable_sweep_until = Time.get_ticks_msec() / 1000.0 + enable_duration
        continuous_fire_expiration = enable_sweep_until

    handle_sound()

    return sleep_time
```

### Transform Management

```gdscript
# Get turret's world transform considering reference node
func get_turret_transform() -> Transform3D:
    if reference_node:
        return reference_node.global_transform
    return owner_node.global_transform

# Get relative direction from turret to target
func get_direction_to_target(target_pos: Vector3) -> Vector3:
    var turret_transform = get_turret_transform()
    var local_pos = turret_transform.affine_inverse() * target_pos
    return local_pos.normalized()

# Calculate relative yaw angle to target (radians)
func get_relative_angle_to_target(target_pos: Vector3) -> float:
    var direction = get_direction_to_target(target_pos)
    var flat_dir = Vector3(direction.x, 0, direction.z).normalized()
    return atan2(flat_dir.x, flat_dir.z)

# Calculate relative pitch angle to target (radians)
func get_relative_pitch_to_target(target_pos: Vector3) -> float:
    var direction = get_direction_to_target(target_pos)
    var horizontal_dist = Vector2(direction.x, direction.z).length()
    return atan2(direction.y, horizontal_dist)
```

### Turret Rotation Methods

```gdscript
# Turn towards desired angle using Godot's math
func turn_towards_angle(desired_angle: float, rate_modifier: float, rel_thresh: float, delta: float) -> bool:
    desired_angle = normalize_angle(desired_angle)
    var original_angle = current_angle
    var turn_rate = turret_data.turn_rate * rate_modifier * delta

    var angle_diff = normalize_angle(desired_angle - current_angle)

    if abs(angle_diff) < turn_rate:
        current_angle = desired_angle
        clear_model_condition(ModelCondition.TURRET_ROTATE)
    else:
        current_angle += turn_rate if angle_diff > 0 else -turn_rate
        set_model_condition(ModelCondition.TURRET_ROTATE)
        play_rot_sound = true

    current_angle = normalize_angle(current_angle)

    # Apply rotation to yaw node
    turret_yaw_node.rotation.y = current_angle

    if current_angle != original_angle:
        notify_turret_change(original_angle, current_pitch)

    return abs(current_angle - desired_angle) <= rel_thresh

# Turn towards desired pitch
func turn_towards_pitch(desired_pitch: float, rate_modifier: float, delta: float) -> bool:
    if not turret_data.allows_pitch:
        return true

    desired_pitch = normalize_angle(desired_pitch)
    var pitch_rate = turret_data.pitch_rate * rate_modifier * delta
    var pitch_diff = normalize_angle(desired_pitch - current_pitch)

    if abs(pitch_diff) < pitch_rate:
        current_pitch = desired_pitch
    else:
        current_pitch += pitch_rate if pitch_diff > 0 else -pitch_rate
        play_pitch_sound = true

    current_pitch = normalize_angle(current_pitch)

    # Apply rotation to pitch node
    turret_pitch_node.rotation.x = current_pitch

    return current_pitch == desired_pitch

# Helper: normalize angle to [-PI, PI]
func normalize_angle(angle: float) -> float:
    angle = fmod(angle, TAU)
    if angle > PI:
        angle -= TAU
    elif angle < -PI:
        angle += TAU
    return angle
```

### Target Management

```gdscript
func set_turret_target_object(victim: Node3D, force: bool):
    if not victim or not is_weapon_on_turret():
        victim = null

    if victim == null:
        remove_self_as_targeter()

    state_machine.set_goal_object(victim)
    target_type = TargetType.OBJECT if victim else TargetType.NONE
    target_object = victim
    target_was_set_by_idle_mood = false
    force_attacking = force

    if victim:
        if state_machine.current_state not in [TurretStateID.AIM, TurretStateID.FIRE]:
            state_machine.set_state(TurretStateID.AIM)
        victim_initial_team = victim.get("team", null)
    else:
        if state_machine.current_state in [TurretStateID.AIM, TurretStateID.FIRE]:
            state_machine.set_state(TurretStateID.HOLD)
        victim_initial_team = null

func set_turret_target_position(pos: Vector3):
    remove_self_as_targeter()

    state_machine.set_goal_object(null)
    if pos:
        state_machine.set_goal_position(pos)

    target_type = TargetType.POSITION if pos else TargetType.NONE
    target_position = pos
    target_was_set_by_idle_mood = false

    if pos:
        if state_machine.current_state not in [TurretStateID.AIM, TurretStateID.FIRE]:
            state_machine.set_state(TurretStateID.AIM)
    else:
        if state_machine.current_state in [TurretStateID.AIM, TurretStateID.FIRE]:
            state_machine.set_state(TurretStateID.HOLD)

func get_turret_target() -> Dictionary:
    if target_type == TargetType.OBJECT:
        if target_object == null or target_object.is_queued_for_deletion():
            state_machine.set_goal_object(null)
            target_type = TargetType.NONE
            target_was_set_by_idle_mood = false
        return {"type": target_type, "object": target_object}
    elif target_type == TargetType.POSITION:
        return {"type": target_type, "position": target_position}
    return {"type": TargetType.NONE}
```

### Weapon Integration

```gdscript
func is_weapon_slot_on_turret(slot: int) -> bool:
    return (turret_data.turret_weapon_slots & (1 << slot)) != 0

func is_weapon_on_turret() -> bool:
    # Check if current weapon is on turret
    var current_weapon = owner_node.get("current_weapon_slot")
    if current_weapon != null:
        return is_weapon_slot_on_turret(current_weapon)
    return false

func notify_fired():
    did_fire = true

func is_sweep_enabled() -> bool:
    return enable_sweep_until > Time.get_ticks_msec() / 1000.0

func get_sweep_angle(slot: int) -> float:
    return turret_data.turret_fire_angle_sweep.get(slot, 0.0)

func get_sweep_speed_modifier(slot: int) -> float:
    return turret_data.turret_sweep_speed_modifier.get(slot, 1.0)
```

### Sound Management

```gdscript
func handle_sound():
    if play_rot_sound or play_pitch_sound:
        start_rotation_sound()
    else:
        stop_rotation_sound()
    play_rot_sound = false
    play_pitch_sound = false

func start_rotation_sound():
    if turret_move_sound and not turret_move_sound.playing:
        turret_move_sound.play()

func stop_rotation_sound():
    if turret_move_sound and turret_move_sound.playing:
        turret_move_sound.stop()
```

### Range Checking

```gdscript
func is_any_weapon_in_range_of(target: Node3D) -> bool:
    var weapons = owner_node.get("weapons", [])
    for weapon in weapons:
        if weapon and is_weapon_slot_on_turret(weapon.slot):
            if weapon.is_within_attack_range(owner_node, target):
                return true
    return false
```

---

## State Classes (Godot Implementation)

### Base State Class

```gdscript
class_name TurretState
extends Reference

var machine: TurretStateMachine
var turret_ai: TurretAI
var owner_node: Node3D

func _init(_machine: TurretStateMachine):
    machine = _machine
    turret_ai = machine.turret_ai
    owner_node = turret_ai.owner_node

func on_enter() -> float:
    return StateReturnType.CONTINUE

func update(delta: float) -> float:
    return StateReturnType.CONTINUE

func on_exit(status: int):
    pass
```

### TurretAIAimTurretState

```gdscript
class_name TurretAIAimTurretState
extends TurretState

var extra_delay: float = 0.0

func on_enter() -> float:
    extra_delay = 0.0
    return StateReturnType.CONTINUE

func update(delta: float) -> float:
    var target_info = turret_ai.get_turret_target()

    if target_info.type == TurretAI.TargetType.NONE:
        return StateReturnType.FAILURE

    var target_pos: Vector3
    var enemy = null

    if target_info.type == TurretAI.TargetType.OBJECT:
        enemy = target_info.object
        if not validate_target(enemy):
            return StateReturnType.FAILURE
        target_pos = enemy.global_transform.origin
    else:
        target_pos = target_info.position

    # Calculate aim angles
    var rel_angle = turret_ai.get_relative_angle_to_target(target_pos)
    var aim_angle = rel_angle

    var cur_weapon_slot = owner_node.get("current_weapon_slot", 0)
    var sweep = turret_ai.get_sweep_angle(cur_weapon_slot)

    if sweep > 0.0 and turret_ai.is_sweep_enabled():
        aim_angle += sweep if turret_ai.positive_sweep else -sweep

    var turn_aligned = turret_ai.turn_towards_angle(aim_angle,
        turret_ai.get_sweep_speed_modifier(cur_weapon_slot), 0.035, delta)

    # Handle sweep oscillation
    if sweep > 0.0:
        if turn_aligned:
            turret_ai.positive_sweep = not turret_ai.positive_sweep
        var angle_diff = abs(turret_ai.normalize_angle(rel_angle - turret_ai.current_angle))
        turn_aligned = angle_diff < sweep

    # Pitch aiming
    var pitch_aligned = aim_pitch(target_pos, cur_weapon_slot, delta)

    # Check range
    var in_range = false
    if enemy:
        in_range = is_weapon_in_range(enemy)
    else:
        in_range = is_position_in_range(target_pos)

    if turn_aligned and pitch_aligned and in_range:
        return StateReturnType.SUCCESS

    return StateReturnType.CONTINUE

func validate_target(enemy: Node3D) -> bool:
    if not enemy or enemy.is_queued_for_deletion():
        if turret_ai.target_was_set_by_idle_mood:
            turret_ai.set_turret_target_object(null, false)
        return false

    # Check if still attackable
    var can_attack = owner_node.get("can_attack", true)
    if not can_attack:
        return false

    # Check team change
    var current_team = enemy.get("team", null)
    if current_team != turret_ai.victim_initial_team:
        return false

    return true

func aim_pitch(target_pos: Vector3, weapon_slot: int, delta: float) -> bool:
    if not turret_ai.turret_data.allows_pitch:
        return true

    var desired_pitch: float

    if turret_ai.turret_data.fire_pitch > 0:
        desired_pitch = turret_ai.turret_data.fire_pitch
    else:
        desired_pitch = turret_ai.get_relative_pitch_to_target(target_pos)
        desired_pitch = clamp(desired_pitch, turret_ai.turret_data.min_pitch, PI)

        if turret_ai.turret_data.ground_unit_pitch > 0:
            desired_pitch = adjust_ground_pitch(target_pos, desired_pitch)

    return turret_ai.turn_towards_pitch(desired_pitch, 1.0, delta)

func adjust_ground_pitch(target_pos: Vector3, base_pitch: float) -> float:
    var distance = owner_node.global_transform.origin.distance_to(target_pos)
    var weapon_range = get_current_weapon_range()
    if weapon_range <= 0:
        weapon_range = 1.0

    var t = min(distance / weapon_range, 1.0)
    var ground_adjustment = turret_ai.turret_data.ground_unit_pitch * t
    var result = base_pitch + ground_adjustment
    return max(result, turret_ai.turret_data.min_pitch)

func is_weapon_in_range(enemy: Node3D) -> bool:
    var weapons = owner_node.get("weapons", [])
    for weapon in weapons:
        if weapon and turret_ai.is_weapon_slot_on_turret(weapon.slot):
            if weapon.is_within_attack_range(owner_node, enemy):
                return true
    return false

func is_position_in_range(pos: Vector3) -> bool:
    var weapons = owner_node.get("weapons", [])
    for weapon in weapons:
        if weapon and turret_ai.is_weapon_slot_on_turret(weapon.slot):
            if weapon.is_position_in_range(owner_node, pos):
                return true
    return false

func get_current_weapon_range() -> float:
    var weapons = owner_node.get("weapons", [])
    for weapon in weapons:
        if weapon and turret_ai.is_weapon_slot_on_turret(weapon.slot):
            return weapon.get_max_range()
    return 0.0
```

### TurretAIRecenterTurretState

```gdscript
class_name TurretAIRecenterTurretState
extends TurretState

func on_enter() -> float:
    return StateReturnType.CONTINUE

func update(delta: float) -> float:
    var angle_aligned = turret_ai.turn_towards_angle(
        turret_ai.turret_data.natural_turret_angle, 0.5, 0.0, delta)
    var pitch_aligned = turret_ai.turn_towards_pitch(
        turret_ai.turret_data.natural_turret_pitch, 0.5, delta)

    if angle_aligned and pitch_aligned:
        return StateReturnType.SUCCESS

    return StateReturnType.CONTINUE
```

### TurretAIHoldTurretState

```gdscript
class_name TurretAIHoldTurretState
extends TurretState

var hold_until: float = 0.0

func on_enter() -> float:
    hold_until = Time.get_ticks_msec() / 1000.0 + turret_ai.turret_data.recenter_time
    return frame_to_sleep_time(turret_ai.get_next_mood_check_time(), hold_until)

func update(delta: float) -> float:
    var now = Time.get_ticks_msec() / 1000.0
    if now >= hold_until:
        return StateReturnType.SUCCESS

    turret_ai.check_for_idle_mood_target()

    return frame_to_sleep_time(turret_ai.get_next_mood_check_time(), hold_until)
```

### TurretAIIdleState

```gdscript
class_name TurretAIIdleState
extends TurretState

var next_idle_scan: float = 0.0

func on_enter() -> float:
    var ai = owner_node.get("ai_update")
    if ai:
        ai.reset_next_mood_check_time()

    reset_idle_scan()

    return frame_to_sleep_time(turret_ai.get_next_mood_check_time(), next_idle_scan)

func update(delta: float) -> float:
    var now = Time.get_ticks_msec() / 1000.0
    if now >= next_idle_scan:
        return StateReturnType.FAILURE

    turret_ai.check_for_idle_mood_target()

    return frame_to_sleep_time(turret_ai.get_next_mood_check_time(), next_idle_scan)

func reset_idle_scan():
    var now = Time.get_ticks_msec() / 1000.0
    var delay = randf_range(turret_ai.turret_data.min_idle_scan_interval,
                            turret_ai.turret_data.max_idle_scan_interval)
    next_idle_scan = now + delay
```

### TurretAIIdleScanState

```gdscript
class_name TurretAIIdleScanState
extends TurretState

var desired_angle_offset: float = 0.0

func on_enter() -> float:
    var min_angle = turret_ai.turret_data.min_idle_scan_angle
    var max_angle = turret_ai.turret_data.max_idle_scan_angle

    if min_angle == 0.0 and max_angle == 0.0:
        return StateReturnType.SUCCESS

    desired_angle_offset = randf_range(min_angle, max_angle)
    if randf() < 0.5:
        desired_angle_offset = -desired_angle_offset

    return StateReturnType.CONTINUE

func update(delta: float) -> float:
    var target_angle = turret_ai.turret_data.natural_turret_angle + desired_angle_offset
    var angle_aligned = turret_ai.turn_towards_angle(target_angle, 0.5, 0.0, delta)
    var pitch_aligned = turret_ai.turn_towards_pitch(
        turret_ai.turret_data.natural_turret_pitch, 0.5, delta)

    if angle_aligned and pitch_aligned:
        return StateReturnType.SUCCESS

    return StateReturnType.CONTINUE
```

---

## State Machine Implementation

```gdscript
class_name TurretStateMachine
extends Reference

enum StateReturnType {
    CONTINUE = 0,
    SUCCESS = 1,
    FAILURE = 2,
    SLEEP = 3
}

var turret_ai: TurretAI
var owner_node: Node3D
var states: Dictionary = {}
var current_state_id: int = -1
var current_state: TurretState = null
var goal_object: Node3D = null
var goal_position: Vector3 = Vector3.ZERO
var sleep_till: float = 0.0

func _init(ai: TurretAI, owner: Node3D):
    turret_ai = ai
    owner_node = owner
    define_states()

func define_states():
    states[TurretStateID.IDLE] = TurretAIIdleState.new(self)
    states[TurretStateID.IDLESCAN] = TurretAIIdleScanState.new(self)
    states[TurretStateID.AIM] = TurretAIAimTurretState.new(self)
    states[TurretStateID.RECENTER] = TurretAIRecenterTurretState.new(self)
    states[TurretStateID.HOLD] = TurretAIHoldTurretState.new(self)
    # FIRE state would be implemented similarly

func set_state(new_state_id: int) -> StateReturnType:
    if current_state:
        current_state.on_exit(0)

    current_state_id = new_state_id
    current_state = states.get(new_state_id)

    if not current_state:
        return StateReturnType.FAILURE

    return current_state.on_enter()

func update(delta: float) -> float:
    if not current_state:
        return StateReturnType.FAILURE

    var result = current_state.update(delta)

    if result == StateReturnType.SUCCESS:
        # Transition logic would go here
        pass
    elif result == StateReturnType.FAILURE:
        # Handle failure transition
        pass

    return result

func set_goal_object(obj: Node3D):
    goal_object = obj

func set_goal_position(pos: Vector3):
    goal_position = pos
```

---

## Helper Functions

```gdscript
# Frame to sleep time conversion (Godot version)
func frame_to_sleep_time(time1: float, time2: float = INF,
                         time3: float = INF, time4: float = INF) -> float:
    var earliest = min(time1, time2, time3, time4)
    var now = Time.get_ticks_msec() / 1000.0

    if earliest > now:
        return earliest - now
    return 0.0  # STATE_CONTINUE (no sleep)
```

---

## Godot-Specific Features

### Model Condition States

```gdscript
enum ModelCondition {
    TURRET_ROTATE = 1 << 0,
    TURRET_PITCH = 1 << 1,
    IS_FIRING = 1 << 2
}

func set_model_condition(condition: ModelCondition):
    # Could emit signal, set animation parameter, etc.
    emit_signal("model_condition_changed", condition, true)

func clear_model_condition(condition: ModelCondition):
    emit_signal("model_condition_changed", condition, false)
```

### Animation Integration

```gdscript
# For Skeleton3D/BoneAnimation support
func set_turret_pose(yaw: float, pitch: float):
    if turret_yaw_node is BoneAttachment3D:
        # Update skeleton bone transform
        var skeleton = turret_yaw_node.get_parent_skeleton()
        var bone_idx = skeleton.find_bone(turret_yaw_node.bone_name)
        var pose = skeleton.get_bone_pose(bone_idx)
        pose = pose.rotated(Vector3.UP, yaw - current_angle)
        skeleton.set_bone_pose(bone_idx, pose)
    else:
        # Standard Node3D rotation
        turret_yaw_node.rotation.y = yaw
        turret_pitch_node.rotation.x = pitch
```

### Signal Definitions

```gdscript
# TurretAI signals
signal turret_rotated(old_angle: float, new_angle: float)
signal turret_pitched(old_pitch: float, new_pitch: float)
signal target_acquired(target: Node3D)
signal target_lost()
signal firing_started()
signal firing_ended()
```

---

## Usage Examples

### Basic Setup

```gdscript
# In your tank/unit script
extends Node3D

@onready var turret_ai = $TurretAI
@onready var turret_yaw = $TurretPivot
@onready var barrel_pitch = $TurretPivot/BarrelPivot

func _ready():
    turret_ai.owner_node = self
    turret_ai.turret_yaw_node = turret_yaw
    turret_ai.turret_pitch_node = barrel_pitch
    turret_ai.turret_data = preload("res://data/turret_config.tres")
    turret_ai.enabled = true

func attack_target(enemy: Node3D):
    turret_ai.set_turret_target_object(enemy, false)

func stop_attacking():
    turret_ai.set_turret_target_object(null, false)

func recenter():
    turret_ai.recenter_turret()
```

### With Custom Reference Transform

```gdscript
# For turrets on rotating bases (e.g., ship turrets)
var reference = Marker3D.new()
add_child(reference)
reference.global_transform = get_global_transform()

turret_ai.reference_node = reference
# Turret will now rotate relative to reference, not world origin
```

### Multi-Turret Vehicle

```gdscript
# Vehicle with multiple turrets (e.g., battleship)
var turrets = []

func add_turret(turret_node: Node3D, yaw_node: Node3D, pitch_node: Node3D, config: TurretAIData):
    var turret = TurretAI.new()
    turret.owner_node = self
    turret.turret_yaw_node = yaw_node
    turret.turret_pitch_node = pitch_node
    turret.turret_data = config
    turret.enabled = true
    turrets.append(turret)
    add_child(turret)

func process_turrets(delta: float):
    for turret in turrets:
        turret.update_turret_ai(delta)
```

---

## Performance Optimizations

1. **Use Physics Ticks for Updates**
   ```gdscript
   func _physics_process(delta):
       update_turret_ai(delta)
   ```

2. **Lazy Transform Calculation**
   ```gdscript
   var _cached_transform: Transform3D
   var _transform_dirty: bool = true

   func get_turret_transform() -> Transform3D:
       if _transform_dirty:
           _cached_transform = reference_node.global_transform if reference_node else owner_node.global_transform
           _transform_dirty = false
       return _cached_transform
   ```

3. **Optimized Angle Normalization**
   ```gdscript
   func normalize_angle_fast(angle: float) -> float:
       return fmod(angle + PI, TAU) - PI
   ```

---

## Serialization Support

### Save/Load Pattern

```gdscript
func get_save_data() -> Dictionary:
    return {
        "current_angle": current_angle,
        "current_pitch": current_pitch,
        "enabled": enabled,
        "target_type": target_type,
        "target_path": target_object.get_path() if target_object else "",
        "target_position": target_position,
        "state_machine_state": state_machine.current_state_id
    }

func load_save_data(data: Dictionary):
    current_angle = data.get("current_angle", 0.0)
    current_pitch = data.get("current_pitch", 0.0)
    enabled = data.get("enabled", true)
    target_type = data.get("target_type", TargetType.NONE)
    target_position = data.get("target_position", Vector3.ZERO)

    if data.has("target_path") and data.target_path:
        target_object = get_node(data.target_path)

    state_machine.set_state(data.get("state_machine_state", TurretStateID.IDLE))
```


