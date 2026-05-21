extends Node

@export var camera_rig: RTS_RaycastRig

func _input(event):
	if !camera_rig or !camera_rig.lock_mouse or !RTS_Controls.is_enabled:
		return
	if Input.is_action_just_pressed("rts_zoom_in"):
		camera_rig.zoom_in()
	elif Input.is_action_just_pressed("rts_zoom_out"):
		camera_rig.zoom_out()
