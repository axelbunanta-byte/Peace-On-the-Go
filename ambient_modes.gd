extends Node2D

const RADIUS := 29.0
const HOLD_SECONDS := 3.0
const WATER_SHADER := preload("res://zen_water.gdshader")
const RIPPLE_COUNT := 8
const BUBBLE_SHADER := preload("res://zen_bubble.gdshader")
const BUBBLE_TOP := 86.0

var bubbles: Node2D
var bubble_material: ShaderMaterial
var bubble_delay := 0.1

var zen := false
enum Theme { POND, BEACH, DESERT }

var theme: int = Theme.POND
var targets: Array[Dictionary] = []
var fingers: Dictionary = {}
var trails: Dictionary = {}
var bursts: Array[Dictionary] = []
var spawn_delay := 0.0
var button_texture: Texture2D
var water: ColorRect
var water_material: ShaderMaterial
var disturbances := PackedVector3Array()
var water_time := 0.0
var next_ripple := 0

func _ready() -> void:
	zen = name == &"zen"
	button_texture = ButtonRender.get_texture()
	if zen:
		setup_water()
		bubbles = Node2D.new()
		add_child(bubbles)
		bubble_material = ShaderMaterial.new()
		bubble_material.shader = BUBBLE_SHADER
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
		theme_picker.add_item("Desert")
		controls.add_child(theme_picker)
		theme_picker.item_selected.connect(select_theme)

func setup_water() -> void:
	water = ColorRect.new()
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	water.z_index = -1
	water_material = ShaderMaterial.new()
	water_material.shader = WATER_SHADER
	water.material = water_material
	add_child(water)
	resize_water()
	get_viewport().size_changed.connect(resize_water)
	reset_ripples()

func resize_water() -> void:
	water.size = get_viewport_rect().size
	water_material.set_shader_parameter("viewport_size", water.size)

func reset_ripples() -> void:
	disturbances.resize(RIPPLE_COUNT)
	disturbances.fill(Vector3(0.0, 0.0, 20.0))
	next_ripple = 0
	water_material.set_shader_parameter("disturbances", disturbances)

func add_ripple(point: Vector2) -> void:
	var uv := point / water.size
	disturbances[next_ripple] = Vector3(uv.x, uv.y, 0.0)
	next_ripple = (next_ripple + 1) % RIPPLE_COUNT

func select_theme(index: int) -> void:
	theme = index
	water_material.set_shader_parameter("scene_theme", index)
	reset_ripples()
	bursts.clear()
	fingers.clear()

func spawn_target(y: float) -> void:
	var x := randf_range(RADIUS + 8.0, maxf(RADIUS + 8.0, get_viewport_rect().size.x - RADIUS - 8.0))
	targets.append({
		"pos": Vector2(x, y),
		"speed": randf_range(95.0, 245.0),
		"phase": randf_range(0.0, TAU)
	})

func spawn_bubble(screen: Vector2) -> void:
	var radius := randf_range(19.0, 28.0)
	var visual := ColorRect.new()
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual.material = bubble_material
	visual.size = Vector2.ONE * radius * 2.0
	var point := Vector2(randf_range(radius, maxf(radius, screen.x - radius)), -radius)
	visual.position = point - Vector2.ONE * radius
	bubbles.add_child(visual)
	targets.append({
		"pos": point,
		"radius": radius,
		"velocity": Vector2(randf_range(-40.0, 40.0), randf_range(150.0, 230.0)),
		"settle_y": minf(screen.y - radius, BUBBLE_TOP + randf_range(85.0, 265.0)),
		"dropping": true,
		"phase": randf_range(0.0, TAU),
		"visual": visual,
	})

func update_bubbles(delta: float, screen: Vector2) -> void:
	var capacity := clampi(int(screen.x * maxf(0.0, screen.y - BUBBLE_TOP) / 17500.0), 2, 24)
	bubble_delay -= delta
	if targets.size() < capacity and bubble_delay <= 0.0:
		spawn_bubble(screen)
		bubble_delay = 0.23

	for target in targets:
		var velocity: Vector2 = target.velocity
		if target.dropping:
			if target.pos.y >= target.settle_y:
				target.dropping = false
				velocity = Vector2.from_angle(target.phase) * randf_range(28.0, 60.0)
			else:
				velocity.y = move_toward(velocity.y, 180.0, delta * 145.0)
		else:
			target.phase += delta * 0.85
			velocity += Vector2.from_angle(target.phase) * delta * 12.0
			velocity = velocity.limit_length(68.0)
		target.velocity = velocity
		target.pos += velocity * delta

	for first in range(targets.size()):
		for second in range(first + 1, targets.size()):
			bounce_bubbles(targets[first], targets[second])

	for target in targets:
		var radius: float = target.radius
		var point: Vector2 = target.pos
		var velocity: Vector2 = target.velocity
		var left := radius
		var right := maxf(left, screen.x - radius)
		var bottom := maxf(radius, screen.y - radius)
		var top := minf(BUBBLE_TOP + radius, bottom)
		if point.x < left or point.x > right:
			velocity.x = absf(velocity.x) if point.x < left else -absf(velocity.x)
		point.x = clampf(point.x, left, right)
		if not target.dropping and (point.y < top or point.y > bottom):
			velocity.y = absf(velocity.y) if point.y < top else -absf(velocity.y)
			point.y = clampf(point.y, top, bottom)
		target.pos = point
		target.velocity = velocity
		target.visual.position = point - Vector2.ONE * radius
		target.visual.color = bubble_tint(point / screen.max(Vector2.ONE))

