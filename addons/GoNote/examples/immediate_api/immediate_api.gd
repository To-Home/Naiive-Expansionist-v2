@tool
extends MoldImmediateDrawer3D

enum ImmediateSubmissionMode { DRAWER_COMPONENT, PURE_IMMEDIATE }

const COMET_ORBIT := 3.7
const COMET_ECCENTRICITY := 0.53
const COMET_INCLINATION := -0.18
const COMET_LONGITUDE := 2.18
const DEFAULT_CAMERA_YAW := 0.68
const DEFAULT_CAMERA_PITCH := 0.58
const DEFAULT_CAMERA_DISTANCE := 15.5
const SUN_POSITION := Vector3.ZERO

var world: MoldRuntimeInstance
var _recorder: MoldImmediateRecorder
@onready var submission_selector: OptionButton = $Interface/SubmissionSelector
@onready var speed_slider: HSlider = $Interface/SpeedSlider
@onready var speed_value: Label = $Interface/SpeedValue
@onready var camera: Camera3D = $Camera3D

var simulation_time := 0.0
var planets: Array[Dictionary] = [
	{"orbit": 0.82, "eccentricity": 0.206, "inclination": 0.122, "longitude": 0.84, "radius": 0.065, "speed": 2.40, "phase": 0.20, "spin": 1.1, "shadow": Color.BLACK, "light": Color("c8bdb0")},
	{"orbit": 1.20, "eccentricity": 0.007, "inclination": 0.059, "longitude": 1.34, "radius": 0.13, "speed": 1.75, "phase": 1.60, "spin": -0.35, "shadow": Color.BLACK, "light": Color("f0cf91")},
	{"orbit": 1.62, "eccentricity": 0.017, "inclination": 0.0, "longitude": -0.19, "radius": 0.145, "speed": 1.35, "phase": 3.00, "spin": 1.8, "shadow": Color.BLACK, "light": Color("58b9ff")},
	{"orbit": 2.02, "eccentricity": 0.093, "inclination": 0.032, "longitude": 0.87, "radius": 0.095, "speed": 1.08, "phase": 4.40, "spin": 1.5, "shadow": Color.BLACK, "light": Color("e77b50")},
	{"orbit": 2.86, "eccentricity": 0.049, "inclination": 0.023, "longitude": 1.75, "radius": 0.32, "speed": 0.62, "phase": 5.10, "spin": 2.4, "shadow": Color.BLACK, "light": Color("e7c89f")},
	{"orbit": 3.58, "eccentricity": 0.057, "inclination": 0.043, "longitude": 1.98, "radius": 0.27, "speed": 0.46, "phase": 0.90, "spin": 2.1, "shadow": Color.BLACK, "light": Color("f1d58e")},
	{"orbit": 4.27, "eccentricity": 0.046, "inclination": 0.013, "longitude": 1.29, "radius": 0.19, "speed": 0.34, "phase": 2.40, "spin": -1.4, "shadow": Color.BLACK, "light": Color("a6e9e8")},
	{"orbit": 4.92, "eccentricity": 0.011, "inclination": 0.031, "longitude": 2.30, "radius": 0.18, "speed": 0.27, "phase": 3.80, "spin": 1.6, "shadow": Color.BLACK, "light": Color("668dff")},
]
var moons: Array[Dictionary] = [
	{"planet": 2, "orbit": 0.30, "radius": 0.040, "speed": 4.80, "phase": 0.3, "inclination": 0.09, "longitude": 0.42, "shadow": Color.BLACK, "light": Color("e2e5e8")},
	{"planet": 4, "orbit": 0.43, "radius": 0.029, "speed": 3.90, "phase": 1.2, "inclination": 0.03, "longitude": 1.14, "shadow": Color.BLACK, "light": Color("f0b36b")},
	{"planet": 4, "orbit": 0.53, "radius": 0.025, "speed": 3.05, "phase": 3.1, "inclination": -0.04, "longitude": 2.42, "shadow": Color.BLACK, "light": Color("c9d7e1")},
	{"planet": 5, "orbit": 0.61, "radius": 0.038, "speed": 2.15, "phase": 2.2, "inclination": 0.08, "longitude": 0.78, "shadow": Color.BLACK, "light": Color("e0b96d")},
	{"planet": 7, "orbit": 0.31, "radius": 0.025, "speed": -2.75, "phase": 4.2, "inclination": -0.12, "longitude": 2.82, "shadow": Color.BLACK, "light": Color("b8c9e8")},
]
var asteroids: Array[Dictionary] = []
var stars: Array[Dictionary] = []
var planet_positions: Array[Vector3] = []
var background_state: MoldRenderState
var guide_state: MoldRenderState
var overlay_state: MoldRenderState
var camera_focus := Vector3.ZERO
var target_focus := Vector3.ZERO
var camera_yaw := DEFAULT_CAMERA_YAW
var target_yaw := DEFAULT_CAMERA_YAW
var camera_pitch := DEFAULT_CAMERA_PITCH
var target_pitch := DEFAULT_CAMERA_PITCH
var camera_distance := DEFAULT_CAMERA_DISTANCE
var target_distance := DEFAULT_CAMERA_DISTANCE
var orbit_dragging := false
var pan_dragging := false
var touch_dragging := false

