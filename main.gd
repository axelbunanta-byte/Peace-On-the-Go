extends Control

const MODES = {
	"Surge": "res://surge.tscn",
	"Cascade": "res://cascade.tscn",
	"Zen": "res://zen.tscn",
}

func _ready() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var menu := VBoxContainer.new()
	menu.custom_minimum_size.x = 240
	menu.add_theme_constant_override("separation", 14)
	center.add_child(menu)

	var title := Label.new()
	title.text = "ButtonFlow"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	menu.add_child(title)

	for mode_name in MODES:
		var button := Button.new()
		button.text = mode_name
		button.custom_minimum_size.y = 56
		menu.add_child(button)
		button.pressed.connect(open_mode.bind(MODES[mode_name]))

func open_mode(path: String) -> void:
	get_tree().change_scene_to_file(path)
