extends "res://examples/playable_showcases/shared/showcase_scene.gd"

## Free flight above a geometric sea. All visible geometry, including the wakes,
## polygon wings, clouds, input diagrams and instruments, is rendered by Mold.
# Blue water/cool foam describe the sea; warm limestone frames the route.
# Coral identifies the craft, amber rewards, and pink only powers the engines.
const ReflectionPass = preload("res://examples/playable_showcases/shared/planar_reflections.gd")
const SEA := Color("087fb5")
const SKY := Color("62cee8")
const FOAM := Color("e5faf4")
const FOAM_EDGE := Color("90dcdd")
const STONE := Color("bd9772")
const STONE_LIGHT := Color("f6d7a3")
const CORAL := Color("ff5b43")
const CORAL_LIGHT := Color("ff966b")
const ENGINE_GLOW := Color("ff619a")
const WAKE_POINTS := 72
const BOLT_COUNT := 28
const SPLASH_COUNT := 160
const CRUISE_FOV := 63.0
const BOOST_FOV := 78.0

var _reflections
var _ship_position := Vector3(0, 2.8, 82)
var _heading := 0.0
var _pitch := 0.0
var _bank := 0.0
var _speed := 32.0
var _craft_clearance := 1.25
var _boost_charge := 1.0
var _boost_active := false
var _boost_locked := false
var _boost_blend := 0.0
var _roll_time := 0.0
var _roll_direction := 1.0
var _roll_cooldown := 0.0
var _fire_cooldown := 0.0
var _shot_flash := 0.0
var _hit_flash := 0.0
var _impact := 0.0
var _collision_cooldown := 0.0
var _splashes: Array[Dictionary] = []
var _splash_slot := 0
var _splash_serial := 0
var _splash_accumulator := 0.0
var _splash_rate := 0.0
var _splash_size := 0.0
var _water_speed := 0.0
var _wing_parts: Array[Dictionary] = []
var _ship_parts: Array[Dictionary] = []
var _engines: Array[MoldHandle] = []
var _muzzles: Array[MoldHandle] = []
var _ship_shadow: MoldHandle
var _arch_data: Array[Dictionary] = []
var _obstacles: Array[Dictionary] = []
var _buoys: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _bolt_slot := 0
var _sea_marks: Array[Dictionary] = []
var _sea_timer := 0.0
var _surface_stream: MoldGpuPolylineRenderer
var _air_stream: MoldGpuPolylineRenderer
var _surface_cpu: Array[MoldHandle] = []
var _air_cpu: Array[MoldHandle] = []
var _surface_points := PackedFloat32Array()
var _air_points := PackedFloat32Array()
var _history_positions: Array[PackedVector3Array] = []
var _history_times := PackedFloat32Array()
var _history_water := PackedFloat32Array()
var _history_boost := PackedFloat32Array()
var _history_head := 0
var _history_timer := 0.0
var _reticle: Array[MoldUiHandle] = []
var _target_brackets: Array[MoldUiHandle] = []
var _horizon: Array[MoldUiHandle] = []
var _speed_line_layer: MoldUiLayer
var _speed_lines: Array[MoldUiHandle] = []
var _speed_line_visible := 0

var _target_focus: float = 0.0
var _hint_keys_alpha: float = 0.0
var _hint_boost_alpha: float = 0.0
var _hint_mouse_alpha: float = 0.0
var _hud_aim_buoy: int = -1
var _charge_left: MoldUiHandle
var _boost_glyph: MoldUiHandle
var _charge_right: MoldUiHandle
var _edge_arrow: MoldUiHandle
var _hint_keys: Array[MoldUiHandle] = []
var _hint_mouse: Array[MoldUiHandle] = []
var _hint_boost: Array[MoldUiHandle] = []
var _has_steered := false
var _has_boosted := false
var _has_fired := false
var _hint_stage_time := 0.0
var _aim_buoy := -1


func configure_world(settings: MoldWorldSettings) -> void:
	# OpenGL reserves 16 uniform slots per native transparent instance. Batch
	# matching foam/triangle geometry so peak spray plus CPU wakes stays below
	# its 4096-slot hardware limit without reducing the effect's density.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		settings.transparent_ordering_mode = MoldWorldSettings.TransparentOrderingMode.BATCHED


func build_scene() -> void:
	_bind_flight_inputs()
	_reflections = ReflectionPass.new(world, -.04, 2, .50)
	backdrop.set_color(Color("c2ebee"))
	backdrop.set_secondary_color(SKY)
	camera.fov = CRUISE_FOV
	camera.near = 0.12
	_build_sea()
	_build_landmarks()
	_build_ship()
	_build_buoys()
	_build_wakes()
	_build_splashes()
	_build_flight_hud()
	for i in BOLT_COUNT:
		var h := _reflection_shape(MoldShape.line_3d(Vector3.ZERO, Vector3.FORWARD, .13, .25, MoldShape.Detail.LOW), Vector3.ZERO, FOAM)
		h.set_visible(false)
		_reflections.set_visible(h, false)
		_bolts.append({"handle": h, "position": Vector3.ZERO, "velocity": Vector3.ZERO, "life": 0.0})
	var forward := Vector3.FORWARD
	camera.position = _ship_position - forward * 19.0 + Vector3.UP * 6.0
	camera.look_at(_ship_position + forward * 25.0 + Vector3.UP * 1.0)
	_update_ship(Basis.IDENTITY)
	_update_sea()
	_update_flight_hud(0.0)


func _bind_flight_inputs() -> void:
	var keys := {
		"flight_left": KEY_A, "flight_right": KEY_D,
		"flight_climb": KEY_W, "flight_dive": KEY_S,
		"flight_boost": KEY_SPACE, "flight_roll": KEY_SHIFT,
	}
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var key := InputEventKey.new()
			key.physical_keycode = keys[action]
			InputMap.action_add_event(action, key)
	if not InputMap.has_action("flight_fire"):
		InputMap.add_action("flight_fire")
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("flight_fire", mouse)


func _build_sea() -> void:
	bind_geometry("Sea", _reflections)
	for i in 168:
		var width := .10 + _hash(i * 13 + 2) * .22
		var length := 2.4 + _hash(i * 7 + 1) * 8.5
		var dimensions := Vector2(width, length) if i % 5 == 0 else Vector2(length, width)
		var h := add_shape(MoldShape.rectangle(dimensions, .6), Vector3.ZERO, Color(FOAM, .38), FLAT)
		_sea_marks.append({"handle": h, "width": width, "length": length, "seed": i})
	# Large distant cloud forms stay away from the main arch's opening.


func _reflection_shape(shape: MoldShape, position: Vector3, color: Color, rotation := Quaternion.IDENTITY) -> MoldHandle:
	var source := add_shape(shape, position, color, rotation)
	var style := MoldStyle.transparent(color) if color.a < .999 else MoldStyle.opaque(color)
	_reflections.register_shape(source, shape, style, position, rotation, Vector3.ONE)
	return source