@export var submission_mode: ImmediateSubmissionMode = ImmediateSubmissionMode.DRAWER_COMPONENT:
	set(value):
		if submission_mode == value: return
		submission_mode = value
		_apply_submission_mode()
		request_redraw()
@export_range(0.0, 60.0, 0.1) var drawer_preview_time := 0.0:
	set(value):
		var next := clampf(value, 0.0, 60.0)
		if is_equal_approx(drawer_preview_time, next): return
		drawer_preview_time = next
		request_redraw()


func _ready() -> void:
	background_state = MoldRenderState.new(1, -30, MoldRenderState.DepthTest.LESS_EQUAL, MoldRenderState.DepthWrite.DISABLED)
	guide_state = MoldRenderState.new(1, -20, MoldRenderState.DepthTest.LESS_EQUAL, MoldRenderState.DepthWrite.DISABLED)
	overlay_state = MoldRenderState.new(1, 20, MoldRenderState.DepthTest.LESS_EQUAL, MoldRenderState.DepthWrite.DISABLED)
	if not Engine.is_editor_hint():
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 44.0
		camera.near = 0.1
		camera.far = 80.0
		_update_camera_transform()
	asteroids = _build_asteroids(176)
	stars = _build_stars(420)
	planet_positions.resize(planets.size())
	submission_selector.clear()
	for name in ImmediateSubmissionMode:
		var label: String = name.to_pascal_case().replace("Gpu", "GPU").replace("Cpu", "CPU")
		submission_selector.add_item(label, ImmediateSubmissionMode[name])
	submission_selector.selected = submission_selector.get_item_index(submission_mode)
	submission_selector.item_selected.connect(_on_submission_selected)
	speed_value.text = "0× — 4×"
	_apply_submission_mode()
	request_redraw()


func _exit_tree() -> void:
	if is_instance_valid(submission_selector) and submission_selector.item_selected.is_connected(_on_submission_selected):
		submission_selector.item_selected.disconnect(_on_submission_selected)
	_dispose_direct_world()
	super._exit_tree()


func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	_animate_camera(delta)
	var speed := float(speed_slider.value)
	simulation_time += delta * speed
	if submission_mode != ImmediateSubmissionMode.PURE_IMMEDIATE: return
	_ensure_direct_world()
	var token := _recorder.begin()
	_draw_solar_system(_recorder, token)
	_recorder.end(token)


func draw_molds(draw: MoldImmediateRecorder, token: int, _camera: Camera3D) -> void:
	_draw_solar_system(draw, token)


func is_drawer_enabled() -> bool:
	return submission_mode == ImmediateSubmissionMode.DRAWER_COMPONENT


