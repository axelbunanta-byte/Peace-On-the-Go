extends Area2D

signal tapped

var consumed := false

func _draw() -> void:
	draw_circle(Vector2.ZERO, 29.0, Color("#45ebc4"), true, -1.0, true)
	draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 48, Color("#126d68"), 2.0, true)

func _input_event(_viewport: Viewport, event: InputEvent, _shape_index: int) -> void:
	if consumed or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var touch := event as InputEventScreenTouch
	var mouse := event as InputEventMouseButton
	if (touch != null and touch.pressed and not touch.canceled) or (mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT):
		consumed = true
		hide()
		tapped.emit()
		queue_free()