func _reflection_gradient(shape: MoldShape, position: Vector3, negative: Color, positive: Color, rotation := Quaternion.IDENTITY) -> MoldHandle:
	var source := add_gradient(shape, position, negative, positive, rotation)
	_reflections.register_shape(source, shape, MoldStyle.dual_directional(negative, positive), position, rotation, Vector3.ONE)
	return source


func _build_landmarks() -> void:
	bind_geometry("Landmarks", _reflections)
	for path in authored_children("Landmarks"):
		if not "/Arch" in path: continue
		var center := authored_position(path+"/Frame")
		var radius := authored_shape(path+"/Frame").radius
		var rotation := authored_rotation(path+"/Frame")
		var upright := rotation * FLAT.inverse()
		var normal := upright * Vector3.BACK
		var yaw := atan2(normal.x,normal.z)
		_arch_data.append({"center":center,"radius":radius,"yaw":yaw,"rotation":rotation,"frame":authored_handle(path+"/Frame"),"pulse":authored_handle(path+"/Pulse"),"pulse_shape":MoldShape.new(),"time":-10.0,"cooldown":0.0})
		for i in 35:
			var a := float(i)/34.0*PI
			_obstacles.append({"kind":0,"center":center+upright*Vector3(cos(a)*radius,sin(a)*radius,0),"radius":3.05})
	for path in authored_obstacles("Landmarks"):
		_obstacles.append({"kind":1,"box":authored_bounds(path)})


func _craft_part(shape: MoldShape, offset: Vector3, color: Color, q := Quaternion.IDENTITY) -> MoldHandle:
	var h := _reflection_shape(shape, _ship_position + offset, color, q)
	_ship_parts.append({"handle": h, "offset": offset, "rotation": q})
	return h


func _build_ship() -> void:
	_craft_part(MoldShape.cuboid(Vector3(1.12, .58, 2.8), .13), Vector3(0, 0, .35), Color("ba3436"))
	_craft_part(MoldShape.pyramid(4, .88, 3.2), Vector3(0, .12, -.9), CORAL, FLAT)
	_craft_part(MoldShape.ellipsoid(Vector3(.71, .34, 1.24), MoldShape.Detail.LOW), Vector3(0, .55, -.18), INK)
	_craft_part(MoldShape.ellipsoid(Vector3(.51, .08, .76), MoldShape.Detail.LOW), Vector3(-.04, .72, -.32), Color("61dcdf"))
	_craft_part(MoldShape.cuboid(Vector3(.18, .035, 1.25), .15), Vector3(0, .46, -1.45), FOAM)
	for side in [-1.0, 1.0]:
		var contour := PackedVector3Array([
			Vector3(side * .36, 1.18, 0), Vector3(side * 1.28, .45, 0),
			Vector3(side * 4.12, -1.74, 0), Vector3(side * 4.35, -2.47, 0),
			Vector3(side * 1.46, -1.72, 0), Vector3(side * .43, -.54, 0),
		])
		var colors := PackedColorArray([CORAL_LIGHT, CORAL, CORAL, Color("f2493f"), Color("ba3436"), CORAL])
		var wing_polygon := MoldPolygon.new(contour, colors)
		var wing_style := MoldStyle.opaque(Color.WHITE)
		var wing := world.create_polygon(wing_polygon, wing_style)
		_reflections.register_polygon(wing, wing_polygon, wing_style)
		_wing_parts.append({"renderer": wing, "offset": Vector3(0, .1, 0), "rotation": FLAT})
		var underside_polygon := MoldPolygon.new(contour)
		var underside_style := MoldStyle.opaque(Color("852e3b"))
		var underside := world.create_polygon(underside_polygon, underside_style)
		_reflections.register_polygon(underside, underside_polygon, underside_style)
		_wing_parts.append({"renderer": underside, "offset": Vector3(0, -.1, 0), "rotation": FLAT})
		_craft_part(MoldShape.cuboid(Vector3(2.95, .15, .36), .03), Vector3(side * 2.79, -.04, 1.78), Color("c44139"), Quaternion(Vector3.UP, side * -.24))
		_craft_part(MoldShape.cuboid(Vector3(.48, .44, 1.9), .18), Vector3(side * 1.25, -.13, 1.05), Color("ba3436"))
		_craft_part(MoldShape.cylinder(.27, .12, 0, MoldShape.Detail.LOW), Vector3(side * 1.25, -.13, 2.05), INK, FLAT)
		var engine := _craft_part(MoldShape.ellipsoid(Vector3(.30, .30, 1.35), MoldShape.Detail.LOW), Vector3(side * 1.25, -.13, 2.49), ENGINE_GLOW)
		_engines.append(engine)
		_craft_part(MoldShape.cuboid(Vector3(.1, .04, .52)), Vector3(side * 3.75, .2, 1.9), FOAM)
		_craft_part(MoldShape.cuboid(Vector3(.16, .14, 1.0), .12), Vector3(side * .62, -.2, -.79), INK)
		var muzzle := _craft_part(MoldShape.sphere(.3, MoldShape.Detail.LOW), Vector3(side * .62, -.2, -1.48), FOAM)
		muzzle.set_visible(false)
		_reflections.set_visible(muzzle, false)
		_muzzles.append(muzzle)
	_ship_shadow = add_shadow(Vector3(_ship_position.x, .015, _ship_position.z), Vector2(8.0, 3.5), .16)


func _build_buoys() -> void:
	var places: Array[Vector3] = [Vector3(1.5, 3, -14), Vector3(-47, 4.2, -76), Vector3(88, 3.7, -25), Vector3(-118, 5, 81), Vector3(126, 4.4, 164), Vector3(12, 3.4, 208)]
	for i in places.size():
		var p := places[i]
		_reflection_gradient(MoldShape.cylinder(.13, p.y - .4, 0, MoldShape.Detail.LOW), Vector3(p.x, (p.y - .4) * .5, p.z), STONE, FOAM)
		_reflection_shape(MoldShape.cylinder(1.25, .6, .3, MoldShape.Detail.LOW), Vector3(p.x, .30, p.z), STONE)
		add_shape(MoldShape.disc_rim(2.5, .12), Vector3(p.x, .12, p.z), Color(FOAM, .7), FLAT)
		var core := _reflection_gradient(MoldShape.sphere(.9, MoldShape.Detail.LOW), p, CORAL, GOLD)
		var ring := _reflection_shape(MoldShape.torus(1.45, .17, 0, TAU, MoldShape.Detail.LOW), p, FOAM, FLAT)
		var petals: Array[MoldHandle] = []
		for j in 6:
			petals.append(_reflection_shape(MoldShape.cuboid(Vector3(.45, 1.02, .4), .3), p, STONE_LIGHT))
		_buoys.append({"position": p, "core": core, "ring": ring, "petals": petals, "health": 3, "flash": 0.0, "reset": 0.0, "open": 0.0, "seed": i})


