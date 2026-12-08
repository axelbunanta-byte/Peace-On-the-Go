extends Area2D

signal tapped

var consumed := false

func _draw() -> void:
	var texture: Texture2D = ButtonRender.get_texture()
	draw_texture_rect(texture, Rect2(-36.0, -36.0, 72.0, 72.0), false, Color("#45ebc4"))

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