func _draw_solar_system(draw: MoldImmediateRecorder, token: int) -> void:
	# Keep scopes small so every drawing group starts clean. One big scope
	# would only reset the state after we are already done drawing.
	_draw_stars(draw, token)
	_draw_orbit_guides(draw, token)
	_draw_asteroid_belt(draw, token)
	_draw_sun(draw, token)
	var planet_count := planets.size()
	for index in planet_count:
		var planet := planets[index]
		var position := _orbit_position(planet.orbit, planet.eccentricity, planet.inclination, planet.longitude, _animation_time() * planet.speed + planet.phase)
		planet_positions[index] = position
		_draw_planet(draw, token, index, planet, position)
	_draw_moons(draw, token)
	_draw_comet(draw, token)


func _animation_time() -> float:
	return drawer_preview_time if Engine.is_editor_hint() else simulation_time


func _on_submission_selected(index: int) -> void:
	submission_mode = submission_selector.get_item_id(index)


func _apply_submission_mode() -> void:
	if Engine.is_editor_hint() or not is_inside_tree(): return
	if submission_mode == ImmediateSubmissionMode.PURE_IMMEDIATE:
		_ensure_direct_world()
	else:
		_dispose_direct_world()


func _ensure_direct_world() -> void:
	if world: return
	var settings := MoldWorldSettings.new()
	settings.capacity = 4096
	settings.retained_unused_mesh_count = 32
	settings.lod_mode = MoldWorldSettings.LodMode.CONTINUOUS
	settings.lod_transition_width = 0.15
	world = MoldRuntime.create_instance(self, settings)
	_recorder = world.create_immediate_recorder()


func _dispose_direct_world() -> void:
	if world: world.dispose()
	world = null
	_recorder = null


func _draw_stars(draw: MoldImmediateRecorder, token: int) -> void:
	draw.push_state(token)
	draw.set_render_state(token, background_state)
	for star in stars:
		var pulse: float = 0.86 + 0.14 * sin(_animation_time() * 0.55 + star.phase)
		var color: Color = star.color
		color.a = star.brightness * pulse
		draw.set_additive(token, color)
		if star.pointed:
			draw.regular_polygon(token, 4, star.radius, 0.18, 0.0, TAU, MoldShape.BillboardMode.FACE_CAMERA, star.position, Quaternion.IDENTITY, Vector3.ONE * (0.88 + pulse * 0.18))
		else:
			draw.disc(token, star.radius, 0.0, TAU, MoldShape.BillboardMode.FACE_CAMERA, star.position, Quaternion.IDENTITY, Vector3.ONE * (0.88 + pulse * 0.18))
	draw.pop_state(token)


func _draw_orbit_guides(draw: MoldImmediateRecorder, token: int) -> void:
	draw.push_state(token)
	draw.set_render_state(token, guide_state)
	draw.set_transparent(token, Color(0.28, 0.48, 0.66, 0.16))
	for planet in planets:
		_draw_orbit_ellipse(draw, token, planet.orbit, planet.eccentricity, planet.inclination, planet.longitude, 0.0045)
	draw.set_transparent(token, Color(0.58, 0.54, 0.46, 0.10))
	_draw_orbit_ellipse(draw, token, 2.31, 0.035, -0.045, 0.35, 0.004)
	_draw_orbit_ellipse(draw, token, 2.62, 0.035, 0.045, 1.78, 0.004)
	draw.set_dash_fixed_count(token, 96, 0.74, _animation_time() * 0.025, MoldDash.Type.ROUNDED, 0.65)
	draw.set_transparent(token, Color(0.56, 0.72, 0.88, 0.22))
	_draw_orbit_ellipse(draw, token, COMET_ORBIT, COMET_ECCENTRICITY, COMET_INCLINATION, COMET_LONGITUDE, 0.005)
	draw.pop_state(token)


func _draw_asteroid_belt(draw: MoldImmediateRecorder, token: int) -> void:
	for asteroid in asteroids:
		var position := _orbit_position(asteroid.orbit, asteroid.eccentricity, asteroid.inclination, asteroid.longitude, _animation_time() * asteroid.speed + asteroid.phase)
		draw.push_state(token)
		draw.set_position(token, position)
		draw.set_rotation(token, Quaternion.from_euler(Vector3(asteroid.phase, _animation_time() * asteroid.spin + asteroid.phase, asteroid.longitude * 0.72)))
		draw.set_scale(token, Vector3(1.35, 0.72, 1.0))
		draw.set_dual_directional(token, asteroid.shadow, asteroid.light, _direction_to_sun(position), MoldStyle.GradientSpace.WORLD, MoldStyle.BlendMode.OPAQUE, MoldStyle.ColorInterpolation.OKLAB)
		draw.regular_prism(token, asteroid.sides, asteroid.radius, asteroid.radius * 1.2, 0.22, MoldShape.Detail.MINIMAL)
		draw.pop_state(token)