func _build_wakes() -> void:
	_history_times.resize(WAKE_POINTS)
	_history_water.resize(WAKE_POINTS)
	_history_boost.resize(WAKE_POINTS)
	for side in 2:
		var history := PackedVector3Array()
		history.resize(WAKE_POINTS)
		for i in WAKE_POINTS:
			history[i] = _ship_position + Vector3((float(side) * 2 - 1) * 3.72, 0, (WAKE_POINTS - i) * .04)
		_history_positions.append(history)
	_surface_points.resize(WAKE_POINTS * 2 * 8)
	_air_points.resize(WAKE_POINTS * 2 * 8)
	var paths: Array[MoldGpuPolylineRange] = [MoldGpuPolylineRange.new(0, WAKE_POINTS), MoldGpuPolylineRange.new(WAKE_POINTS, WAKE_POINTS)]
	_fill_wake_points()
	if MoldGpuPolylineRenderer.is_supported():
		_surface_stream = world.create_gpu_polyline_renderer()
		_surface_stream.configure(MoldStyle.transparent(Color.WHITE))
		_surface_stream.miter_limit = 1.8
		_surface_stream.set_data(_surface_points, paths)
		_surface_stream.set_transform(Transform3D(Basis(FLAT), Vector3(0, .17, 0)))
		_air_stream = world.create_gpu_polyline_renderer()
		_air_stream.geometry = MoldPolyline.Geometry.BILLBOARD
		_air_stream.configure(MoldStyle.transparent(Color.WHITE))
		_air_stream.miter_limit = 1.8
		_air_stream.set_data(_air_points, paths)
	else:
		# A headless renderer cannot upload GPU streams. Fixed line handles keep
		# this fallback bounded; revising CPU polylines retains unique batches.
		for side in 2:
			for segment in WAKE_POINTS - 1:
				var surface := add_shape(MoldShape.cuboid(Vector3.ONE, 0, MoldShape.Detail.MINIMAL), Vector3.ZERO, Color(FOAM, .5))
				surface.set_visible(false)
				_surface_cpu.append(surface)
				var air := add_shape(MoldShape.cuboid(Vector3.ONE, 0, MoldShape.Detail.MINIMAL), Vector3.ZERO, Color(FOAM, .5))
				air.set_visible(false)
				_air_cpu.append(air)


func _build_splashes() -> void:
	# Every droplet reuses a Mold triangle. Only transforms and alpha change.
	var triangle := MoldShape.regular_polygon(3, .5)
	for i in SPLASH_COUNT:
		var h := add_shape(triangle, Vector3.ZERO, Color(FOAM, .9))
		h.set_visible(false)
		_splashes.append({"handle": h, "position": Vector3.ZERO, "velocity": Vector3.ZERO,
			"life": 0.0, "duration": 1.0, "size": 0.0, "spin": 0.0, "rotation": 0.0})


func _update_splashes(previous: Vector3, delta: float) -> void:
	var travel := _ship_position - previous
	_water_speed = Vector2(travel.x, travel.z).length() / maxf(delta, .0001)
	var speed_ratio := clampf(_water_speed / 32.0, 0.0, 2.5)
	var proximity := 1.0 - smoothstep(2.2, 4.8, _ship_position.y - _craft_clearance + 1.25)
	# Rate and launch size follow measured surface speed, including collisions.
	_splash_rate = 72.0 * speed_ratio * proximity
	_splash_size = .42 * speed_ratio
	_splash_accumulator += _splash_rate * delta
	var count := mini(floori(_splash_accumulator), SPLASH_COUNT)
	_splash_accumulator -= count
	if proximity <= 0.0: _splash_accumulator = 0.0
	var yaw := Basis(Vector3.UP, _heading)
	for i in count:
		var particle := _splashes[_splash_slot]
		_splash_slot = (_splash_slot + 1) % SPLASH_COUNT
		_splash_serial += 1
		var seed := _splash_serial * 11
		var side := -1.0 if _splash_serial % 2 == 0 else 1.0
		var origin := previous.lerp(_ship_position, (float(i) + .5) / maxf(1, count))
		origin += yaw * Vector3(side * (1.5 + _hash(seed) * 1.5), 0, 1.6)
		origin.y = .13
		particle.position = origin
		particle.velocity = yaw * Vector3(side * (2.3 + _hash(seed + 1) * 2.6) * speed_ratio,
			(2.5 + _hash(seed + 2) * 2.2) * sqrt(speed_ratio), -_water_speed * .14)
		particle.duration = .42 + _hash(seed + 3) * .28
		particle.life = particle.duration
		particle.size = _splash_size * (.7 + _hash(seed + 4) * .6)
		particle.rotation = _hash(seed + 5) * TAU
		particle.spin = (2.0 + _hash(seed + 6) * 5.0) * side
	var facing := camera.basis.get_rotation_quaternion()
	for particle in _splashes:
		if float(particle.life) <= 0: continue
		particle.life = float(particle.life) - delta
		particle.velocity = Vector3(particle.velocity) + Vector3.DOWN * (11.0 * delta)
		particle.position = Vector3(particle.position) + Vector3(particle.velocity) * delta
		var h: MoldHandle = particle.handle
		if float(particle.life) <= 0 or Vector3(particle.position).y < .06:
			particle.life = 0.0
			h.set_visible(false)
			continue
		var age := 1.0 - float(particle.life) / float(particle.duration)
		var scale_value := float(particle.size) * (1.0 - age * .35)
		particle.rotation = float(particle.rotation) + float(particle.spin) * delta
		h.set_transform(particle.position, facing * Quaternion(Vector3.BACK, particle.rotation), Vector3(scale_value * .8, scale_value * 1.6, scale_value))
		h.set_color(Color(FOAM.lerp(FOAM_EDGE, age * .35), .92 * (1.0 - smoothstep(.35, 1.0, age))))
		h.set_visible(true)


func _update_cpu_wakes() -> void:
	for side in 2:
		for segment in WAKE_POINTS - 1:
			var index := side * (WAKE_POINTS - 1) + segment
			var offset := (side * WAKE_POINTS + segment) * 8
			_update_cpu_segment(_surface_cpu[index], _surface_points, offset, false)
			_update_cpu_segment(_air_cpu[index], _air_points, offset, true)


func _update_cpu_segment(handle: MoldHandle, points: PackedFloat32Array, offset: int, spatial: bool) -> void:
	var a := Vector3(points[offset], points[offset + 1], points[offset + 2])
	var b := Vector3(points[offset + 8], points[offset + 9], points[offset + 10])
	var alpha := (points[offset + 7] + points[offset + 15]) * .5
	var visible := alpha > .001 and a.distance_squared_to(b) > .000001
	handle.set_visible(visible)
	if not visible: return
	var width := maxf(.0001, (points[offset + 3] + points[offset + 11]) * .5)
	if not spatial:
		a = Vector3(a.x, .17, -a.y)
		b = Vector3(b.x, .17, -b.y)
	var direction := b - a
	handle.set_transform((a + b) * .5, Quaternion(Vector3.BACK, direction.normalized()), Vector3(width, width if spatial else .015, direction.length()))
	handle.set_color(Color(points[offset + 4], points[offset + 5], points[offset + 6], alpha))


