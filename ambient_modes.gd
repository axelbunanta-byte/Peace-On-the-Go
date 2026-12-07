extends Node2D

const RADIUS := 29.0
const HOLD_SECONDS := 3.0

var zen := false
var beach := false
var targets: Array[Dictionary] = []
var fingers: Dictionary = {}
var trails: Dictionary = {}
var bursts: Array[Dictionary] = []
var spawn_delay := 0.0
var button_texture: Texture2D

func _ready() -> void:
	zen = name == &"zen"
	button_texture = ButtonRender.get_texture()
	var hud := CanvasLayer.new()
	add_child(hud)
	var controls := HBoxContainer.new()
	controls.position = Vector2(16, 18)
	hud.add_child(controls)
	var back := Button.new()
	back.text = "Main menu"
	back.custom_minimum_size.y = 48
	controls.add_child(back)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://main.tscn"))
	var hint := Label.new()
	hint.text = "Hold for 3 seconds" if zen else "Swipe through targets"
	controls.add_child(hint)
	if zen:
		var theme_picker := OptionButton.new()
		theme_picker.add_item("Pond")
		theme_picker.add_item("Beach")
		controls.add_child(theme_picker)
		theme_picker.item_selected.connect(select_theme)
		for index in range(6):
			spawn_target(randf_range(145.0, get_viewport_rect().size.y - 55.0))

func select_theme(index: int) -> void:
	beach = index == 1
	bursts.clear()
	fingers.clear()

func spawn_target(y: float) -> void:
	var x := randf_range(RADIUS + 8.0, maxf(RADIUS + 8.0, get_viewport_rect().size.x - RADIUS - 8.0))
	targets.append({
		"pos": Vector2(x, y),
		"speed": randf_range(95.0, 245.0),
		"phase": randf_range(0.0, TAU)
	})

func _input(event: InputEvent) -> void:
	# Release tracking even when a menu control handles the release.
	if event is InputEventScreenTouch and (not event.pressed or event.canceled):
		end_touch(event.index)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			end_touch(-1)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			begin_touch(event.index, event.position)
	elif event is InputEventScreenDrag:
		move_touch(event.index, event.position)
	elif event.device != InputEvent.DEVICE_ID_EMULATION and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			begin_touch(-1, event.position)
	elif event.device != InputEvent.DEVICE_ID_EMULATION and event is InputEventMouseMotion:
		move_touch(-1, event.position)

func begin_touch(id: int, point: Vector2) -> void:
	fingers[id] = {"point": point, "target": {}, "hold": 0.0}
	if zen:
		for target in targets:
			if point.distance_to(target.pos) <= RADIUS and hold_amount(target) < 0.0:
				fingers[id].target = target
				Input.vibrate_handheld(15)
				break
	else:
		trails[id] = PackedVector2Array([point])
		sweep(point, point)

func move_touch(id: int, point: Vector2) -> void:
	if not fingers.has(id):
		return
	if not zen:
		sweep(fingers[id].point, point)
		var trail: PackedVector2Array = trails[id]
		trail.append(point)
		if trail.size() > 22:
			trail.remove_at(0)
		trails[id] = trail
	fingers[id].point = point

func end_touch(id: int) -> void:
	fingers.erase(id)
	trails.erase(id)

func sweep(from: Vector2, to: Vector2) -> void:
	for index in range(targets.size() - 1, -1, -1):
		var point: Vector2 = targets[index].pos
		var closest := from
		if from != to:
			closest = Geometry2D.get_closest_point_to_segment(point, from, to)
		if closest.distance_to(point) <= RADIUS:
			pop_target(index)

func pop_target(index: int) -> void:
	var point: Vector2 = targets[index].pos
	bursts.append({"point": point, "age": 0.0})
	targets.remove_at(index)
	Input.vibrate_handheld(65 if zen else 12)
	if zen:
		spawn_target(randf_range(145.0, get_viewport_rect().size.y - 55.0))

func hold_amount(target: Dictionary) -> float:
	for finger in fingers.values():
		if is_same(finger.target, target):
			return finger.hold / HOLD_SECONDS
	return -1.0

func _process(delta: float) -> void:
	var screen := get_viewport_rect().size
	if zen:
		for target in targets:
			target.phase += delta
			target.pos.x += cos(target.phase) * delta * 12.0
		for finger in fingers.values():
			if finger.target.is_empty():
				continue
			finger.hold += delta
			if finger.hold >= HOLD_SECONDS:
				for index in range(targets.size()):
					if is_same(targets[index], finger.target):
						pop_target(index)
						break
				finger.target = {}
	else:
		spawn_delay -= delta
		if spawn_delay <= 0.0:
			spawn_target(104.0)
			spawn_delay = 0.45
		for index in range(targets.size() - 1, -1, -1):
			var target := targets[index]
			target.pos.y += target.speed * delta
			if target.pos.y > screen.y + RADIUS:
				targets.remove_at(index)
		for finger in fingers.values():
			sweep(finger.point, finger.point)
	for index in range(bursts.size() - 1, -1, -1):
		bursts[index].age += delta
		if bursts[index].age >= 0.75:
			bursts.remove_at(index)
	queue_redraw()

func _draw() -> void:
	var color := Color("#69e5c5")
	if zen:
		color = Color("#ffc98a") if beach else Color("#88dcff")
		draw_rect(get_viewport_rect(), Color("#34283d") if beach else Color("#103247"))
	for trail in trails.values():
		if trail.size() > 1:
			draw_polyline(trail, Color(color, 0.32), 12.0, true)
			draw_polyline(trail, color, 3.0, true)
	for target in targets:
		var fill := maxf(0.0, hold_amount(target))
		var radius := RADIUS * (1.0 + 0.5 * fill)
		var half_extent := Vector2.ONE * radius * 1.24
		draw_texture_rect(button_texture, Rect2(target.pos - half_extent, half_extent * 2.0), false, color)
		if fill > 0.0:
			draw_arc(target.pos, radius - 6.0, -PI / 2.0, -PI / 2.0 + TAU * fill, 40, color, 4.0, true)
	for burst in bursts:
		var age: float = burst.age
		var point: Vector2 = burst.point
		for index in range(10):
			var velocity := Vector2.from_angle(TAU * index / 10.0) * 100.0
			var gravity := -150.0 if beach else 130.0
			draw_circle(point + velocity * age + Vector2(0.0, gravity * age * age), 3.0, Color(color, 1.0 - age / 0.75))
		if zen and not beach:
			draw_arc(point, 15.0 + age * 74.0, 0.0, TAU, 40, Color(color, 1.0 - age / 0.75), 2.0, true)