func _draw_sun(draw: MoldImmediateRecorder, token: int) -> void:
	var pulse := 1.0 + sin(_animation_time() * 1.7) * 0.025
	draw.push_state(token)
	draw.set_render_state(token, background_state)
	draw.set_dual_radial(token, Color(1.0, 0.72, 0.18, 0.42), Color(1.0, 0.18, 0.03, 0.0), MoldStyle.BlendMode.ADDITIVE, MoldStyle.ColorInterpolation.OKLAB, 1.8)
	draw.disc(token, 0.82, 0.0, TAU, MoldShape.BillboardMode.FACE_CAMERA, Vector3.ZERO, Quaternion.IDENTITY, Vector3.ONE * pulse)
	draw.set_additive(token, Color(1.0, 0.45, 0.08, 0.55))
	for flare in 3:
		draw.set_rotation(token, Quaternion.from_euler(Vector3(flare * 0.65, _animation_time() * (0.24 + flare * 0.07) + flare * 1.97, flare * 0.89)))
		draw.torus(token, 0.51 + flare * 0.035, 0.018, 0.0, 0.72, MoldShape.Detail.LOW)
	draw.pop_state(token)
	draw.push_state(token)
	draw.set_dual_directional(token, Color("ff8a20"), Color("fffce0"), Vector3.UP, MoldStyle.GradientSpace.WORLD, MoldStyle.BlendMode.OPAQUE, MoldStyle.ColorInterpolation.OKLAB, 1.35)
	draw.sphere(token, 0.44, MoldShape.Detail.HIGH, Vector3.ZERO, Quaternion.IDENTITY, Vector3.ONE * pulse)
	draw.pop_state(token)


func _draw_planet(draw: MoldImmediateRecorder, token: int, index: int, planet: Dictionary, position: Vector3) -> void:
	var light_direction := _direction_to_sun(position)
	_draw_planet_rings(draw, token, index, position, light_direction)
	draw.push_state(token)
	draw.set_position(token, position)
	draw.set_rotation(token, Quaternion(Vector3.UP, _animation_time() * planet.spin))
	draw.set_dual_directional(token, planet.shadow, planet.light, light_direction, MoldStyle.GradientSpace.WORLD, MoldStyle.BlendMode.OPAQUE, MoldStyle.ColorInterpolation.OKLAB, 0.08 if index == 2 else 0.02)
	draw.sphere(token, planet.radius, MoldShape.Detail.HIGH)
	draw.pop_state(token)
	_draw_planet_details(draw, token, index, planet, position, light_direction)


func _draw_planet_rings(draw: MoldImmediateRecorder, token: int, index: int, position: Vector3, light_direction: Vector3) -> void:
	if index != 5 and index != 6: return
	draw.push_state(token)
	draw.set_position(token, position)
	var axial_tilt := deg_to_rad(26.7 if index == 5 else 82.2)
	draw.set_rotation(token, Quaternion(Vector3.UP, planets[index].longitude) * Quaternion(Vector3.RIGHT, PI * 0.5 + axial_tilt))
	draw.set_dual_directional(token, Color("57483b") if index == 5 else Color("315c68"), Color("f0d79d") if index == 5 else Color("9ad8dc"), light_direction, MoldStyle.GradientSpace.WORLD, MoldStyle.BlendMode.OPAQUE, MoldStyle.ColorInterpolation.OKLAB)
	if index == 5:
		draw.disc_rim(token, 0.48, 0.085)
		draw.set_dual_directional(token, Color("6a5847"), Color("fff0c2"), light_direction, MoldStyle.GradientSpace.WORLD, MoldStyle.BlendMode.OPAQUE, MoldStyle.ColorInterpolation.OKLAB)
		draw.disc_rim(token, 0.36, 0.045)
	else:
		draw.disc_rim(token, 0.28, 0.018)
	draw.pop_state(token)