func _update_speed_lines() -> void:
	_speed_line_visible = 0
	var half_size := get_viewport().get_visible_rect().size * .5
	var ui_scale := minf(half_size.x / 640.0, half_size.y / 360.0)
	for i in _speed_lines.size():
		var h := _speed_lines[i]
		var visible := _boost_blend > .015 and not reduced_motion
		h.set_visible(visible)
		if not visible: continue
		_speed_line_visible += 1
		var angle := TAU * (float(i) + .37) / 28.0
		var direction := Vector2(cos(angle), sin(angle))
		var edge := minf(half_size.x / maxf(absf(direction.x), .001), half_size.y / maxf(absf(direction.y), .001))
		var phase := fposmod(elapsed * (1.7 + float(i % 3) * .13) + float(i) * .618, 1.0)
		var visible_tip := (35 + 85 * (1 - phase)) * _boost_blend * ui_scale
		var full_length := maxf(visible_tip * 3, 180 * ui_scale)
		var position := half_size + direction * (edge - visible_tip)
		h.set_transform(position, angle, Vector2(full_length / 100.0, (1.0 + float(i % 3) * .35) * ui_scale))
		h.set_color(Color(FOAM.lerp(ENGINE_GLOW, .12), (.3 + sin(phase * PI) * .65) * _boost_blend))


func _build_flight_hud() -> void:
	# Native Control overlay uses viewport pixels, independent of the letterboxed HUD.
	var canvas := CanvasLayer.new()
	canvas.layer = 9
	add_child(canvas)
	_speed_line_layer = MoldUiLayer.new()
	_speed_line_layer.name = "BoostSpeedLines"
	canvas.add_child(_speed_line_layer)
	_speed_line_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The zero-width tip anchors the Control inside the viewport to avoid offscreen culling.
	var streak_path := MoldPolyline.new([
		MoldPolylinePoint.new(Vector3(0, 0, 0), Color.WHITE, 0.0),
		MoldPolylinePoint.new(Vector3(100, 0, 0), Color.WHITE, 1.0)], 6.0)
	for i in 28:
		var streak := _speed_line_layer.create_polyline(streak_path, MoldStyle.transparent(FOAM), 0)
		streak.set_visible(false)
		_speed_lines.append(streak)
	for i in range(0, 4):
		_reticle.append(ui_shape(MoldShape.rectangle(Vector2((7 if i < 2 else 4), 1.4)), Vector2.ZERO, Color(FOAM, .8), 10))
		var h = ui_shape(MoldShape.disc_rim(18, 1.4, i * PI / 2 + .18, .35), Vector2.ZERO, GOLD, 11)
		h.set_visible(false)
		_target_brackets.append(h)
	for side in [-1, 1]:
		_horizon.append(ui_shape(MoldShape.rectangle(Vector2(16, 1)), Vector2(640 + side * 48, 348), Color(FOAM, .3), 8))
	for side in [-1, 1]:
		ui_shape(MoldShape.rectangle(Vector2(62, 4)), Vector2(640 + side * 39, 666), Color(INK, .32), 8)
	_charge_left = ui_shape(MoldShape.rectangle(Vector2(60, 2)), Vector2(601, 666), FOAM, 9)
	_charge_right = ui_shape(MoldShape.rectangle(Vector2(60, 2)), Vector2(679, 666), FOAM, 9)
	_boost_glyph = ui_shape(MoldShape.regular_polygon(3, 3.5), Vector2(640, 665), Color(FOAM, .8), 10)
	_edge_arrow = ui_shape(MoldShape.disc_rim(30, 2, -.45, .9), Vector2(640, 262), CORAL, 12)
	_edge_arrow.set_visible(false)
	var key_places = [Vector2(94, 658), Vector2(94, 636), Vector2(72, 658), Vector2(116, 658)]
	for p in key_places:
		_hint_keys.append(ui_shape(MoldShape.rectangle_rim(Vector2(18, 18), 1), p, FOAM, 9))
	_hint_keys.append(ui_shape(MoldShape.regular_polygon(3, 3), Vector2(72, 658), FOAM, 10))
	_hint_keys[-1].set_rotation(-PI / 2)
	_hint_keys.append(ui_shape(MoldShape.regular_polygon(3, 3), Vector2(116, 658), FOAM, 10))
	_hint_keys[-1].set_rotation(PI / 2)
	_hint_boost.append(ui_shape(MoldShape.rectangle_rim(Vector2(48, 15), 1), Vector2(94, 658), FOAM, 9))
	for j in range(0, 2):
		_hint_boost.append(ui_shape(MoldShape.regular_polygon(3, 3), Vector2(90 + j * 8, 640), ENGINE_GLOW, 10))
	_hint_mouse.append(ui_shape(MoldShape.rectangle_rim(Vector2(20, 30), 1, .6), Vector2(94, 651), FOAM, 9))
	_hint_mouse.append(ui_shape(MoldShape.rectangle(Vector2(6, 9)), Vector2(90, 643), FOAM, 10))


func scene_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_A, KEY_D] and Input.is_action_pressed("flight_roll"):
			_start_roll(1.0 if event.physical_keycode == KEY_A else -1.0)
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER: _start_roll(1.0)
		if event.button_index == JOY_BUTTON_RIGHT_SHOULDER: _start_roll(-1.0)


func _start_roll(direction: float) -> void:
	if _roll_cooldown > 0.0: return
	_roll_time = .72
	_roll_cooldown = 1.2
	_roll_direction = direction


