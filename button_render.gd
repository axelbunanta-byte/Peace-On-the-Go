extends SubViewport
## Renders a lit 3D button once for reuse by the screen-space playfield.

const CAP_COLOR := Color("#c5c5c5")

func _ready() -> void:
	size = Vector2i(192, 192)
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.45
	add_child(camera)
	camera.position = Vector3(0.0, 4.5, 2.25)
	camera.look_at(Vector3.ZERO)
	camera.make_current()

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	key.light_energy = 1.45
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-27.0, 145.0, 0.0)
	fill.light_energy = 0.55
	add_child(fill)

	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#d7e5fa")
	environment.environment.ambient_light_energy = 0.35
	add_child(environment)

	add_layer(1.00, 0.94, 0.23, -0.18, CAP_COLOR.darkened(0.70))
	add_layer(0.90, 0.94, 0.15, 0.00, CAP_COLOR.darkened(0.35))
	add_layer(0.79, 0.90, 0.12, 0.13, CAP_COLOR)
	add_layer(0.65, 0.70, 0.04, 0.20, CAP_COLOR.lightened(0.20))
	render_target_update_mode = SubViewport.UPDATE_ONCE

func add_layer(top: float, bottom: float, height: float, y: float, color: Color) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.rings = 0
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.42
	var layer := MeshInstance3D.new()
	layer.mesh = cylinder
	layer.material_override = material
	layer.position.y = y
	add_child(layer)
