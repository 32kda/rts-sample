extends Control

enum GameMode { CAMPAIGN, SKIRMISH, SETTINGS }
enum Difficulty { EASY, MEDIUM, HARD, BRUTAL }

const MAP_DATA := [
	{ "name": "Desert Hills", "players": "2-4 players", "scene": "res://demo/Demo.tscn" },
	{ "name": "Twin Rivers", "players": "2 players", "scene": "res://demo/Demo.tscn" },
	{ "name": "Canyon Assault", "players": "4 players", "scene": "res://demo/Demo.tscn" },
]

const FACTION_NAMES := ["Republic", "GDI", "Civilian"]
const COLOR_NAMES := ["Red", "Blue", "Green", "Yellow"]
const COLOR_VALUES := [
	Color(1, 0.2, 0.2),
	Color(0.2, 0.4, 1),
	Color(0.2, 1, 0.2),
	Color(1, 1, 0.2),
]

var current_mode: int = GameMode.SKIRMISH
var selected_map_index: int = 0
var selected_faction: int = 0
var selected_color: int = 0
var selected_difficulty: int = Difficulty.EASY

var _map_buttons: Array[Button] = []
var _mode_buttons: Array[Button] = []

@onready var mode_container: HBoxContainer = %ModeContainer
@onready var map_list_container: VBoxContainer = %MapListContainer


func _ready() -> void:
	_create_metallic_theme()
	_setup_mode_buttons()
	_setup_map_list()
	_setup_config_panel()
	_update_mode_selection()


func _create_metallic_theme() -> void:
	var theme_obj := Theme.new()

	var panel_box := StyleBoxFlat.new()
	panel_box.bg_color = Color(0.15, 0.15, 0.17)
	panel_box.border_width_left = 2
	panel_box.border_width_top = 2
	panel_box.border_width_right = 2
	panel_box.border_width_bottom = 2
	panel_box.border_color = Color(0.55, 0.55, 0.6)
	panel_box.corner_radius_top_left = 6
	panel_box.corner_radius_top_right = 6
	panel_box.corner_radius_bottom_left = 6
	panel_box.corner_radius_bottom_right = 6
	panel_box.shadow_size = 8
	panel_box.shadow_color = Color(0, 0, 0, 0.4)
	panel_box.shadow_offset = Vector2(0, 2)
	theme_obj.set_stylebox("panel", "PanelContainer", panel_box)

	var title_style := StyleBoxFlat.new()
	title_style.bg_color = Color(0, 0, 0, 0)
	theme_obj.set_stylebox("normal", "Label", title_style)

	theme_obj.set_constant("shadow_offset_x", "Label", 2)
	theme_obj.set_constant("shadow_offset_y", "Label", 2)
	theme_obj.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.7))

	for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.corner_radius_top_left = 4
		style.corner_radius_top_right = 4
		style.corner_radius_bottom_left = 4
		style.corner_radius_bottom_right = 4
		style.border_width_left = 1
		style.border_width_top = 1
		style.border_width_right = 1
		style.border_width_bottom = 2

		match state_name:
			"normal":
				style.bg_color = Color(0.35, 0.35, 0.38)
				style.border_color = Color(0.6, 0.6, 0.65)
			"hover":
				style.bg_color = Color(0.45, 0.45, 0.48)
				style.border_color = Color(0.75, 0.75, 0.8)
			"pressed":
				style.bg_color = Color(0.25, 0.25, 0.28)
				style.border_color = Color(0.5, 0.5, 0.55)
				style.border_width_bottom = 1
				style.border_width_top = 2
			"disabled":
				style.bg_color = Color(0.2, 0.2, 0.22)
				style.border_color = Color(0.35, 0.35, 0.4)
			"focus":
				style.bg_color = Color(0.4, 0.4, 0.43)
				style.border_color = Color(0.8, 0.8, 0.85)

		theme_obj.set_stylebox(state_name, "Button", style)

	theme_obj.set_color("font_color", "Button", Color(0.85, 0.85, 0.9))
	theme_obj.set_color("font_hover_color", "Button", Color(1, 1, 1))
	theme_obj.set_color("font_pressed_color", "Button", Color(0.7, 0.7, 0.75))
	theme_obj.set_color("font_disabled_color", "Button", Color(0.4, 0.4, 0.45))
	theme_obj.set_constant("outline_size", "Button", 0)

	var hscroll := StyleBoxFlat.new()
	hscroll.bg_color = Color(0.2, 0.2, 0.22)
	hscroll.corner_radius_top_left = 2
	hscroll.corner_radius_top_right = 2
	hscroll.corner_radius_bottom_left = 2
	hscroll.corner_radius_bottom_right = 2
	theme_obj.set_stylebox("scroll", "HScrollBar", hscroll)

	var vscroll := StyleBoxFlat.new()
	vscroll.bg_color = Color(0.2, 0.2, 0.22)
	vscroll.corner_radius_top_left = 2
	vscroll.corner_radius_top_right = 2
	vscroll.corner_radius_bottom_left = 2
	vscroll.corner_radius_bottom_right = 2
	theme_obj.set_stylebox("scroll", "VScrollBar", vscroll)

	for grabber_state in ["normal", "hover", "pressed"]:
		var grab := StyleBoxFlat.new()
		grab.corner_radius_top_left = 2
		grab.corner_radius_top_right = 2
		grab.corner_radius_bottom_left = 2
		grab.corner_radius_bottom_right = 2
		match grabber_state:
			"normal":
				grab.bg_color = Color(0.55, 0.55, 0.6)
			"hover":
				grab.bg_color = Color(0.65, 0.65, 0.7)
			"pressed":
				grab.bg_color = Color(0.45, 0.45, 0.5)
		theme_obj.set_stylebox(grabber_state, "HScrollBar", grab)
		theme_obj.set_stylebox(grabber_state, "VScrollBar", grab)

	theme_obj.set_color("font_color", "Label", Color(0.8, 0.8, 0.85))

	theme_obj.set_color("font_color", "RichTextLabel", Color(0.8, 0.8, 0.85))

	theme = theme_obj