func update_scene(delta: float) -> void:
	var steer := Input.get_axis("flight_right", "flight_left")
	var climb := Input.get_axis("flight_dive", "flight_climb")
	var boosting := Input.is_action_pressed("flight_boost")
	var shooting := Input.is_action_pressed("flight_fire")
	var pointer := hud_point(get_viewport().get_mouse_position())
	if pointer.x > 985 and pointer.y < 76: shooting = false
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var pad := pads[0]
		var sx := -Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
		var sy := -Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)
		if absf(sx) > .12: steer = sx
		if absf(sy) > .12: climb = sy
		boosting = boosting or Input.is_joy_button_pressed(pad, JOY_BUTTON_A)
		shooting = shooting or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > .2
	if demo_mode:
		steer = .035 * sin(elapsed * 1.4) if elapsed < 4.8 else .39 + .22 * sin(elapsed * .25)
		climb = sin(elapsed * .43) * .04
		boosting = fmod(elapsed, 16.0) > 9.0 and fmod(elapsed, 16.0) < 11.5
		shooting = _aim_buoy >= 0
		if fmod(elapsed, 23.0) > 14.0 and fmod(elapsed, 23.0) < 14.05: _start_roll(-1.0)
	if absf(steer) > .12 or absf(climb) > .12: _has_steered = true
	if boosting: _has_boosted = true
	if shooting: _has_fired = true
	_fire_cooldown = maxf(0, _fire_cooldown - delta)
	_roll_cooldown = maxf(0, _roll_cooldown - delta)
	_roll_time = maxf(0, _roll_time - delta)
	_collision_cooldown = maxf(0, _collision_cooldown - delta)
	_shot_flash = maxf(0, _shot_flash - delta * 14)
	_hit_flash = maxf(0, _hit_flash - delta * 4)
	_impact = maxf(0, _impact - delta * 3)
	_update_boost(boosting, delta)
	var distance := Vector2(_ship_position.x, _ship_position.z).length()
	if distance > 265:
		var toward := atan2(_ship_position.x, _ship_position.z)
		var correction := clampf(angle_difference(_heading, toward) * 1.4, -1.0, 1.0)
		steer = lerpf(steer, correction, smoothstep(265, 360, distance) * .93)
	_heading += steer * (1.05 - _boost_blend * .2) * delta
	var pitch_target := climb * .30
	if _ship_position.y < 2.0: pitch_target = maxf(pitch_target, (2.0 - _ship_position.y) * .35)
	if _ship_position.y > 13.0: pitch_target = minf(pitch_target, (13.0 - _ship_position.y) * .1)
	_pitch = lerpf(_pitch, pitch_target, 1 - exp(-4.5 * delta))
	_bank = lerpf(_bank, steer * .64, 1 - exp(-5.5 * delta))
	_speed = lerpf(_speed, 66.0 if _boost_active else 32.0, 1 - exp(-2.7 * delta))
	var flying_basis := Basis(Vector3.UP, _heading) * Basis(Vector3.RIGHT, _pitch)
	var forward := -flying_basis.z
	var previous := _ship_position
	var wanted := _ship_position + forward * _speed * delta
	wanted.y = clampf(wanted.y, 1.25, 16.0)
	var collision := _sweep_obstacles(previous, wanted, 1.05)
	if collision.t < 1.0:
		var normal: Vector3 = collision.normal
		wanted = previous.lerp(wanted, maxf(0, collision.t - .035)) + normal * .5
		var deflect := (forward + normal * .85).normalized()
		_heading = atan2(-deflect.x, -deflect.z)
		_pitch = clampf(asin(deflect.y), -.15, .3)
		_speed *= .84
		if _collision_cooldown <= 0:
			burst(wanted, normal, GOLD, .75)
			_impact = .75
			_collision_cooldown = .6
	_ship_position = wanted
	var roll := 0.0
	if _roll_time > 0:
		var t := 1.0 - _roll_time / .72
		roll = _roll_direction * TAU * (t * t * (3 - 2 * t))
	var body_basis := flying_basis * Basis(Vector3.BACK, _bank + roll)
	# Keep the complete craft above the water, including bank, roll and boosted exhaust.
	_craft_clearance = absf(body_basis.x.y) * 4.5 + absf(body_basis.y.y) * 1.1 + absf(body_basis.z.y) * 5.5 + .08
	_ship_position.y = maxf(_ship_position.y, _craft_clearance)
	_update_ship(body_basis)
	_update_arches(previous, delta)
	_update_buoys(delta)
	_update_targeting(forward)
	if shooting and _fire_cooldown <= 0: _fire(forward, flying_basis)
	_update_bolts(delta)
	_update_wakes(body_basis, delta)
	_update_splashes(previous, delta)
	_sea_timer -= delta
	if _sea_timer <= 0:
		_update_sea()
		_sea_timer = .09
	_update_flight_camera(forward, delta)
	_update_flight_hud(delta)


func _update_boost(held: bool, delta: float) -> void:
	var was_active := _boost_active
	if _boost_locked and _boost_charge > .32 and not held: _boost_locked = false
	_boost_active = held and not _boost_locked and _boost_charge > .025
	if _boost_active:
		_boost_charge = maxf(0, _boost_charge - delta * .255)
		if _boost_charge <= .025: _boost_locked = true
	else:
		_boost_charge = minf(1, _boost_charge + delta * .14)
	_boost_blend = lerpf(_boost_blend, 1.0 if _boost_active else 0.0, 1 - exp(-delta * 6))
	if _boost_active and not was_active:
		ring_fx(_ship_position - Vector3.UP, ENGINE_GLOW, 1.8)


func _update_ship(body: Basis) -> void:
	var q := body.get_rotation_quaternion()
	for part in _ship_parts:
		var h: MoldHandle = part.handle
		var position: Vector3 = _ship_position + body * part.offset
		var rotation: Quaternion = q * part.rotation
		var scale := Vector3.ONE
		if _engines.has(h): scale = Vector3(1 + _boost_blend * .28, 1 + _boost_blend * .28, 1 + _boost_blend * 2.4 + sin(elapsed * 41) * .1)
		elif _muzzles.has(h): scale = Vector3.ONE * (.6 + _shot_flash * .6)
		h.set_transform(position, rotation, scale)
		_reflections.pose(h, position, rotation, scale)
	for part in _wing_parts:
		var renderer: MoldPolygonRenderer = part.renderer
		var transform := Transform3D(body * Basis(part.rotation), _ship_position + body * part.offset)
		renderer.set_transform(transform)
		_reflections.pose_polygon(renderer, transform)
	for engine in _engines:
		var color := ENGINE_GLOW.lerp(FOAM, .45 + _boost_blend * .5)
		engine.set_color(color)
		_reflections.set_color(engine, color)
	for muzzle in _muzzles:
		muzzle.set_visible(_shot_flash > .42)
		_reflections.set_visible(muzzle, _shot_flash > .42)
	_ship_shadow.set_position(Vector3(_ship_position.x, .027, _ship_position.z))
	_ship_shadow.set_rotation(Quaternion(Vector3.UP, _heading) * FLAT)
	_ship_shadow.set_scale(Vector3.ONE * (1 + _ship_position.y * .04))
	_ship_shadow.set_color(Color(INK, maxf(.025, .17 - _ship_position.y * .01)))


func _update_sea() -> void:
	var cell_x := floori(_ship_position.x / 19.0)
	var cell_z := floori(_ship_position.z / 19.0)
	for i in _sea_marks.size():
		var gx := cell_x + i % 14 - 7
		var gz := cell_z + i / 14 - 6
		var seed := gx * 137 + gz * 71
		var p := Vector3(gx * 19.0 + _hash(seed + 17) * 17.0, .06 + sin(elapsed * .8 + seed) * .012, gz * 19.0 + _hash(seed + 29) * 17.0)
		var dist := Vector2(p.x - _ship_position.x, p.z - _ship_position.z).length()
		var mark: MoldHandle = _sea_marks[i].handle
		mark.set_position(p)
		mark.set_rotation(Quaternion(Vector3.UP, .12 + sin(seed) * .14) * FLAT)
		mark.set_color(Color(FOAM, maxf(0, .44 * (1 - smoothstep(65, 150, dist)))))


