extends Node2D

const RADIUS := 29.0
const ROUND_SECONDS := 60.0
const COMBO_SIZE := 4
const CASCADE_COLORS := [Color("#88dcff"), Color("#ffc98a"), Color("#ff63e6"), Color("#a0ebdc")]
const LANDSCAPE_SHADER := preload("res://zen_water.gdshader")
const DISTURBANCE_COUNT := 8
enum CascadeTheme { POND, DESERT, NEON, BEACH }
const NEON_COLORS := [Color("#ff63e6"), Color("#38f9ff"), Color("#bb84ff")]

var landscape: ColorRect
var landscape_material: ShaderMaterial
var disturbances := PackedVector3Array()
var next_disturbance := 0
var targets: Array[Dictionary] = []
var fingers: Dictionary = {}
var trails: Array[Dictionary] = []
var trail_time := 0.0
var bursts: Array[Dictionary] = []
var spawn_delay := 0.0
var cascade_theme := 0
var remaining := ROUND_SECONDS
var popped := 0
var round_label: Label
var results: VBoxContainer
var button_texture: Texture2D

func _ready() -> void:
	setup_landscape()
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
	hint.text = "Swipe 4 in a row"
	controls.add_child(hint)
	var theme_picker := OptionButton.new()
	for theme in ["Pond", "Desert", "Neon", "Beach"]:
		theme_picker.add_item(theme)
	controls.add_child(theme_picker)
	theme_picker.item_selected.connect(select_cascade_theme)

	round_label = Label.new()
	round_label.position = Vector2(16, 72)
	hud.add_child(round_label)
	update_round_label()

	var center := CenterContainer.new()
	hud.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	results = VBoxContainer.new()
	center.add_child(results)
	var summary := Label.new()
	summary.name = "Summary"
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	results.add_child(summary)
	var replay := Button.new()
	replay.text = "Play again"
	replay.custom_minimum_size.y = 48
	results.add_child(replay)
	replay.pressed.connect(restart_round)
	results.hide()

func setup_landscape() -> void:
	landscape = ColorRect.new()
	landscape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	landscape.z_index = -1
	landscape_material = ShaderMaterial.new()
	landscape_material.shader = LANDSCAPE_SHADER
	landscape_material.set_shader_parameter("cascade_style", true)
	landscape.material = landscape_material
	add_child(landscape)
	resize_landscape()
	get_viewport().size_changed.connect(resize_landscape)
	reset_disturbances()

func resize_landscape() -> void:
	landscape.size = get_viewport_rect().size
	landscape_material.set_shader_parameter("viewport_size", landscape.size)

func reset_disturbances() -> void:
	disturbances.resize(DISTURBANCE_COUNT)
	disturbances.fill(Vector3(0.0, 0.0, 20.0))
	next_disturbance = 0
	landscape_material.set_shader_parameter("disturbances", disturbances)

func select_cascade_theme(index: int) -> void:
	cascade_theme = index
	landscape.visible = index != CascadeTheme.NEON
	var shader_theme := 0
	if index == CascadeTheme.BEACH:
		shader_theme = 1
	elif index == CascadeTheme.DESERT:
		shader_theme = 2
	landscape_material.set_shader_parameter("scene_theme", shader_theme)
	reset_disturbances()

func update_round_label() -> void:
	round_label.text = "%ds   •   %d popped" % [ceili(remaining), popped]

func restart_round() -> void:
	remaining = ROUND_SECONDS
	popped = 0
	spawn_delay = 0.0
	bursts.clear()
	reset_disturbances()
	results.hide()
	update_round_label()

func finish_round() -> void:
	targets.clear()
	fingers.clear()
	trails.clear()
	var summary := results.get_node("Summary") as Label
	summary.text = "Round complete\n%d popped" % popped
	results.show()

