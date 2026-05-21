class_name TurretAIData
extends Resource

@export var turn_rate: float = 3.0
@export var pitch_rate: float = 1.0
@export var natural_turret_angle: float = 0.0
@export var natural_turret_pitch: float = 0.0
@export var fire_pitch: float = 0.0
@export var min_pitch: float = -0.5236
@export var ground_unit_pitch: float = 0.087
@export var turret_weapon_slots: int = 0
@export var allows_pitch: bool = false
@export var min_idle_scan_angle: float = 0.0
@export var max_idle_scan_angle: float = 0.785
@export var min_idle_scan_interval: float = 2.0
@export var max_idle_scan_interval: float = 5.0
@export var recenter_time: float = 2.0
@export var initially_disabled: bool = false
@export var do_idle_scan: bool = true
@export var fires_while_turning: bool = false
@export var turret_fire_angle_sweep: Dictionary = {}
@export var turret_sweep_speed_modifier: Dictionary = {}