func _update_arches(previous: Vector3, delta: float) -> void:
	for arch in _arch_data:
		arch.cooldown = maxf(0, float(arch.cooldown) - delta)
		var inverse := Basis(Quaternion(Vector3.UP, arch.yaw)).inverse()
		var p: Vector3 = inverse * (previous - arch.center)
		var q: Vector3 = inverse * (_ship_position - arch.center)
		if p.z * q.z < 0 and Vector2(q.x, q.y).length() < float(arch.radius) - 4.5 and q.y > .5 and float(arch.cooldown) <= 0:
			arch.time = elapsed
			arch.cooldown = 4.0
			_hit_flash = .8
		var phase := elapsed - float(arch.time)
		var pulse: MoldHandle = arch.pulse
		pulse.set_visible(phase < .9)
		_reflections.set_visible(pulse, phase < .9)
		if phase < .9:
			var shape := MoldShape.torus(arch.radius, .42, minf(PI - .22, phase / .9 * PI), .22, MoldShape.Detail.HIGH, arch.pulse_shape)
			var color := FOAM.lerp(GOLD, phase)
			pulse.set_shape(shape)
			pulse.set_color(color)
			_reflections.set_shape(pulse, shape)
			_reflections.set_color(pulse, color)


func _update_buoys(delta: float) -> void:
	for buoy in _buoys:
		buoy.flash = maxf(0, float(buoy.flash) - delta * 5.0)
		buoy.reset = maxf(0, float(buoy.reset) - delta)
		if float(buoy.reset) <= 0 and int(buoy.health) <= 0: buoy.health = 3
		buoy.open = lerpf(float(buoy.open), 1.0 if int(buoy.health) <= 0 else 0.0, 1 - exp(-delta * 5.0))
		var p: Vector3 = buoy.position
		p.y += sin(elapsed * 1.7 + float(buoy.seed)) * .18
		var core: MoldHandle = buoy.core
		core.set_position(p)
		core.set_color(CORAL.lerp(FOAM, buoy.flash))
		var core_scale := Vector3.ONE * (1 - float(buoy.open) * .83 + float(buoy.flash) * .16)
		core.set_scale(core_scale)
		_reflections.pose(core, p, Quaternion.IDENTITY, core_scale)
		_reflections.set_color(core, CORAL.lerp(FOAM, buoy.flash))
		var facing := atan2(_ship_position.x - p.x, _ship_position.z - p.z)
		var basis := Basis(Vector3.UP, facing)
		var ring: MoldHandle = buoy.ring
		ring.set_position(p)
		ring.set_rotation(basis.get_rotation_quaternion() * FLAT)
		ring.set_scale(Vector3.ONE * (1 + float(buoy.open) * .45))
		ring.set_color(FOAM.lerp(GOLD, buoy.open))
		_reflections.pose(ring, p, basis.get_rotation_quaternion() * FLAT, Vector3.ONE * (1 + float(buoy.open) * .45))
		_reflections.set_color(ring, FOAM.lerp(GOLD, buoy.open))
		for j in 6:
			var a := j * TAU / 6 + elapsed * .13
			var radial := Vector3(sin(a), cos(a) * (1.0 - float(buoy.open) * .55), 0)
			var petal: MoldHandle = buoy.petals[j]
			var position := p + basis * radial * (1.8 + float(buoy.open) * 1.6)
			var rotation := (basis * Basis(Vector3.BACK, -a) * Basis(Vector3.RIGHT, float(buoy.open) * 1.2)).get_rotation_quaternion()
			petal.set_position(position)
			petal.set_rotation(rotation)
			petal.set_color(STONE_LIGHT.lerp(FOAM, buoy.flash))
			_reflections.pose(petal, position, rotation, Vector3.ONE)
			_reflections.set_color(petal, STONE_LIGHT.lerp(FOAM, buoy.flash))


func _update_targeting(forward: Vector3) -> void:
	_aim_buoy = -1
	var closest := 190.0
	for i in _buoys.size():
		var buoy := _buoys[i]
		if int(buoy.health) <= 0: continue
		var to: Vector3 = buoy.position - _ship_position
		var along := to.dot(forward)
		var perpendicular := (to - forward * along).length()
		if along > 4 and along < closest and perpendicular < 2.9:
			_aim_buoy = i
			closest = along


func _fire(forward: Vector3, body: Basis) -> void:
	_fire_cooldown = .19
	_shot_flash = 1.0
	var direction := forward
	# Small aim assistance only applies to a visibly bracketed, near-axis buoy.
	if _aim_buoy >= 0:
		direction = (Vector3(_buoys[_aim_buoy].position) - _ship_position).normalized()
	for side in [-1.0, 1.0]:
		var bolt := _bolts[_bolt_slot]
		_bolt_slot = (_bolt_slot + 1) % BOLT_COUNT
		bolt.position = _ship_position + body * Vector3(side * .62, -.18, -1.6)
		bolt.velocity = direction * 150.0
		bolt.life = 1.6
		var h: MoldHandle = bolt.handle
		h.set_line_positions(bolt.position, bolt.position)
		h.set_color(FOAM)
		h.set_visible(true)
		_reflections.set_line_positions(h, bolt.position, bolt.position)
		_reflections.set_color(h, FOAM)
		_reflections.set_visible(h, true)


func _update_bolts(delta: float) -> void:
	for bolt in _bolts:
		if float(bolt.life) <= 0: continue
		bolt.life = float(bolt.life) - delta
		var start: Vector3 = bolt.position
		var end: Vector3 = start + Vector3(bolt.velocity) * delta
		var hit := false
		var best := 1.0
		var hit_buoy := -1
		for i in _buoys.size():
			if int(_buoys[i].health) <= 0: continue
			var t := _segment_sphere(start, end, _buoys[i].position, 1.75)
			if t < best:
				best = t
				hit_buoy = i
		var structure := _sweep_obstacles(start, end, .08)
		if float(structure.t) < best:
			best = structure.t
			hit_buoy = -1
		if best < 1:
			hit = true
			var point := start.lerp(end, best)
			burst(point, -Vector3(bolt.velocity).normalized(), FOAM, .35)
			if hit_buoy >= 0: _hit_buoy(hit_buoy, point)
		elif minf(start.y, end.y) < .2:
			hit = true
			ring_fx(Vector3(end.x, .22, end.z), FOAM, .65)
		var h: MoldHandle = bolt.handle
		if hit or float(bolt.life) <= 0:
			bolt.life = 0.0
			h.set_visible(false)
			_reflections.set_visible(h, false)
		else:
			bolt.position = end
			var tail := end - Vector3(bolt.velocity).normalized() * 4.1
			if tail.y < .2: tail = end.lerp(tail, (end.y - .2) / (end.y - tail.y))
			h.set_line_positions(end, tail)
			_reflections.set_line_positions(h, end, tail)