func spawn_target(y: float) -> void:
	var x := randf_range(RADIUS + 8.0, maxf(RADIUS + 8.0, get_viewport_rect().size.x - RADIUS - 8.0))
	targets.append({
		"pos": Vector2(x, y),
		"speed": randf_range(95.0, 245.0),
		"neon": randi_range(0, NEON_COLORS.size() - 1)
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
	if remaining <= 0.0:
		return
	fingers[id] = {"point": point, "combo": 0}
	sweep(id, point, point)

func move_touch(id: int, point: Vector2) -> void:
	if not fingers.has(id):
		return
	var previous: Vector2 = fingers[id].point
	sweep(id, previous, point)
	if previous.distance_squared_to(point) > 1.0:
		trails.append({
			"start": previous,
			"end": point,
			"theme": cascade_theme,
			"time": trail_time
		})
	fingers[id].point = point

func end_touch(id: int) -> void:
	fingers.erase(id)

func sweep(id: int, from: Vector2, to: Vector2) -> void:
	var hits: Array[Dictionary] = []
	var offset := to - from
	var direction := offset.normalized()
	for index in range(targets.size()):
		var point: Vector2 = targets[index].pos
		var closest := Geometry2D.get_closest_point_to_segment(point, from, to) if from != to else from
		if closest.distance_to(point) <= RADIUS:
			var depth := point.distance_squared_to(from + direction * (point - from).dot(direction))
			var entry := maxf(0.0, (point - from).dot(direction) - sqrt(maxf(0.0, RADIUS * RADIUS - depth)))
			hits.append({"target": targets[index], "entry": entry})
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.entry < b.entry)
	for hit in hits:
		var index := targets.find(hit.target)
		fingers[id].combo += 1
		popped += 1
		pop_target(index, fingers[id].combo % COMBO_SIZE == 0)
	if not hits.is_empty():
		update_round_label()

func pop_target(index: int, combo := false) -> void:
	var point: Vector2 = targets[index].pos
	bursts.append({
		"point": point, "age": 0.0, "combo": combo,
		"theme": cascade_theme, "neon": targets[index].neon
	})
	targets.remove_at(index)
	Input.vibrate_handheld(65 if combo else 12)
	if landscape.visible:
		var uv := point / landscape.size.max(Vector2.ONE)
		disturbances[next_disturbance] = Vector3(uv.x, uv.y, 0.0)
		next_disturbance = (next_disturbance + 1) % DISTURBANCE_COUNT

func _process(delta: float) -> void:
	trail_time += delta
	while not trails.is_empty() and trail_time - trails[0].time >= 0.55:
		trails.pop_front()
	var screen := get_viewport_rect().size
	if landscape.visible:
		for index in range(DISTURBANCE_COUNT):
			var disturbance := disturbances[index]
			disturbance.z = minf(disturbance.z + delta, 20.0)
			disturbances[index] = disturbance
		landscape_material.set_shader_parameter("elapsed", trail_time)
		landscape_material.set_shader_parameter("disturbances", disturbances)
	if remaining > 0.0:
		remaining = maxf(0.0, remaining - delta)
		update_round_label()
		if remaining <= 0.0:
			finish_round()
		else:
			process_cascade(delta, screen)
	for index in range(bursts.size() - 1, -1, -1):
		bursts[index].age += delta
		if bursts[index].age >= 0.75:
			bursts.remove_at(index)
	queue_redraw()

func process_cascade(delta: float, screen: Vector2) -> void:
	spawn_delay -= delta
	if spawn_delay <= 0.0:
		spawn_target(104.0)
		spawn_delay = 0.45
	for index in range(targets.size() - 1, -1, -1):
		var target := targets[index]
		target.pos.y += target.speed * delta
		if target.pos.y > screen.y + RADIUS:
			targets.remove_at(index)
	for id in fingers:
		var point: Vector2 = fingers[id].point
		sweep(id, point, point)

func _draw() -> void:
	if cascade_theme == CascadeTheme.NEON:
		draw_rect(get_viewport_rect(), Color("#10091e"))
	for trail in trails:
		draw_swipe_trail(trail)
	for target in targets:
		var point: Vector2 = target.pos
		var color: Color = CASCADE_COLORS[cascade_theme]
		if cascade_theme == CascadeTheme.NEON:
			color = NEON_COLORS[target.neon]
			draw_circle(point, RADIUS + 7.0, Color(color, 0.10))
		else:
			draw_line(point - Vector2(0, RADIUS * 1.8), point, Color(color, 0.19), 8.0, true)
		var half_extent := Vector2.ONE * RADIUS * 1.24
		draw_texture_rect(button_texture, Rect2(point - half_extent, half_extent * 2.0), false, color)
	for burst in bursts:
		var age: float = burst.age
		var point: Vector2 = burst.point
		if burst.combo:
			draw_combo_burst(point, age, burst.theme)
			continue
		var burst_color: Color = NEON_COLORS[burst.neon] if burst.theme == CascadeTheme.NEON else CASCADE_COLORS[burst.theme]
		for index in range(10):
			var velocity := Vector2.from_angle(TAU * index / 10.0) * 100.0
			draw_circle(point + velocity * age + Vector2(0.0, 130.0 * age * age), 3.0, Color(burst_color, 1.0 - age / 0.75))

func draw_combo_burst(point: Vector2, age: float, theme: int) -> void:
	var fade := 1.0 - age / 0.75
	var color: Color = CASCADE_COLORS[theme]
	match theme:
		0:
			for ring in range(2):
				draw_arc(point, 12.0 + age * (110.0 + ring * 65.0), 0.0, TAU, 48, Color(color, fade * 0.7), 2.0, true)
			for index in range(20):
				var velocity := Vector2.from_angle(TAU * index / 20.0) * (95.0 + (index % 4) * 30.0)
				var drop := point + velocity * age + Vector2(0.0, 190.0 * age * age)
				draw_line(drop, drop - velocity * 0.035 * fade, Color(color, fade), 3.0, true)
		1:
			draw_circle(point + Vector2(0.0, -36.0 * age), 18.0 + 85.0 * age, Color(color, fade * 0.17))
			for index in range(36):
				var velocity := Vector2.from_angle(TAU * index / 36.0) * (45.0 + (index % 7) * 19.0)
				var grain := point + velocity * age + Vector2(0.0, 100.0 * age * age - 65.0 * age)
				draw_circle(grain, (1.0 + index % 3) * fade, Color(color, fade), true, -1.0, true)
		2:
			draw_circle(point, 24.0 + 45.0 * age, Color(color, fade * fade * 0.24))
			for index in range(24):
				var ray := Vector2.from_angle(TAU * index / 24.0)
				var tip := point + ray * (17.0 + age * (170.0 + (index % 5) * 28.0))
				var tail := tip - ray * (26.0 * fade)
				var light: Color = NEON_COLORS[index % NEON_COLORS.size()]
				draw_line(tail, tip, Color(light, fade * 0.27), 8.0, true)
				draw_line(tail, tip, Color(light, fade), 2.0, true)
		3:
			for index in range(24):
				var angle := TAU * index / 24.0
				var velocity := Vector2.from_angle(angle) * (80.0 + (index % 5) * 24.0)
				velocity.y *= 0.52
				var foam := point + velocity * age + Vector2(0.0, 115.0 * age * age)
				draw_circle(foam, (2.0 + index % 3) * fade, Color("#e3faf3", fade * 0.9))

func draw_swipe_trail(trail: Dictionary) -> void:
	var age := trail_time - float(trail.time)
	var fade := 1.0 - age / 0.55
	var start: Vector2 = trail.start
	var end: Vector2 = trail.end
	var color: Color = CASCADE_COLORS[trail.theme]
	var normal := (end - start).normalized().orthogonal()
	match int(trail.theme):
		0:
			draw_line(start, end, Color(color, fade * 0.24), 14.0, true)
			draw_line(start, end, Color("#d9faff", fade * 0.85), 3.0, true)
			for side in [-1, 1]:
				var drift := normal * float(side) * (5.0 + age * 26.0)
				draw_line(start + drift, end + drift, Color(color, fade * 0.5), 1.5, true)
		1:
			draw_line(start, end, Color(color, fade * 0.20), 10.0 + age * 14.0, true)
			var grains := clampi(ceili(start.distance_to(end) / 6.0), 2, 32)
			for index in range(grains):
				var position := start.lerp(end, (index + 0.5) / grains)
				var drift := normal * sin(index * 2.4) * (3.0 + age * 35.0)
				draw_circle(position + drift + Vector2(0.0, 28.0 * age), 1.5, Color(color, fade * 0.85), true, -1.0, true)
		2:
			var hue := fposmod(trail.time * 0.8 + 0.48, 1.0)
			color = Color.from_hsv(hue, 0.68, 1.0)
			draw_line(start, end, Color(color, fade * 0.20), 18.0, true)
			draw_line(start, end, Color(color, fade * 0.65), 8.0, true)
			draw_line(start, end, Color("#fff0ff", fade), 2.5, true)
		3:
			draw_line(start, end, Color(color, fade * 0.30), 17.0 + age * 12.0, true)
			draw_line(start, end, Color("#e3faf3", fade * 0.85), 3.5, true)
			var foam_count := clampi(ceili(start.distance_to(end) / 8.0), 1, 20)
			for index in range(foam_count):
				var position := start.lerp(end, (index + 0.5) / foam_count)
				var drift := normal * sin(index * 2.1) * (3.0 + age * 28.0)
				draw_circle(position + drift, 1.8, Color("#e3faf3", fade))