func _draw_planet_details(draw: MoldImmediateRecorder, token: int, index: int, planet: Dictionary, position: Vector3, light_direction: Vector3) -> void:
	draw.push_state(token)
	draw.set_position(token, position)
	draw.set_render_state(token, overlay_state)
	if index == 1 or index == 2 or index == 7:
		var atmosphere := Color(1.0, 0.76, 0.36, 0.34) if index == 1 else Color(0.35, 0.72, 1.0, 0.56) if index == 2 else Color(0.28, 0.50, 1.0, 0.30)
		var transparent_atmosphere := atmosphere
		transparent_atmosphere.a = 0.0
		draw.set_dual_directional(token, transparent_atmosphere, atmosphere, light_direction, MoldStyle.GradientSpace.WORLD, MoldStyle.BlendMode.ADDITIVE, MoldStyle.ColorInterpolation.OKLAB)
		draw.sphere(token, planet.radius + (0.018 if index == 2 else 0.013), MoldShape.Detail.HIGH)
	if index == 2:
		draw.set_rotation(token, Quaternion(Vector3.BACK, deg_to_rad(-23.4)) * Quaternion(Vector3.UP, _animation_time() * planet.spin))
		draw.set_dual_directional(token, Color.BLACK, Color("76b85a"), light_direction, MoldStyle.GradientSpace.WORLD, MoldStyle.BlendMode.OPAQUE, MoldStyle.ColorInterpolation.OKLAB)
		draw.sphere(token, 0.038, MoldShape.Detail.MINIMAL, Vector3(-0.065, 0.035, -0.105), Quaternion.IDENTITY, Vector3(1.35, 0.62, 0.28))
		draw.sphere(token, 0.030, MoldShape.Detail.MINIMAL, Vector3(0.074, -0.048, 0.105), Quaternion.IDENTITY, Vector3(1.15, 0.72, 0.26))
	if index == 4:
		draw.set_rotation(token, Quaternion(Vector3.BACK, deg_to_rad(-3.1)))
		draw.set_transparent(token, Color(0.48, 0.23, 0.13, 0.48))
		draw.torus(token, 0.292, 0.022, 0.0, TAU, MoldShape.Detail.LOW, Vector3(0.0, -0.075, 0.0))
		draw.torus(token, 0.316, 0.020, 0.0, TAU, MoldShape.Detail.LOW, Vector3(0.0, 0.012, 0.0))
		draw.set_transparent(token, Color(1.0, 0.88, 0.66, 0.38))
		draw.torus(token, 0.275, 0.018, 0.0, TAU, MoldShape.Detail.LOW, Vector3(0.0, 0.095, 0.0))
	draw.pop_state(token)


func _draw_moons(draw: MoldImmediateRecorder, token: int) -> void:
	for moon in moons:
		var parent := planet_positions[moon.planet]
		var angle: float = _animation_time() * moon.speed + moon.phase
		var plane := _orbit_plane(moon.inclination, moon.longitude)
		var offset := plane * Vector3(cos(angle) * moon.orbit, sin(angle) * moon.orbit * 0.72, 0.0)
		var position := parent + offset
		draw.push_state(token)
		draw.set_position(token, parent)
		draw.set_rotation(token, plane)
		draw.set_scale(token, Vector3(moon.orbit, moon.orbit * 0.72, 1.0))
		draw.set_transparent(token, Color(0.58, 0.68, 0.78, 0.13))
		draw.disc_rim(token, 1.0, 0.006)
		draw.pop_state(token)
		draw.push_state(token)
		draw.set_position(token, position)
		draw.set_dual_directional(token, moon.shadow, moon.light, _direction_to_sun(position), MoldStyle.GradientSpace.WORLD, MoldStyle.BlendMode.OPAQUE, MoldStyle.ColorInterpolation.OKLAB)
		draw.sphere(token, moon.radius, MoldShape.Detail.MINIMAL)
		draw.pop_state(token)