func _hit_buoy(index: int, point: Vector3) -> void:
	var buoy := _buoys[index]
	buoy.health = int(buoy.health) - 1
	buoy.flash = 1.0
	_hit_flash = 1.0
	if int(buoy.health) <= 0:
		buoy.reset = 3.2
		burst(point, Vector3.UP, GOLD, 1.5)
		ring_fx(Vector3(point.x, .22, point.z), FOAM, 2.7)


func _update_wakes(body: Basis, delta: float) -> void:
	_history_timer += delta
	if _history_timer < 1.0 / 30.0: return
	_history_timer = fmod(_history_timer, 1.0 / 30.0)
	_history_head = (_history_head + 1) % WAKE_POINTS
	for side in 2:
		_history_positions[side][_history_head] = _ship_position + body * Vector3((float(side) * 2 - 1) * 3.72, -.1, 1.8)
	_history_times[_history_head] = elapsed
	_history_water[_history_head] = 1 - smoothstep(2.6, 5.5, _ship_position.y)
	_history_boost[_history_head] = _boost_blend
	_fill_wake_points()
	if _surface_stream:
		_surface_stream.update_points(_surface_points)
		_air_stream.update_points(_air_points)
	else:
		_update_cpu_wakes()


func _fill_wake_points() -> void:
	for side in 2:
		for j in WAKE_POINTS:
			var index := (_history_head + 1 + j) % WAKE_POINTS
			var p := _history_positions[side][index]
			var age := maxf(0, elapsed - _history_times[index])
			var fade := pow(maxf(0, 1 - age / 2.35), 1.2)
			var active := 1.0 if _history_times[index] > 0 else 0.0
			var water := _history_water[index]
			var color := FOAM.lerp(FOAM_EDGE, .25)
			var air_color := FOAM.lerp(ENGINE_GLOW, .18 + _history_boost[index] * .55)
			var o := (side * WAKE_POINTS + j) * 8
			_surface_points[o] = p.x
			_surface_points[o + 1] = -p.z
			_surface_points[o + 2] = 0
			_surface_points[o + 3] = (.13 + age * .75) * maxf(.02, fade)
			_surface_points[o + 4] = color.r
			_surface_points[o + 5] = color.g
			_surface_points[o + 6] = color.b
			_surface_points[o + 7] = fade * water * .77 * active
			_air_points[o] = p.x
			_air_points[o + 1] = p.y
			_air_points[o + 2] = p.z
			_air_points[o + 3] = (.055 + _history_boost[index] * .12) * maxf(.03, fade)
			_air_points[o + 4] = air_color.r
			_air_points[o + 5] = air_color.g
			_air_points[o + 6] = air_color.b
			_air_points[o + 7] = fade * (.19 + .56 * (1 - water) + .25 * _history_boost[index]) * active


func _update_flight_camera(forward: Vector3, delta: float) -> void:
	var boom := _ship_position - forward * (19.0 + _boost_blend * 2.0) + Vector3.UP * 5.8
	var obstruction := _sweep_obstacles(_ship_position + Vector3.UP, boom, .45)
	if float(obstruction.t) < 1:
		boom = (_ship_position + Vector3.UP).lerp(boom, maxf(.08, float(obstruction.t) - .025))
	boom.y = maxf(boom.y, 2.0)
	camera.position = camera.position.lerp(boom, 1 - exp(-delta * 5.5))
	# Also sweep the smoothed boom: easing cannot leave the camera inside an arch.
	var smooth_obstruction := _sweep_obstacles(_ship_position + Vector3.UP, camera.position, .4)
	if float(smooth_obstruction.t) < 1:
		camera.position = (_ship_position + Vector3.UP).lerp(camera.position, maxf(.08, float(smooth_obstruction.t) - .025))
	var target := _ship_position + forward * 26.0 + Vector3.UP * .5
	camera.look_at(target, Vector3.UP)
	if not reduced_motion:
		camera.rotate_object_local(Vector3.BACK, _bank * .075 + sin(elapsed * 45) * _impact * .007)
		camera.rotate_object_local(Vector3.RIGHT, sin(elapsed * 39) * _impact * .006)
	var target_fov := CRUISE_FOV if reduced_motion else lerpf(CRUISE_FOV, BOOST_FOV, _boost_blend)
	camera.fov = lerpf(camera.fov, target_fov, 1 - exp(-delta * 6))