func _setup_mode_buttons() -> void:
	for child in mode_container.get_children():
		child.queue_free()

	var mode_names := ["CAMPAIGN", "SKIRMISH", "SETTINGS"]
	for i in mode_names.size():
		var btn := Button.new()
		btn.text = mode_names[i]
		btn.custom_minimum_size = Vector2(160, 40)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.pressed.connect(_on_mode_button_pressed.bind(i))
		mode_container.add_child(btn)
		_mode_buttons.append(btn)


func _setup_map_list() -> void:
	for child in map_list_container.get_children():
		child.queue_free()
	_map_buttons.clear()

	for i in MAP_DATA.size():
		var map_data = MAP_DATA[i]
		var btn := Button.new()
		btn.text = map_data.name + " (" + map_data.players + ")"
		btn.custom_minimum_size = Vector2(0, 36)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(_on_map_selected.bind(i))
		map_list_container.add_child(btn)
		_map_buttons.append(btn)


func _setup_config_panel() -> void:
	var faction_btn: Button = get_node_or_null("%FactionButton")
	if faction_btn:
		faction_btn.pressed.connect(_cycle_faction)

	var color_btn: Button = get_node_or_null("%ColorButton")
	if color_btn:
		color_btn.pressed.connect(_cycle_color)

	var difficulty_btn: Button = get_node_or_null("%DifficultyButton")
	if difficulty_btn:
		difficulty_btn.pressed.connect(_cycle_difficulty)

	_update_config_labels()


func _update_config_labels() -> void:
	var faction_btn: Button = get_node_or_null("%FactionButton")
	if faction_btn:
		faction_btn.text = FACTION_NAMES[selected_faction]

	var color_btn: Button = get_node_or_null("%ColorButton")
	if color_btn:
		color_btn.text = COLOR_NAMES[selected_color]
		color_btn.add_theme_color_override("font_color", COLOR_VALUES[selected_color])

	var diff_btn: Button = get_node_or_null("%DifficultyButton")
	if diff_btn:
		var diff_names := ["AI (Easy)", "AI (Medium)", "AI (Hard)", "AI (Brutal)"]
		diff_btn.text = diff_names[selected_difficulty]


func _cycle_faction() -> void:
	selected_faction = (selected_faction + 1) % FACTION_NAMES.size()
	_update_config_labels()


func _cycle_color() -> void:
	selected_color = (selected_color + 1) % COLOR_NAMES.size()
	_update_config_labels()


func _cycle_difficulty() -> void:
	selected_difficulty = (selected_difficulty + 1) % Difficulty.size()
	_update_config_labels()


func _on_mode_button_pressed(index: int) -> void:
	if index == GameMode.SETTINGS:
		return
	current_mode = index
	_update_mode_selection()


func _update_mode_selection() -> void:
	for i in _mode_buttons.size():
		var style := StyleBoxFlat.new()
		style.corner_radius_top_left = 4
		style.corner_radius_top_right = 4
		style.corner_radius_bottom_left = 4
		style.corner_radius_bottom_right = 4
		style.border_width_left = 1
		style.border_width_top = 1
		style.border_width_right = 1
		style.border_width_bottom = 2

		if i == current_mode:
			style.bg_color = Color(0.5, 0.5, 0.55)
			style.border_color = Color(0.8, 0.8, 0.9)
			_mode_buttons[i].add_theme_color_override("font_color", Color(1, 1, 1))
		else:
			style.bg_color = Color(0.3, 0.3, 0.33)
			style.border_color = Color(0.5, 0.5, 0.55)
			_mode_buttons[i].add_theme_color_override("font_color", Color(0.7, 0.7, 0.75))

		_mode_buttons[i].add_theme_stylebox_override("normal", style)
		_mode_buttons[i].add_theme_stylebox_override("hover", style)

	var settings_visible = current_mode == GameMode.SETTINGS
	var map_panel: PanelContainer = %MapPanel
	var config_panel: PanelContainer = %ConfigPanel
	var start_btn: Button = %StartButton
	if map_panel:
		map_panel.visible = not settings_visible
	if config_panel:
		config_panel.visible = not settings_visible
	if start_btn:
		start_btn.visible = not settings_visible


func _on_map_selected(index: int) -> void:
	selected_map_index = index
	for i in _map_buttons.size():
		if i == index:
			var style := StyleBoxFlat.new()
			style.bg_color = Color(0.4, 0.45, 0.5)
			style.border_color = Color(0.7, 0.75, 0.85)
			style.border_width_left = 1
			style.border_width_top = 1
			style.border_width_right = 1
			style.border_width_bottom = 2
			style.corner_radius_top_left = 3
			style.corner_radius_top_right = 3
			style.corner_radius_bottom_left = 3
			style.corner_radius_bottom_right = 3
			_map_buttons[i].add_theme_stylebox_override("normal", style)
			_map_buttons[i].add_theme_stylebox_override("hover", style)
		else:
			_map_buttons[i].add_theme_stylebox_override("normal", null)
			_map_buttons[i].add_theme_stylebox_override("hover", null)
	_update_config_labels()


func _on_close_pressed() -> void:
	get_tree().quit()


func _on_start_pressed() -> void:
	var map_data = MAP_DATA[selected_map_index]
	var scene_path = map_data.scene

	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("Failed to load scene: " + scene_path + " error: " + error_string(err))