func _draw_comet(draw: MoldImmediateRecorder, token: int) -> void:
	var position := _orbit_position(COMET_ORBIT, COMET_ECCENTRICITY, COMET_INCLINATION, COMET_LONGITUDE, _animation_time() * 0.18 + 2.65)
	var away_from_sun := position.normalized() if position.length_squared() > 0.000001 else Vector3.RIGHT
	var side := away_from_sun.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.000001 else Vector3.RIGHT
	draw.push_state(token)
	draw.set_render_state(token, overlay_state)
	draw.set_dash_length(token, 0.065, 0.045, MoldDash.Snap.TILING,
		-_animation_time() * 0.055)
	draw.set_dual_directional(token, Color(0.82, 0.94, 1.0, 0.78), Color(0.18, 0.48, 1.0, 0.0), away_from_sun, MoldStyle.GradientSpace.WORLD, MoldStyle.BlendMode.ADDITIVE, MoldStyle.ColorInterpolation.OKLAB, 0.85)
	for tail in range(-1, 2):
		var spread := tail * 0.025
		var thickness := 0.032 if tail == 0 else 0.018
		draw.line_2d(token, position + away_from_sun * 0.055 + side * spread, position + away_from_sun * (0.68 + abs(tail) * 0.16) + side * spread * 3.5, thickness, MoldShape.BillboardMode.FACE_CAMERA)
	draw.set_position(token, position)
	draw.set_dash(token, null)
	draw.set_dual_radial(token, Color(0.94, 0.99, 1.0, 0.76), Color(0.18, 0.55, 1.0, 0.0), MoldStyle.BlendMode.ADDITIVE, MoldStyle.ColorInterpolation.OKLAB, 1.1)
	draw.disc(token, 0.14, 0.0, TAU, MoldShape.BillboardMode.FACE_CAMERA)
	draw.set_dual_directional(token, Color.BLACK, Color("e9f3f7"), _direction_to_sun(position), MoldStyle.GradientSpace.WORLD, MoldStyle.BlendMode.OPAQUE, MoldStyle.ColorInterpolation.OKLAB)
	draw.sphere(token, 0.055, MoldShape.Detail.MINIMAL)
	draw.pop_state(token)


func _draw_orbit_ellipse(draw: MoldImmediateRecorder, token: int, radius: float, eccentricity: float, inclination: float, longitude: float, thickness: float) -> void:
	var semi_minor := radius * sqrt(1.0 - eccentricity * eccentricity)
	var plane := _orbit_plane(inclination, longitude)
	draw.set_position(token, plane * Vector3(-radius * eccentricity, 0.0, 0.0))
	draw.set_rotation(token, plane)
	draw.set_scale(token, Vector3(radius, semi_minor, 1.0))
	draw.disc_rim(token, 1.0, thickness)


func _orbit_position(radius: float, eccentricity: float, inclination: float, longitude: float, mean_anomaly: float) -> Vector3:
	var mean := fposmod(mean_anomaly, TAU)
	var eccentric_anomaly := mean
	for _iteration in 4:
		eccentric_anomaly -= (eccentric_anomaly - eccentricity * sin(eccentric_anomaly) - mean) / (1.0 - eccentricity * cos(eccentric_anomaly))
	var semi_minor := radius * sqrt(1.0 - eccentricity * eccentricity)
	return _orbit_plane(inclination, longitude) * Vector3(radius * (cos(eccentric_anomaly) - eccentricity), semi_minor * sin(eccentric_anomaly), 0.0)


static func _orbit_plane(inclination: float, longitude: float) -> Quaternion:
	return Quaternion(Vector3.UP, longitude) * Quaternion(Vector3.RIGHT, PI * 0.5 + inclination)