func _update_flight_hud(dt = 1.0 / 60):
	var body = Basis(Vector3.UP, _heading) * Basis(Vector3.RIGHT, _pitch)
	var aim = hud_point(camera.unproject_position(_ship_position - body.z * 95))
	var spread: float = 1 + ((0 if reduced_motion else _shot_flash * .3 - _hit_flash * .2))
	for i in range(0, 4):
		var offset = (Vector2((-12 if i == 0 else 12), 0) if i < 2 else Vector2(0, (-8 if i == 2 else 8)))
		_reticle[i].set_position(aim + offset * spread)
		_reticle[i].set_rotation((0 if i < 2 else PI / 2))
		_reticle[i].set_color(Color(FOAM.lerp(GOLD, _hit_flash), .65 + _shot_flash * .35))
	if _hud_aim_buoy != _aim_buoy:
		_hud_aim_buoy = _aim_buoy
		_target_focus = 0
	_target_focus = lerpf(_target_focus, (1 if _aim_buoy >= 0 else 0), 1 - exp(-dt * 16))
	for h in _target_brackets:
		h.set_visible(_aim_buoy >= 0)
	if _aim_buoy >= 0:
		var pos = hud_point(camera.unproject_position(_buoys[_aim_buoy].position))
		for h in _target_brackets:
			h.set_position(pos)
			h.set_scale(Vector2.ONE * ((1 if reduced_motion else 1.45 - _target_focus * .45)))
			h.set_color(Color(GOLD, .3 + _target_focus * .6))
	_update_speed_lines()
	var charge_color = (CORAL if _boost_locked else (ENGINE_GLOW if _boost_active else FOAM))
	var charge: float = clampf(_boost_charge, 0, 1)
	var lift: float = (0 if reduced_motion else _boost_blend * 3)
	_charge_left.set_transform(Vector2(640 - 9 - charge * 30, 666 - lift), 0, Vector2(maxf(.001, charge), 1 + _boost_blend * .5))
	_charge_right.set_transform(Vector2(640 + 9 + charge * 30, 666 - lift), 0, Vector2(maxf(.001, charge), 1 + _boost_blend * .5))
	_charge_left.set_color(Color(charge_color, .65 + _boost_blend * .35))
	_charge_right.set_color(Color(charge_color, .65 + _boost_blend * .35))
	_boost_glyph.set_position(Vector2(640, 665 - lift * 2))
	_boost_glyph.set_scale(Vector2.ONE * (1 + ((0 if reduced_motion else _boost_blend * .3))))
	_boost_glyph.set_color(Color(charge_color, (.4 + .3 * (.5 + .5 * sin(elapsed * 7)) if _boost_locked and not reduced_motion else .8)))
	var distance: float = Vector2(_ship_position.x, _ship_position.z).length()
	_edge_arrow.set_visible(distance > 240)
	if distance > 240:
		_edge_arrow.set_rotation(angle_difference(_heading, atan2(_ship_position.x, _ship_position.z)))
		_edge_arrow.set_color(Color(CORAL, smoothstep(240, 285, distance)))
	for i in range(0, _horizon.size()):
		var bank: float = (0 if reduced_motion else -_bank * .075)
		_horizon[i].set_position(aim + Vector2((-48 if i == 0 else 48), 6).rotated(bank))
		_horizon[i].set_rotation(bank)
		_horizon[i].set_color(Color(FOAM, .28 - _boost_blend * .12))
	var show_keys: bool = not _has_steered and elapsed < 25 and not demo_mode
	var show_boost: bool = _has_steered and not _has_boosted and elapsed < 35 and not demo_mode
	var show_mouse: bool = _has_steered and _has_boosted and not _has_fired and elapsed < 45 and not demo_mode
	var smooth: float = 1 - exp(-dt * 10)
	_hint_keys_alpha = lerpf(_hint_keys_alpha, (.65 if show_keys else 0), smooth)
	_hint_boost_alpha = lerpf(_hint_boost_alpha, (.65 if show_boost else 0), smooth)
	_hint_mouse_alpha = lerpf(_hint_mouse_alpha, (.65 if show_mouse else 0), smooth)
	for h in _hint_keys:
		h.set_visible(_hint_keys_alpha > .005)
		h.control.modulate = Color(Color.WHITE, _hint_keys_alpha)
	for h in _hint_boost:
		h.set_visible(_hint_boost_alpha > .005)
		h.control.modulate = Color(Color.WHITE, _hint_boost_alpha)
	for h in _hint_mouse:
		h.set_visible(_hint_mouse_alpha > .005)
		h.control.modulate = Color(Color.WHITE, _hint_mouse_alpha)
	var breathe: float = (0 if reduced_motion else sin(elapsed * 3) * .07)
	_hint_keys[2].set_scale(Vector2.ONE * (1 + breathe))
	_hint_keys[3].set_scale(Vector2.ONE * (1 - breathe))
	_hint_boost[0].set_scale(Vector2.ONE * (1 + breathe * .5))
	_hint_mouse[1].set_color(Color(FOAM, .6 + breathe * 3))

func _sweep_obstacles(start: Vector3, end: Vector3, padding: float) -> Dictionary:
	var best := 1.0
	var normal := Vector3.UP
	for obstacle in _obstacles:
		if int(obstacle.kind) == 0:
			var t := _segment_sphere(start, end, obstacle.center, float(obstacle.radius) + padding)
			if t < best:
				best = t
				normal = (start.lerp(end, t) - Vector3(obstacle.center)).normalized()
		else:
			var box: AABB = obstacle.box
			box = box.grow(padding)
			var result := _segment_box(start, end, box)
			if float(result.t) < best:
				best = result.t
				normal = result.normal
	return {"t": best, "normal": normal}


func _segment_sphere(start: Vector3, end: Vector3, center: Vector3, radius: float) -> float:
	var offset := start - center
	var direction := end - start
	var c := offset.dot(offset) - radius * radius
	if c < 0: return 0.0
	var a := direction.dot(direction)
	if a < .000001: return 1.0
	var b := offset.dot(direction)
	var discriminant := b * b - a * c
	if discriminant < 0: return 1.0
	var t := (-b - sqrt(discriminant)) / a
	return t if t >= 0 and t < 1 else 1.0


func _segment_box(start: Vector3, end: Vector3, box: AABB) -> Dictionary:
	var direction := end - start
	var low := 0.0
	var high := 1.0
	var normal := Vector3.UP
	for axis in 3:
		if absf(direction[axis]) < .000001:
			if start[axis] < box.position[axis] or start[axis] > box.end[axis]: return {"t": 1.0, "normal": normal}
		else:
			var near := (box.position[axis] - start[axis]) / direction[axis]
			var far := (box.end[axis] - start[axis]) / direction[axis]
			var sign_value := -1.0
			if near > far:
				var temp := near
				near = far
				far = temp
				sign_value = 1.0
			if near > low:
				low = near
				normal = Vector3.ZERO
				normal[axis] = sign_value
			high = minf(high, far)
			if low > high: return {"t": 1.0, "normal": normal}
	return {"t": low, "normal": normal}


func _hash(value: int) -> float:
	return fposmod(sin(float(value) * 127.1 + 311.7) * 43758.5453, 1.0)


## Read-only state used by the cross-port playable input regression probe.
func flight_diagnostics() -> Dictionary:
	var stats := world.statistics
	return {
		"batches": stats.batch_count, "cached_meshes": stats.cached_mesh_count,
		"retained_batches": world._world._render_batches.size(), "shape_snapshots": world._world._shape_snapshots.size(),
		"craft_clearance": _craft_clearance, "position": _ship_position, "heading": _heading, "pitch": _pitch,
		"speed_line_count": _speed_lines.size(), "speed_line_visible": _speed_line_visible, "speed_line_blend": _boost_blend,
		"speed": _speed, "boost_charge": _boost_charge, "roll_time": _roll_time,
		"buoy_health": int(_buoys[0].health), "buoy_reset": float(_buoys[0].reset),
		"bolt_count": _bolts.size(), "sea_count": _sea_marks.size(), "wake_count": _history_times.size(),
		"splash_count": _splashes.size(), "splash_emitted": _splash_serial,
		"splash_rate": _splash_rate, "splash_size": _splash_size, "water_speed": _water_speed,
		"splash_active": _splashes.filter(func(p: Dictionary) -> bool: return float(p.life) > 0).size(),
		"fallback_segments": _surface_cpu.size() + _air_cpu.size(),
		"paused": paused, "reduced_motion": reduced_motion, "camera_fov": camera.fov,
		"arch_contact": float(_sweep_obstacles(Vector3(40, 2, -130), Vector3(65, 2, -130), 1.05).t),
		"arch_opening": float(_sweep_obstacles(Vector3(0, 3, -150), Vector3(0, 3, -110), 1.05).t),
	}


func get_reflection_state() -> Dictionary:
	return _reflections.get_state()


func set_reflection_enabled(enabled: bool) -> void:
	_reflections.set_enabled(enabled)


func set_reflection_reader_reference(reference: int) -> void:
	_reflections.set_reader_reference(reference)
