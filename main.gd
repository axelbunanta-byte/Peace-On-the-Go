extends Control

const MODES = {
	"Zen": {
		"scene": "res://zen.tscn",
		"font": preload("res://fonts/LiberationSerif-Regular.ttf"),
		"menu_label": "Zen · Hold and unwind",
		"tutorial": "Choose Pond, Beach, or Desert, then hold a floating button for 3 seconds to pop it.",
	},
	"Cascade": {
		"scene": "res://cascade.tscn",
		"font": preload("res://fonts/LiberationSans-Regular.ttf"),
		"menu_label": "Cascade · Swipe and chain",
		"tutorial": "Swipe through falling targets in 60 seconds. Pop four in one swipe for a combo.",
	},
	"Surge": {
		"scene": "res://surge.tscn",
		"font": preload("res://fonts/LiberationMono-Bold.ttf"),
		"menu_label": "Surge · Race the clock",
		"tutorial": "Tap 16 targets in 10 seconds to fill the charge bar.",
	},
}

var menu: VBoxContainer
var tutorial: VBoxContainer
var tutorial_title: Label
var instructions: Label
var play: Button
var back: Button
var selected_scene: String
var selected_button: Button

func _ready() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	menu = VBoxContainer.new()
	menu.custom_minimum_size.x = 240
	menu.add_theme_constant_override("separation", 14)
	center.add_child(menu)
	menu.add_child(make_label("Peace on the Go", 36))

	for mode_name in MODES:
		var button := Button.new()
		button.text = MODES[mode_name].menu_label
		button.custom_minimum_size.y = 56
		menu.add_child(button)
		button.pressed.connect(show_tutorial.bind(mode_name, button))

	tutorial = VBoxContainer.new()
	tutorial.custom_minimum_size.x = 252
	tutorial.add_theme_constant_override("separation", 14)
	center.add_child(tutorial)
	tutorial.hide()

	tutorial_title = make_label("", 34)
	tutorial.add_child(tutorial_title)
	instructions = make_label("", 19)
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial.add_child(instructions)

	play = Button.new()
	play.custom_minimum_size.y = 52
	tutorial.add_child(play)
	play.pressed.connect(func(): get_tree().change_scene_to_file(selected_scene))

	back = Button.new()
	back.text = "Main menu"
	back.custom_minimum_size.y = 52
	tutorial.add_child(back)
	back.pressed.connect(return_to_menu)

func make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	return label

func show_tutorial(mode_name: String, button: Button) -> void:
	var mode: Dictionary = MODES[mode_name]
	selected_scene = mode.scene
	selected_button = button
	tutorial_title.text = mode_name
	instructions.text = mode.tutorial
	play.text = "Play " + mode_name
	for control in [tutorial_title, instructions, play, back]:
		control.add_theme_font_override("font", mode.font)
	menu.hide()
	tutorial.show()
	play.grab_focus()

func return_to_menu() -> void:
	tutorial.hide()
	menu.show()
	selected_button.grab_focus()