static func _direction_to_sun(position: Vector3) -> Vector3:
	var to_sun := SUN_POSITION - position
	return to_sun.normalized() if to_sun.length_squared() > 0.000001 else Vector3.UP


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				orbit_dragging = event.pressed and not event.shift_pressed
				pan_dragging = event.pressed and event.shift_pressed
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				pan_dragging = event.pressed
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed: _zoom_camera(-1.15 * event.factor)
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed: _zoom_camera(1.15 * event.factor)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if orbit_dragging: _orbit_camera(event.relative)
		if pan_dragging: _pan_camera(event.relative)
		if orbit_dragging or pan_dragging: get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		touch_dragging = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and touch_dragging:
		_orbit_camera(event.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_reset_camera()
		get_viewport().set_input_as_handled()


func _orbit_camera(relative: Vector2) -> void:
	target_yaw = wrapf(target_yaw - relative.x * 0.006, -PI, PI)
	target_pitch = clampf(target_pitch + relative.y * 0.006, 0.12, 1.45)


func _pan_camera(relative: Vector2) -> void:
	var scale := target_distance * 0.0011
	target_focus += camera.global_basis.x * (-relative.x * scale) + camera.global_basis.y * (-relative.y * scale)
	if target_focus.length() > 5.5: target_focus = target_focus.normalized() * 5.5


func _zoom_camera(amount: float) -> void:
	target_distance = clampf(target_distance + amount, 6.5, 28.0)


func _reset_camera() -> void:
	target_focus = Vector3.ZERO
	target_yaw = DEFAULT_CAMERA_YAW
	target_pitch = DEFAULT_CAMERA_PITCH
	target_distance = DEFAULT_CAMERA_DISTANCE


func _animate_camera(delta: float) -> void:
	var blend := 1.0 - exp(-delta * 12.0)
	camera_yaw = lerp_angle(camera_yaw, target_yaw, blend)
	camera_pitch = lerpf(camera_pitch, target_pitch, blend)
	camera_distance = lerpf(camera_distance, target_distance, blend)
	camera_focus = camera_focus.lerp(target_focus, blend)
	_update_camera_transform()


func _update_camera_transform() -> void:
	var horizontal := cos(camera_pitch)
	var direction := Vector3(sin(camera_yaw) * horizontal, sin(camera_pitch), cos(camera_yaw) * horizontal)
	camera.position = camera_focus + direction * camera_distance
	camera.look_at(camera_focus, Vector3.UP)


static func _build_asteroids(count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in count:
		var tone := _hash_01(index, 8)
		result.append({
			"orbit": lerpf(2.31, 2.62, _hash_01(index, 1)),
			"eccentricity": lerpf(0.01, 0.065, _hash_01(index, 2)),
			"inclination": lerpf(-0.055, 0.055, _hash_01(index, 3)),
			"longitude": _hash_01(index, 10) * TAU,
			"phase": _hash_01(index, 4) * TAU,
			"speed": lerpf(0.70, 0.92, _hash_01(index, 5)),
			"spin": lerpf(-2.4, 2.4, _hash_01(index, 6)),
			"radius": lerpf(0.012, 0.029, _hash_01(index, 7)),
			"sides": 5 + floori(_hash_01(index, 9) * 4.0),
			"shadow": Color.BLACK,
			"light": Color("8a7867").lerp(Color("c0a17e"), tone),
		})
	return result


static func _build_stars(count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in count:
		var vertical := lerpf(-1.0, 1.0, _hash_01(index, 1))
		var azimuth := _hash_01(index, 2) * TAU
		var horizontal := sqrt(1.0 - vertical * vertical)
		var distance := lerpf(25.0, 31.0, _hash_01(index, 8))
		result.append({
			"position": Vector3(cos(azimuth) * horizontal, vertical, sin(azimuth) * horizontal) * distance,
			"radius": lerpf(0.025, 0.072, _hash_01(index, 3)),
			"phase": _hash_01(index, 5) * TAU,
			"brightness": lerpf(0.28, 0.82, _hash_01(index, 6)),
			"color": Color("91b8ff").lerp(Color("fff1cd"), _hash_01(index, 4)),
			"pointed": _hash_01(index, 7) > 0.82,
		})
	return result


static func _hash_01(index: int, salt: int) -> float:
	return fposmod(sin(index * 127.1 + salt * 311.7) * 43758.5453, 1.0)