func bounce_bubbles(first: Dictionary, second: Dictionary) -> void:
	var offset: Vector2 = second.pos - first.pos
	var separation: float = first.radius + second.radius
	var distance := offset.length()
	if distance >= separation:
		return
	var normal := offset / distance if distance > 0.001 else Vector2.RIGHT
	var correction := normal * (separation - distance) * 0.5
	first.pos -= correction
	second.pos += correction
	var relative_velocity: Vector2 = second.velocity - first.velocity
	var closing_speed := relative_velocity.dot(normal)
	if closing_speed < 0.0:
		var impulse := normal * closing_speed * 0.88
		first.velocity += impulse
		second.velocity -= impulse

func bubble_tint(uv: Vector2) -> Color:
	match theme:
		Theme.BEACH:
			var shore := 0.70 + 0.085 * sin(uv.x * 3.1 - 0.8)
			return Color("#84cfc5").lerp(Color("#dfbd83"), smoothstep(shore - 0.025, shore + 0.025, uv.y))
		Theme.DESERT:
			return Color("#d5c0a6").lerp(Color("#d88d52"), smoothstep(0.24, 0.69, uv.y))
		_:
			var sky := exp(-8.0 * (uv.x - 0.64) * (uv.x - 0.64))
			return Color("#8cb7a2").lerp(Color("#a9d0d0"), sky)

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
		add_ripple(point)
		for target in targets:
			if point.distance_to(target.pos) <= target.radius and hold_amount(target) < 0.0:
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
	var droplets: Array[Vector2] = []
	if zen:
		targets[index].visual.queue_free()
		for index_in_spray in range(12):
			droplets.append(Vector2(randf_range(-100.0, 100.0), randf_range(-145.0, -48.0)))
	bursts.append({"point": point, "age": 0.0, "droplets": droplets})
	targets.remove_at(index)
	Input.vibrate_handheld(65 if zen else 12)
	if zen:
		add_ripple(point)

func hold_amount(target: Dictionary) -> float:
	for finger in fingers.values():
		if is_same(finger.target, target):
			return finger.hold / HOLD_SECONDS
	return -1.0

func _process(delta: float) -> void:
	var screen := get_viewport_rect().size
	if zen:
		water_time += delta
		for index in range(RIPPLE_COUNT):
			var ripple := disturbances[index]
			ripple.z = minf(ripple.z + delta, 20.0)
			disturbances[index] = ripple
		water_material.set_shader_parameter("elapsed", water_time)
		water_material.set_shader_parameter("disturbances", disturbances)
		update_bubbles(minf(delta, 0.05), screen)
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
		match theme:
			Theme.POND:
				color = Color("#88dcff")
			Theme.BEACH:
				color = Color("#ffc98a")
			Theme.DESERT:
				color = Color("#ffe0a6")
	for trail in trails.values():
		if trail.size() > 1:
			draw_polyline(trail, Color(color, 0.32), 12.0, true)
			draw_polyline(trail, color, 3.0, true)
	for target in targets:
		var fill := maxf(0.0, hold_amount(target))
		if zen:
			if fill > 0.0:
				draw_arc(target.pos, target.radius + 3.0, -PI / 2.0, -PI / 2.0 + TAU * fill, 40, color.lightened(0.35), 3.0, true)
		else:
			var half_extent := Vector2.ONE * RADIUS * 1.24
			draw_texture_rect(button_texture, Rect2(target.pos - half_extent, half_extent * 2.0), false, color)
	for burst in bursts:
		var age: float = burst.age
		var point: Vector2 = burst.point
		if zen:
			var gravity := 340.0 if theme != Theme.DESERT else 155.0
			var spray_color := Color("#d6faff") if theme != Theme.DESERT else Color("#deb079")
			var alpha := 1.0 - age / 0.75
			for velocity: Vector2 in burst.droplets:
				var drop := point + velocity * age + Vector2(0.0, gravity * age * age * 0.5)
				var drop_size := (1.3 + absf(velocity.x) * 0.016) * (0.55 + alpha * 0.45)
				draw_circle(drop, drop_size, Color(spray_color, alpha * 0.9))
			continue
		for index in range(10):
			var velocity := Vector2.from_angle(TAU * index / 10.0) * 100.0
			draw_circle(point + velocity * age + Vector2(0.0, 130.0 * age * age), 3.0, Color(color, 1.0 - age / 0.75))
