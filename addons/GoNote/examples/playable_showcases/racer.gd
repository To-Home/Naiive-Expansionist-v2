extends "res://examples/playable_showcases/shared/showcase_scene.gd"
const ReflectionPass = preload("res://examples/playable_showcases/shared/planar_reflections.gd")
var _reflections
func get_reflection_state() -> Dictionary: return _reflections.get_state()
func set_reflection_enabled(value: bool) -> void: _reflections.set_enabled(value)
func set_reflection_reader_reference(value: int) -> void: _reflections.set_reader_reference(value)

## Ion Causeway: silent, text-free, all-Mold hover racing.
## Native GDScript port of the C# sample; distances are meters and speeds meters/second.
const RacerTrack = preload("res://examples/playable_showcases/racer/track_sampler.gd")
const RacerVehicle = preload("res://examples/playable_showcases/racer/hover_vehicle.gd")
const RacerPilot = preload("res://examples/playable_showcases/racer/racer_pilot.gd")
const RacerEvent = RacerVehicle.Event

static func racer_input(throttle, brake, steer, boost, phase):
	return {"throttle":throttle,"brake":brake,"steer":steer,"boost":boost,"phase":phase}

static func _init_object(object, properties: Dictionary):
	for key in properties: object.set(key,properties[key])
	return object

static func _array(count: int, value) -> Array:
	var result: Array = []
	result.resize(count)
	result.fill(value)
	return result

static func _polyline(points: Array, width: float) -> MoldPolyline:
	var typed: Array[MoldPolylinePoint] = []
	typed.assign(points)
	return MoldPolyline.new(typed,width)

func _set_trail_point(index: int, p: Vector3, width: float, color: Color):
	var offset = index*8
	_racer_trail_points[offset]=p.x
	_racer_trail_points[offset+1]=p.y
	_racer_trail_points[offset+2]=p.z
	_racer_trail_points[offset+3]=width
	_racer_trail_points[offset+4]=color.r
	_racer_trail_points[offset+5]=color.g
	_racer_trail_points[offset+6]=color.b
	_racer_trail_points[offset+7]=color.a

func _trail_point(index: int) -> Dictionary:
	var offset = index*8
	return {"position":Vector3(_racer_trail_points[offset],_racer_trail_points[offset+1],_racer_trail_points[offset+2]),
		"thickness":_racer_trail_points[offset+3],
		"color":Color(_racer_trail_points[offset+4],_racer_trail_points[offset+5],_racer_trail_points[offset+6],_racer_trail_points[offset+7])}

var _track = null
var _vehicle = null
var _visual_position = Vector3.ZERO
var _previous_position = Vector3.ZERO
var _visual_rotation = Quaternion.IDENTITY
var _previous_rotation = Quaternion.IDENTITY
var _accumulator: float = 0.0
var _camera_boost: float = 0.0
var _camera_bank: float = 0.0
var _impact_camera: float = 0.0
var _capture_start: float = 0.0
var _simulation_steps: int = 0
var _phase_queued: bool = false
const step: float = 1.0 / 120

func configure_world(settings):
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		settings.transparent_ordering_mode = MoldWorldSettings.TransparentOrderingMode.BATCHED
	settings.capacity = 18000
	settings.retained_unused_mesh_count = 48

func build_scene():
	_reflections = ReflectionPass.new(world, -76, 3, .40)
	_track = RacerTrack.new()
	_vehicle = RacerVehicle.new(_track, receive_feedback)
	_previous_position = _vehicle.position
	_visual_position = _previous_position
	_previous_rotation = _vehicle.frame.rotation
	_visual_rotation = _previous_rotation
	camera.near = .2
	camera.far = 3500
	camera.fov = 65
	configure_racer_input()
	build_track_visuals()
	build_vehicle_visuals()
	build_racer_hud()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--racer-start="):
			_capture_start = float(arg.get_slice("=", 1))
	if _capture_start > 0:
		_vehicle.place(_capture_start, 0, 80)
		_previous_position = _vehicle.position
		_visual_position = _previous_position
	update_racer_camera(1)
	update_vehicle_visuals(0)
	update_racer_hud(0)

func configure_racer_input():
	add_action("racer_accelerate", [KEY_W, KEY_UP], JOY_AXIS_TRIGGER_RIGHT, 1)
	add_action("racer_brake", [KEY_S, KEY_DOWN], JOY_AXIS_TRIGGER_LEFT, 1)
	add_action("racer_left", [KEY_A, KEY_LEFT], JOY_AXIS_LEFT_X, -1)
	add_action("racer_right", [KEY_D, KEY_RIGHT], JOY_AXIS_LEFT_X, 1)
	add_button("racer_boost", KEY_SHIFT, JOY_BUTTON_A)
	add_button("racer_phase", KEY_E, JOY_BUTTON_X)

static func add_action(action, keys, axis, value):
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, .15)
	for key in keys:
		InputMap.action_add_event(action, _init_object(InputEventKey.new(), {"physical_keycode": key}))
	InputMap.action_add_event(action, _init_object(InputEventJoypadMotion.new(), {"device": -1, "axis": axis, "axis_value": value}))

static func add_button(action, key, button):
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	InputMap.action_add_event(action, _init_object(InputEventKey.new(), {"physical_keycode": key}))
	InputMap.action_add_event(action, _init_object(InputEventJoypadButton.new(), {"device": -1, "button_index": button}))

func scene_input(e):
	if e is InputEventKey and e.echo:
		return
	if e.is_action_pressed("racer_phase"):
		_phase_queued = true

func scene_pause_changed(value):
	_phase_queued = false
	_accumulator = 0

func update_scene(dt):
	var input = (demo_input() if demo_mode else racer_input(Input.get_action_strength("racer_accelerate"), Input.get_action_strength("racer_brake"), Input.get_axis("racer_left", "racer_right"), Input.is_action_pressed("racer_boost"), _phase_queued))
	advance_racer(dt, input)
	update_track_visuals(dt)
	update_vehicle_visuals(dt)
	update_racer_hud(dt)
	update_racer_camera(dt)
	backdrop.set_position(camera.position)

func advance_racer(delta, input):
	_accumulator += clamp(delta, 0, .05)
	_phase_queued = _phase_queued or input.phase
	_simulation_steps = 0
	while _accumulator + 1e-7 >= step and _simulation_steps < 6:
		_previous_position = _vehicle.position
		_previous_rotation = vehicle_rotation()
		input.phase = _phase_queued
		_vehicle.step(step, input)
		_phase_queued = false
		_accumulator = maxf(0, _accumulator - step)
		_simulation_steps += 1
	var fraction: float = _accumulator / step
	_visual_position = _previous_position.lerp(_vehicle.position, fraction)
	_visual_rotation = _previous_rotation.slerp(vehicle_rotation(), fraction).normalized()

func vehicle_rotation():
	return (Quaternion(_vehicle.frame.up.normalized(), -_vehicle.heading) * _vehicle.frame.rotation).normalized()

func demo_input():
	return RacerPilot.input(_track, _vehicle)

func receive_feedback(kind, position, normal, strength):
	if kind == RacerEvent.WALL:
		_impact_camera = maxf(_impact_camera, strength * .5)
	on_racer_event(kind, position, normal, strength)

func update_racer_camera(dt):
	var target_boost: float = (0 if reduced_motion else _vehicle.boost_blend)
	_camera_boost = lerpf(_camera_boost, target_boost, 1 - exp(-dt * ((10 if target_boost > _camera_boost else 5))))
	_camera_bank = lerpf(_camera_bank, (0 if reduced_motion else _vehicle.frame.bank * .23), 1 - exp(-dt * 5))
	_impact_camera = move_toward(_impact_camera, 0, dt * 4.5)
	var forward = (_visual_rotation * Vector3.FORWARD).normalized()
	var camera_up = Quaternion(forward, _camera_bank) * Vector3.UP
	var boom: float = 8 + 1.5 * _camera_boost
	var position = _visual_position - forward * boom + Vector3.UP * (3.2 + .25 * _camera_boost)
	var behind_distance: float = _track.project(position, _vehicle.distance - boom, 130)
	var road = _track.sample(behind_distance)
	var difference = position - road.position
	if abs(difference.dot(road.right)) <= road.width * .5 and abs(difference.dot(road.forward)) <= 3:
		var clearance: float = difference.dot(road.up)
		if clearance < 1.35 and clearance > -2:
			position += road.up * (1.35 - clearance)
	var ahead = _track.sample(_vehicle.distance + clamp(_vehicle.speed * .35, 16, 42))
	var target = _visual_position + forward * 24 + Vector3.UP * .7
	target = target.lerp(ahead.at(_vehicle.lateral, .8), .3)
	camera.position = position
	camera.look_at(target, camera_up)
	camera.fov = 65 + 9 * _camera_boost
	if not reduced_motion and _impact_camera > 0:
		var amount: float = _impact_camera * _impact_camera
		camera.rotate_object_local(Vector3.RIGHT, sin(_vehicle.sim_time * 47) * .008 * amount)
		camera.rotate_object_local(Vector3.BACK, sin(_vehicle.sim_time * 61) * .006 * amount)

func get_driving_state():
	return {"speed": _vehicle.speed, "energy": _vehicle.energy, "phase": _vehicle.phase, "distance": _vehicle.distance, "progress": _vehicle.progress, "track_length": _track.length, "bay_start": _track.bay_start, "bay_end": _track.bay_end, "lateral": _vehicle.lateral, "heading": _vehicle.heading, "position": _vehicle.position, "boosting": _vehicle.boosting, "boost_blend": _vehicle.boost_blend, "camera_position": camera.position, "camera_fov": camera.fov, "pad_matches": _vehicle.pad_matches, "pad_misses": _vehicle.pad_misses, "wall_hits": _vehicle.wall_hits, "laps": _vehicle.laps, "hint_count": _racer_hints.size(), "checkpoint": _vehicle.checkpoint, "simulation_steps": _simulation_steps, "sim_time": _vehicle.sim_time, "speedline_visible": _racer_speed_line_visible, "speedline_tip_length": _racer_speed_line_tip_length, "spark_count": racer_active_sparks, "sparks_emitted": racer_emitted_sparks, "trail_points": racer_trail_point_count, "trail_fallback": racer_cpu_trail_count}

func drive_step(dt, throttle, brake, steer, boost, phase = false):
	advance_racer(dt, racer_input(throttle, brake, steer, boost, phase))
	update_track_visuals(dt)
	update_vehicle_visuals(dt)
	update_racer_hud(dt)
	update_racer_camera(dt)

func place_vehicle(distance, lateral = 0, speed = 0):
	_vehicle.place(distance, lateral, speed)
	_accumulator = 0
	_phase_queued = false
	_previous_position = _vehicle.position
	_visual_position = _previous_position
	_previous_rotation = vehicle_rotation()
	_visual_rotation = _previous_rotation

func _exit_tree():
	if _vehicle != null and demo_mode:
		print("MOLD_RACER_DEMO_RESULT ", JSON.stringify(get_driving_state()))
	super._exit_tree()

# Track and scenery
var track_unit_box = MoldShape.cuboid(Vector3.ONE)
var track_deck = Color("737d87")
var track_underside = Color("454f60")
var track_metal = Color("b4bac2")
var track_porcelain = Color("f7f9ec")
var track_red = Color("e8302c")
var track_blue = Color("165bd5")
var track_grass = Color("40bc2c")
var track_cyan = Color("14dcf2")
var track_amber = Color("ffb631")
var _track_flat_material = null
class TrackDetailSector:
	var center = Vector3.ZERO
	var visible: bool = true
	var handles = []
class TrackPadLight:
	var handle
	var color
	var offset
	func _init(handle_value, color_value, offset_value):
		handle = handle_value
		color = color_value
		offset = offset_value
var _track_detail_sectors = []
var _track_pad_lights = []
var racer_gate_boxes = []
var _track_detail_time: float = 0.0
var _track_pulse_time: float = 0.0

func build_track_visuals():
	_track_flat_material = world.register_material(_init_object(ShaderMaterial.new(), {"shader":preload("res://examples/playable_showcases/racer/flat.gdshader")}))
	backdrop.set_style(MoldStyle.opaque(Color("168ce8")))
	backdrop.set_scale(Vector3.ONE * 3.75)
	bind_geometry("Water")
	build_road_deck()
	for pad in _track.pads:
		build_energy_pad(pad)
	build_start_gate()
	build_arcade_bridge(_track.bay_end + 330)
	build_grandstand(_track.length * .035, 1)
	build_grandstand(_track.length * .90, -1)
	build_racer_infrastructure()
	build_arcade_landscape()

func track_box(position, rotation, scale, color, top = null, sector = null, gate_part = false):
	var style = MoldStyle.custom(_track_flat_material, (top if top != null else color))
	var handle = world.create_transformed(track_unit_box, position, rotation, scale, style)
	if gate_part or (scale.y >= 2 and scale.z >= 4):
		_reflections.register_shape(handle, track_unit_box, MoldStyle.opaque(top if top != null else color), position, rotation, scale)
	if gate_part:
		racer_gate_boxes.append([position, rotation, scale])
	if sector != null:
		sector.handles.append(handle)
	return handle

func track_beam(a, b, width, height, color, sector = null, normal = null, gate_part = false):
	var forward = (b - a).normalized()
	var right = forward.cross((normal if normal != null else Vector3.UP)).normalized()
	if right.length_squared() < .01:
		right = Vector3.RIGHT
	var up = right.cross(forward).normalized()
	return track_box((a + b) * .5, Basis(right, up, -forward).get_rotation_quaternion(), Vector3(width, height, a.distance_to(b)), color, null, sector, gate_part)

func gate_box(position, rotation, size, color):
	return track_box(position, rotation, size, color, null, null, true)

func gate_beam(a, b, width, height, color):
	return track_beam(a, b, width, height, color, null, null, true)

func build_road_deck():
	var panels = []
	var cursor: float = 0
	while cursor < _track.length:
		var curvature: float = maxf(abs(_track.curvature(cursor)), maxf(abs(_track.curvature(cursor + 4)), abs(_track.curvature(cursor + 8))))
		var outer_radius: float = _track.sample(cursor).width * .5 + 1.5
		var step: float = minf(_track.length - cursor, clamp(.78 / maxf(curvature * outer_radius, .001), 1.2, 8))
		panels.append([cursor + step * .5, step])
		cursor += step
	var sector = null
	var previous_sector: int = -1
	var previous_rib: int = -1
	var previous_support: int = -1
	for panel in panels:
		var distance: float = panel[0]
		var step: float = panel[1]
		var frame = _track.sample(distance)
		var sector_index: int = int((distance / 128))
		var rib_index: int = int((distance / 24))
		var support_index: int = int((distance / 96))
		if sector_index != previous_sector:
			sector = _init_object(TrackDetailSector.new(), {"center": frame.position})
			_track_detail_sectors.append(sector)
			previous_sector = sector_index
		var half: float = frame.width * .5
		track_box(frame.at(0, -1.3), frame.rotation, Vector3(frame.width + .8, 2.6, step + 1.8), track_underside, track_deck)
		for side in [-1, 1]:
			for offset in [-.25, .25]:
				var curb_distance: float = distance + step * offset
				var curb_frame = _track.sample(curb_distance)
				var curb = (track_red if (int((curb_distance / 8)) & 1) == 0 else track_porcelain)
				track_box(curb_frame.at(side * (half - .6), .045), curb_frame.rotation, Vector3(.95, .07, step * .5 + .25), curb)
			track_box(frame.at(side * (half + .52), .79), frame.rotation, Vector3(.35, .40, step + 1.5), track_porcelain)
			track_box(frame.at(side * (half + .18), 1.2), frame.rotation, Vector3(.18, .11, step + 1.55), track_porcelain)
		if rib_index != previous_rib:
			previous_rib = rib_index
			track_box(frame.at(0, .018), frame.rotation, Vector3(frame.width - 2.5, .035, .06), Color("626c77"), null, sector)
			for side in [-1, 1]:
				track_box(frame.at(side * (half - 2.1), .035), frame.rotation, Vector3(.20, .065, 9), track_porcelain, null, sector)
				track_box(frame.at(side * (half + .52), .46), frame.rotation, Vector3(.35, 1.42, .35), track_porcelain, null, sector)
			track_box(frame.at(0, -2.2), frame.rotation, Vector3(frame.width + 3.3, 1.3, 1.4), track_underside, track_metal, sector)
		if support_index != previous_support:
			previous_support = support_index
			var root = frame.position - Vector3.UP * 5
			var support_height: float = maxf(12, root.y + 75)
			track_box(root - Vector3.UP * support_height * .5, Quaternion.IDENTITY, Vector3(4.6, support_height, 8), track_metal)
			track_beam(frame.at(-half - .7, -2.6), root - Vector3.UP * 11, 1.8, 2.2, track_metal)
			track_beam(frame.at(half + .7, -2.6), root - Vector3.UP * 11, 1.8, 2.2, track_metal)
			track_box(root - Vector3.UP * (support_height - 2), Quaternion.IDENTITY, Vector3(16, 4, 18), track_metal)

func build_energy_pad(pad):
	var signal_color = (track_cyan if pad.phase == 0 else track_amber)
	for plate in range(0, 6):
		var frame = _track.sample(pad.distance + (plate - 2.5) * 4.25)
		track_box(frame.at(pad.lateral, .12), frame.rotation, Vector3(7.5, .13, 4.6), Color("080e1c"))
		track_box(frame.at(pad.lateral, .205), frame.rotation, Vector3(6.95, .07, 4.55), signal_color.darkened(.74))
		for side in [-1, 1]:
			var edge = track_box(frame.at(pad.lateral + side * 3.55, .27), frame.rotation, Vector3(.17, .12, 4.6), signal_color)
			_track_pad_lights.append(TrackPadLight.new(edge, signal_color, 0))
	if pad.phase == 0:
		for row in range(0, 4):
			for side in [-1, 1]:
				var frame = _track.sample(pad.distance + row * 5.6 - 8.4)
				var h = track_box(frame.at(pad.lateral + side * 1.45, .3), frame.rotation, Vector3(.48, .12, 4.1), signal_color)
				_track_pad_lights.append(TrackPadLight.new(h, signal_color, row * .65))
	else:
		for row in range(0, 3):
			for side in [-1, 1]:
				var frame = _track.sample(pad.distance + row * 7 - 4)
				var tip = frame.at(pad.lateral, .31)
				var tail = tip + frame.right * (side * 2.6) - frame.forward * 3
				var h = track_beam(tail, tip, .48, .11, signal_color, null, frame.up)
				_track_pad_lights.append(TrackPadLight.new(h, signal_color, row * .9))
	var sign: float = (-1 if pad.lateral < 0 else 1)
	var approach = _track.sample(pad.distance - 32)
	var x: float = sign * (approach.width * .5 + 2.2)
	track_box(approach.at(x, 1.5), approach.rotation, Vector3(.44, 3.5, 1.1), track_underside, track_metal)
	for i in range(0, ((2 if pad.phase == 0 else 3))):
		track_box(approach.at(x, 2.9 - i * .38), approach.rotation, Vector3(.7, .13, 1.5), signal_color)

func build_start_gate():
	var frame = _track.sample(0)
	var half: float = frame.width * .5 + 8
	var gate = track_red
	gate_box(frame.at(0, -2.2), frame.rotation, Vector3(half * 2 + 4, 1.7, 7), track_metal)
	for side in [-1, 1]:
		gate_box(frame.at(side * half, -1.3), frame.rotation, Vector3(5, 1.4, 7), track_porcelain)
		gate_box(frame.at(side * half, 10), frame.rotation, Vector3(2.8, 24, 5.2), gate)
		gate_box(frame.at(side * (half - 1.45), 10), frame.rotation, Vector3(.13, 17, 2.4), track_porcelain)
		gate_box(frame.at(side * half, 21), frame.rotation, Vector3(5.8, 2.4, 6.4), gate)
	gate_box(frame.at(0, 20.5), frame.rotation, Vector3(half * 2, 2.5, 4.8), gate)
	gate_box(frame.at(0, 19.14) - frame.forward * 1.85, frame.rotation, Vector3(half * 2 - 8, .18, .32), track_porcelain)
	for i in range(-1, 1 + 1):
		var h = gate_box(frame.at(i * 3.6, 20.1) - frame.forward * 2.46, frame.rotation, Vector3(1.8, .32, .12), track_porcelain)
		_track_pad_lights.append(TrackPadLight.new(h, track_porcelain, i * .4))
	for row in range(0, 2):
		for i in range(0, 16):
			track_box(frame.at((i - 7.5) * 1.5, .045) + frame.forward * (row * 1.5 - .75), frame.rotation, Vector3(1.5, .08, 1.5), (track_porcelain if (i + row) % 2 == 0 else Color("263345")))

func build_arcade_bridge(distance):
	var spacing: float = 32
	for i in range(0, 7):
		var frame = _track.sample(distance + i * spacing)
		var side_offset: float = frame.width * .5 + 8
		gate_box(frame.at(0, -2.2), frame.rotation, Vector3(side_offset * 2 + 4, 1.7, 5), track_metal)
		for side in [-1, 1]:
			gate_box(frame.at(side * side_offset, -1.3), frame.rotation, Vector3(4.2, 1.4, 5), track_porcelain)
			gate_box(frame.at(side * side_offset, 12.5), frame.rotation, Vector3(1.9, 29, 2.2), track_red)
			gate_box(frame.at(side * side_offset, 27), frame.rotation, Vector3(3.4, 2.3, 3.4), track_red)
			if i == 6:
				continue
			var next = _track.sample(distance + (i + 1) * spacing)
			gate_beam(frame.at(side * side_offset, 26), next.at(side * side_offset, 26), 1.8, 1.8, track_red)
			gate_beam(frame.at(side * side_offset, 2), next.at(side * side_offset, 2), 1.5, 1.5, track_red)
			gate_beam(frame.at(side * side_offset, (2 if i % 2 == 0 else 26)), next.at(side * side_offset, (26 if i % 2 == 0 else 2)), 1.1, 1.1, track_red)
		gate_beam(frame.at(-side_offset, 26), frame.at(side_offset, 26), 1.8, 1.8, track_red)
		if i % 2 == 0:
			gate_box(frame.at(0, 25), frame.rotation, Vector3(frame.width + 6, .18, .45), track_porcelain)

func build_grandstand(distance, side):
	var frame = _track.sample(distance)
	var forward = Vector3(frame.forward.x, 0, frame.forward.z).normalized()
	var right = forward.cross(Vector3.UP)
	var q = Basis(right, Vector3.UP, -forward).get_rotation_quaternion()
	var root = frame.position + right * side * 36 - Vector3.UP * 7
	track_box(root + right * side * 12 - Vector3.UP * 3, q, Vector3(33, 9, 154), track_porcelain)
	for row in range(0, 6):
		var position = root + right * side * (row * 4) + Vector3.UP * row * 2.25
		track_box(position, q, Vector3(4.1, 2.3, 144), (track_blue if row % 2 == 0 else track_porcelain))
		for block in range(0, 9):
			track_box(position + forward * (block * 15 - 60) + Vector3.UP * 1.7, q, Vector3(2.6, 1.1, 11.5), track_blue)
	for i in range(0, 5):
		var column = root + right * side * 24 + forward * (i * 32 - 64)
		track_box(column + Vector3.UP * 17, q, Vector3(1, 34, 1), track_porcelain)
		track_beam(column + Vector3.UP * 28, column - right * side * 19 + Vector3.UP * 24, .9, .9, track_porcelain)
	track_box(root + right * side * 13 + Vector3.UP * 29, q, Vector3(34, 1.5, 160), track_blue)
	track_box(root - right * side * 4 + Vector3.UP * 28.4, q, Vector3(.25, 1.4, 159), track_porcelain)

func build_racer_infrastructure():
	for i in range(0, 28):
		var frame = _track.sample(_track.length * (i + .35) / 28)
		var side: float = (-1 if i % 2 == 0 else 1)
		var sector = _init_object(TrackDetailSector.new(), {"center": frame.position})
		_track_detail_sectors.append(sector)
		var x: float = side * (frame.width * .5 + 4.8)
		track_box(frame.at(x, 4), frame.rotation, Vector3(.65, 8, .65), track_porcelain, null, sector)
		track_box(frame.at(x, 8), frame.rotation, Vector3(2.4, 2.4, .6), track_red, null, sector)
		track_box(frame.at(x, 8), frame.rotation, Vector3(.75, 2.45, .66), track_porcelain, null, sector)

func build_arcade_landscape():
	bind_geometry("Landscape", _reflections)


func update_track_visuals(dt):
	_track_pulse_time -= dt
	if _track_pulse_time <= 0:
		_track_pulse_time = 1 / 30
		for light in _track_pad_lights:
			var intensity: float = .8 + .2 * sin(elapsed * 5 - light.offset)
			light.handle.set_color(light.color.darkened((1 - intensity) * .48))
			_reflections.set_color(light.handle, light.color.darkened((1 - intensity) * .48))
	_track_detail_time -= dt
	if _track_detail_time > 0:
		return
	_track_detail_time = .2
	for sector in _track_detail_sectors:
		var range: float = (1040 if sector.visible else 940)
		var visible: bool = sector.center.distance_squared_to(camera.position) < range * range
		if visible == sector.visible:
			continue
		sector.visible = visible
		for handle in sector.handles:
			handle.set_visible(visible)
			_reflections.set_visible(handle, visible)

# Hovercraft and bounded effects
var vehicle_red = Color("ef3438")
var vehicle_red_side = Color("b92036")
var vehicle_silver = Color("fff9e6")
var vehicle_dark = Color("101b47")
var vehicle_metal = Color("263e70")
var vehicle_cyan = Color("00dfff")
var vehicle_amber = Color("ffb52e")
var vehicle_warning = Color("ff456b")
const racer_spark_count: int = 160
const racer_trail_samples: int = 48
const racer_pulse_count: int = 8
class RacerVisualPart:
	var handle
	var offset
	var rotation
	var scale
	var color
	var pod
	var phase
	var fin
	var plume
	func _init(handle_value, offset_value, rotation_value, scale_value, color_value, pod_value = 0, phase_value = false, fin_value = false, plume_value = false):
		handle = handle_value
		offset = offset_value
		rotation = rotation_value
		scale = scale_value
		color = color_value
		pod = pod_value
		phase = phase_value
		fin = fin_value
		plume = plume_value
class RacerVisualPanel:
	var handle
	var offset
	var rotation
	func _init(handle_value, offset_value, rotation_value):
		handle = handle_value
		offset = offset_value
		rotation = rotation_value
class RacerSpark:
	var handle = null
	var position = Vector3.ZERO
	var velocity = Vector3.ZERO
	var gravity = Vector3.ZERO
	var color = Color()
	var life: float = 0.0
	var duration: float = 0.0
	var width: float = 0.0
	var length: float = 0.0
	var spin: float = 0.0
	var angle: float = 0.0
class RacerPulse:
	var handle = null
	var position = Vector3.ZERO
	var rotation = Quaternion.IDENTITY
	var color = Color()
	var life: float = 0.0
	var duration: float = 0.0
	var size: float = 0.0
const PHASE_SHOCKWAVE_DURATION = .15
var _phase_shockwave_ring: MoldHandle
var _phase_shockwave_sphere: MoldHandle
var _phase_shockwave_life = 0.0
var _phase_shockwave_color: Color

var _racer_parts = []
var _racer_panels = []
var _racer_sparks = []
var _racer_pulses = []
var _racer_cpu_trails = []
var _racer_trail_points = PackedFloat32Array()
var _racer_trail_history = [_array(racer_trail_samples, Vector3.ZERO), _array(racer_trail_samples, Vector3.ZERO)]
var _racer_trail_time = _array(racer_trail_samples, 0.0)
var _racer_trail_boost = _array(racer_trail_samples, 0.0)
var _racer_trail_color = _array(racer_trail_samples, Color())
var _racer_trail_stream = null
var _racer_contact_shadow = null
var _racer_spark_slot: int = 0
var _racer_spark_serial: int = 0
var _racer_pulse_slot: int = 0
var _racer_trail_head: int = 0
var _racer_trail_timer: float = 0.0
var _racer_visual_lean: float = 0.0
var _racer_visual_pitch: float = 0.0
var _racer_previous_visual_position = Vector3.ZERO
var _racer_trail_initialized: bool = false
var racer_active_sparks:
	get: return _racer_sparks.filter(func(p): return p.life > 0).size()
var racer_emitted_sparks:
	get: return _racer_spark_serial
var racer_trail_point_count:
	get: return _racer_trail_points.size() / 8
var racer_cpu_trail_count:
	get: return _racer_cpu_trails.size()

func vehicle_piece(shape, offset, color, rotation = null, scale = null, pod = 0, phase = false, fin = false, plume = false):
	var q = (rotation if rotation != null else Quaternion.IDENTITY)
	var s = (scale if scale != null else Vector3.ONE)
	var style = (MoldStyle.transparent(color) if color.a < .999 else MoldStyle.opaque(color))
	var handle = world.create_transformed(shape, offset, q, s, style)
	if not plume: _reflections.register_shape(handle, shape, style, offset, q, s)
	if plume:
		handle.set_render_state(MoldRenderState.new(1, 0, 4, MoldRenderState.DepthWrite.DISABLED))
	_racer_parts.append(RacerVisualPart.new(handle, offset, q, s, color, pod, phase, fin, plume))
	return handle

func build_vehicle_visuals():
	var nose = Quaternion(Vector3.RIGHT, -PI * .5)
	var tail = Quaternion(Vector3.RIGHT, PI * .5)
	var unit_pyramid = MoldShape.pyramid(4, 1, 1)
	vehicle_piece(MoldShape.cuboid(Vector3(.62, .23, 3.56)), Vector3(0, -.19, -.12), vehicle_metal)
	vehicle_piece(unit_pyramid, Vector3(0, -.025, -.45), vehicle_red, nose, Vector3(.75, 4.18, .19))
	vehicle_piece(MoldShape.cuboid(Vector3(.65, .15, .89)), Vector3(0, -.055, 1.46), vehicle_silver)
	vehicle_piece(MoldShape.cuboid(Vector3(.23, .04, 2.14)), Vector3(0, .12, -.12), vehicle_dark)
	vehicle_piece(MoldShape.cuboid(Vector3(.49, .12, 1.18)), Vector3(0, .22, -.09), vehicle_dark)
	vehicle_piece(unit_pyramid, Vector3(0, .22, -.82), vehicle_dark, nose, Vector3(.25, .67, .075))
	var glass_contour = [Vector3(-.16, .68, 0), Vector3(.16, .68, 0), Vector3(.24, -.62, 0), Vector3(-.24, -.62, 0)]
	var glass = world.create_polygon(MoldPolygon.new(PackedVector3Array(glass_contour)), MoldStyle.opaque(vehicle_dark))
	_reflections.register_polygon(glass, MoldPolygon.new(PackedVector3Array(glass_contour)), MoldStyle.opaque(vehicle_dark))
	_racer_panels.append(RacerVisualPanel.new(glass, Vector3(0, .302, -.10), Quaternion(Vector3.RIGHT, -PI * .5 + .035)))
	for side in [-1, 1]:
		vehicle_piece(MoldShape.cuboid(Vector3(.065, .085, 1.10)), Vector3(side * .248, .263, -.04), vehicle_metal, Quaternion(Vector3.BACK, side * .32))
	vehicle_piece(MoldShape.cuboid(Vector3(.43, .11, .23)), Vector3(0, .23, .62), vehicle_metal)
	vehicle_piece(MoldShape.cuboid(Vector3(.18, .024, 1.13)), Vector3(0, .09, -1.48), vehicle_silver)
	vehicle_piece(MoldShape.cuboid(Vector3(2.10, .16, .29)), Vector3(0, -.16, .97), vehicle_dark)
	for side in [-1, 1]:
		var x: float = side * 1.10
		vehicle_piece(MoldShape.cuboid(Vector3(.54, .30, 2.63)), Vector3(x, -.11, .52), vehicle_red_side, null, null, side)
		vehicle_piece(unit_pyramid, Vector3(x, -.035, -.97), vehicle_red, nose, Vector3(.27, 1.46, .135), side)
		vehicle_piece(MoldShape.cuboid(Vector3(.53, .12, 1.49)), Vector3(x, .15, .80), vehicle_silver, null, null, side)
		vehicle_piece(MoldShape.cuboid(Vector3(.31, .055, 1.10)), Vector3(x, .24, .88), vehicle_dark, null, null, side)
		vehicle_piece(MoldShape.cuboid(Vector3(.073, .030, .68)), Vector3(x + side * .20, .226, .72), vehicle_cyan, null, null, side, true)
		vehicle_piece(MoldShape.cuboid(Vector3(.52, .32, .50)), Vector3(x, -.025, 1.69), vehicle_silver, null, null, side)
		vehicle_piece(MoldShape.cuboid(Vector3(.405, .21, .02)), Vector3(x, -.02, 1.951), vehicle_dark, null, null, side)
		for slot in range(0, 2):
			vehicle_piece(MoldShape.cuboid(Vector3(.35, .060, .024)), Vector3(x, -.080 + slot * .12, 1.966), vehicle_cyan, null, null, side, true)
		for vent in range(0, 2):
			vehicle_piece(MoldShape.cuboid(Vector3(.295, .022, .16)), Vector3(x, .273, .54 + vent * .48), vehicle_silver, null, null, side)
		var contour = [Vector3(side * .34, .52, 0), Vector3(side * .68, .85, 0), Vector3(side * 1.16, -.39, 0), Vector3(side * 1.29, -1.39, 0), Vector3(side * .47, -.67, 0)]
		var panel = world.create_polygon(MoldPolygon.new(PackedVector3Array(contour)), MoldStyle.opaque(vehicle_red))
		_reflections.register_polygon(panel, MoldPolygon.new(PackedVector3Array(contour)), MoldStyle.opaque(vehicle_red))
		_racer_panels.append(RacerVisualPanel.new(panel, Vector3(0, .01, 0), FLAT))
		var underside = world.create_polygon(MoldPolygon.new(PackedVector3Array(contour)), MoldStyle.opaque(vehicle_dark))
		_reflections.register_polygon(underside, MoldPolygon.new(PackedVector3Array(contour)), MoldStyle.opaque(vehicle_dark))
		_racer_panels.append(RacerVisualPanel.new(underside, Vector3(0, -.065, 0), FLAT))
		vehicle_piece(unit_pyramid, Vector3(side * 1.23, .28, 1.00), vehicle_red, Quaternion(Vector3.FORWARD, side * -.20), Vector3(.105, .66, .54), side, false, true)
		vehicle_piece(unit_pyramid, Vector3(x, -.018, 2.16), Color(vehicle_cyan, .78), tail, Vector3(.17, .40, .09), side, true, false, true)
	_racer_contact_shadow = world.create_transformed(MoldShape.regular_polygon(6, 1), Vector3.ZERO, FLAT, Vector3(1.38, 2.40, 1), MoldStyle.transparent(Color(vehicle_dark, .28)))
	_racer_contact_shadow.set_render_state(MoldRenderState.new(1, 0, 4, MoldRenderState.DepthWrite.DISABLED))
	build_racer_trails()
	build_phase_shockwave()
	var triangle = MoldShape.regular_polygon(3, .5)
	for i in range(0, racer_spark_count):
		var h = add_shape(triangle, Vector3.ZERO, Color(vehicle_cyan, .9))
		h.set_render_state(MoldRenderState.new(1, 0, 4, MoldRenderState.DepthWrite.DISABLED))
		h.set_visible(false)
		_racer_sparks.append(_init_object(RacerSpark.new(), {"handle": h}))
	for i in range(0, racer_pulse_count):
		var h = add_shape(MoldShape.regular_polygon_rim(8, 1, .018), Vector3.ZERO, Color(vehicle_cyan, .8), FLAT)
		h.set_render_state(MoldRenderState.new(1, 0, 4, MoldRenderState.DepthWrite.DISABLED))
		h.set_visible(false)
		_racer_pulses.append(_init_object(RacerPulse.new(), {"handle": h}))

func build_phase_shockwave():
	# Reuse both shapes; a rapid second switch immediately takes the new phase color.
	_phase_shockwave_ring = add_shape(MoldShape.disc_rim(1, .075), Vector3.ZERO, Color(vehicle_cyan, 0), FLAT)
	_phase_shockwave_sphere = add_shape(MoldShape.sphere(1, MoldShape.Detail.LOW), Vector3.ZERO, Color(vehicle_cyan, 0))
	_phase_shockwave_ring.set_render_state(MoldRenderState.new(1, 0, 4, MoldRenderState.DepthWrite.DISABLED))
	_phase_shockwave_sphere.set_render_state(MoldRenderState.new(1, 0, 4, MoldRenderState.DepthWrite.DISABLED, 0, 0, 0, MoldRenderState.FaceCull.BACK))
	_phase_shockwave_ring.set_visible(false)
	_phase_shockwave_sphere.set_visible(false)

func update_phase_shockwave(dt):
	if _phase_shockwave_life <= 0: return
	_phase_shockwave_life = maxf(0, _phase_shockwave_life - dt)
	if _phase_shockwave_life < .000001:
		_phase_shockwave_life = 0
		_phase_shockwave_ring.set_visible(false)
		_phase_shockwave_sphere.set_visible(false)
		return
	var t = 1 - _phase_shockwave_life / PHASE_SHOCKWAVE_DURATION
	var out_quad = 1 - (1 - t) * (1 - t)
	# Stay with the craft so boosting cannot outrun the brief feedback.
	var road = _vehicle.frame
	_phase_shockwave_ring.set_transform(_visual_position - road.up * .45, road.rotation * FLAT,
		Vector3.ONE * lerpf(.85, 5.4, out_quad))
	_phase_shockwave_sphere.set_transform(_visual_position, Quaternion.IDENTITY,
		Vector3.ONE * lerpf(.65, 4.6, out_quad))
	_phase_shockwave_ring.set_color(Color(_phase_shockwave_color, .92 * (1 - out_quad)))
	_phase_shockwave_sphere.set_color(Color(_phase_shockwave_color, .24 * (1 - out_quad)))
	_phase_shockwave_ring.set_visible(true)
	_phase_shockwave_sphere.set_visible(true)

func build_racer_trails():
	_racer_trail_points.resize(racer_trail_samples * 2 * 8)
	var paths: Array[MoldGpuPolylineRange] = [MoldGpuPolylineRange.new(0, racer_trail_samples), MoldGpuPolylineRange.new(racer_trail_samples, racer_trail_samples)]
	if MoldGpuPolylineRenderer.is_supported():
		_racer_trail_stream = world.create_gpu_polyline_renderer()
		_racer_trail_stream.geometry = MoldPolyline.Geometry.BILLBOARD
		_racer_trail_stream.configure(MoldStyle.transparent(Color.WHITE), MoldRenderState.new(1, 0, 4, MoldRenderState.DepthWrite.DISABLED))
		_racer_trail_stream.miter_limit = 1.4
		_racer_trail_stream.set_data(_racer_trail_points, paths)
	else:
		for i in range(0, (racer_trail_samples - 1) * 2):
			var h = add_shape(MoldShape.cuboid(Vector3.ONE), Vector3.ZERO, Color(vehicle_cyan, .6))
			h.set_render_state(MoldRenderState.new(1, 0, 4, MoldRenderState.DepthWrite.DISABLED))
			h.set_visible(false)
			_racer_cpu_trails.append(h)

func update_vehicle_visuals(dt):
	var phase = (vehicle_cyan if _vehicle.phase == 0 else vehicle_amber)
	var boost: float = _vehicle.boost_blend
	var response: float = 1 - exp(-dt * 12)
	_racer_visual_lean = lerpf(_racer_visual_lean, (0 if reduced_motion else clamp(-_vehicle.lateral_velocity * .009, -.17, .17)), response)
	_racer_visual_pitch = lerpf(_racer_visual_pitch, (0 if reduced_motion else -boost * .028), response)
	var rotation = _visual_rotation * Quaternion(Vector3.BACK, _racer_visual_lean) * Quaternion(Vector3.RIGHT, _racer_visual_pitch)
	var body = Basis(rotation)
	var hover: float = (0 if reduced_motion else sin(elapsed * 9) * .012)
	var origin = _visual_position + body.y * hover
	var warning: float = clamp(_vehicle.impact_pulse * .7, 0, .65)
	for piece in _racer_parts:
		var offset = piece.offset
		if piece.pod != 0:
			offset.x += piece.pod * boost * .055
		var local_rotation = piece.rotation
		if piece.fin:
			local_rotation *= Quaternion(Vector3.FORWARD, piece.pod * (-boost * .20 - _vehicle.phase_pulse * .13))
		var scale = piece.scale
		if piece.plume:
			var extension: float = .65 + clamp(_vehicle.speed / 90, 0, 1.5) * .55 + boost * 2.4 + _vehicle.pad_pulse * .55
			scale.y *= extension
			offset.z += .20 * (extension - 1)
		piece.handle.set_transform(origin + body * offset, rotation * local_rotation, scale)
		_reflections.pose(piece.handle, origin + body * offset, rotation * local_rotation, scale)
		var color = (phase if piece.phase else piece.color)
		if warning > 0:
			color = color.lerp(vehicle_warning, warning)
		if piece.plume:
			color = color.lerp(vehicle_silver, .32)
			color.a = .72 + boost * .15
		piece.handle.set_color(color)
		_reflections.set_color(piece.handle, color)
	for panel in _racer_panels:
		panel.handle.set_transform(Transform3D(Basis(rotation * panel.rotation), origin + body * panel.offset))
		_reflections.pose_polygon(panel.handle, Transform3D(Basis(rotation * panel.rotation), origin + body * panel.offset))
	var road = _vehicle.frame
	var altitude: float = maxf(0, (_visual_position - road.position).dot(road.up))
	var shadow = _visual_position - road.up * altitude + road.up * .065
	_racer_contact_shadow.set_transform(shadow, road.rotation * FLAT, Vector3(1.38 + altitude * .12, 2.40 + altitude * .12, 1))
	_racer_contact_shadow.set_color(Color(vehicle_dark, .28 * (1 - smoothstep(1, 8, altitude))))
	_racer_contact_shadow.set_visible(altitude < 8)
	update_racer_trails(origin, body, phase, dt)
	update_racer_particles(dt)

func reset_racer_trails(origin, body, phase):
	for side in range(0, 2):
		for i in range(0, racer_trail_samples):
			_racer_trail_history[side][i] = origin + body * Vector3((side * 2 - 1) * 1.10, -.02, 1.97)
	_racer_trail_time.fill(-100)
	_racer_trail_color.fill(phase)
	_racer_trail_boost.fill(0.0)
	_racer_previous_visual_position = origin
	_racer_trail_initialized = true

func update_racer_trails(origin, body, phase, dt):
	if not _racer_trail_initialized or origin.distance_squared_to(_racer_previous_visual_position) > 45 * 45:
		reset_racer_trails(origin, body, phase)
	_racer_previous_visual_position = origin
	_racer_trail_timer += dt
	if _racer_trail_timer < 1.0 / 60:
		return
	_racer_trail_timer = fmod(_racer_trail_timer, 1.0 / 60)
	_racer_trail_head = (_racer_trail_head + 1) % racer_trail_samples
	for side in range(0, 2):
		_racer_trail_history[side][_racer_trail_head] = origin + body * Vector3((side * 2 - 1) * (1.10 + _vehicle.boost_blend * .055), -.02, 1.97)
	_racer_trail_time[_racer_trail_head] = elapsed
	_racer_trail_color[_racer_trail_head] = phase
	_racer_trail_boost[_racer_trail_head] = _vehicle.boost_blend
	var speed_fade: float = smoothstep(2, 18, _vehicle.speed)
	for side in range(0, 2):
		for point in range(0, racer_trail_samples):
			var history: int = (_racer_trail_head + 1 + point) % racer_trail_samples
			var age: float = maxf(0, elapsed - _racer_trail_time[history])
			var boost: float = _racer_trail_boost[history]
			var fade: float = clamp(1 - age / (.23 + boost * .24), 0, 1)
			var color = _racer_trail_color[history].lerp(vehicle_silver, fade * .48)
			_set_trail_point(side * racer_trail_samples + point, _racer_trail_history[side][history], maxf(.001, (.065 + boost * .075) * fade), Color(color, fade * fade * (.42 + boost * .28) * speed_fade))
	if _racer_trail_stream != null:
		_racer_trail_stream.update_points(_racer_trail_points)
	else:
		for side in range(0, 2):
			for segment in range(0, racer_trail_samples - 1):
				var h = _racer_cpu_trails[side * (racer_trail_samples - 1) + segment]
				var a = _trail_point(side * racer_trail_samples + segment)
				var b = _trail_point(side * racer_trail_samples + segment + 1)
				var difference = b.position - a.position
				var alpha: float = (a.color.a + b.color.a) * .5
				var visible: bool = alpha > .003 and difference.length_squared() > .00001
				h.set_visible(visible)
				if not visible:
					continue
				var width: float = maxf(.001, (a.thickness + b.thickness) * .5)
				h.set_transform((a.position + b.position) * .5, Quaternion(Vector3.BACK, difference.normalized()), Vector3(width, width, difference.length()))
				h.set_color(Color(a.color, alpha))

func on_racer_event(kind, p, normal, strength):
	if _racer_sparks.size() == 0:
		return
	var phase = (vehicle_cyan if _vehicle.phase == 0 else vehicle_amber)
	if kind == RacerEvent.PHASE:
		_phase_shockwave_color = phase
		_phase_shockwave_life = PHASE_SHOCKWAVE_DURATION
	var road = _vehicle.frame
	normal = (normal.normalized() if normal.length_squared() > .001 else road.up)
	var color = (vehicle_warning if (kind == RacerEvent.WALL or kind == RacerEvent.PAD_MISS) else phase)
	var count: int = (22 if kind == RacerEvent.WALL else (18 if kind == RacerEvent.PAD_MATCH else (10 if kind == RacerEvent.PHASE else (28 if kind == RacerEvent.LAP else 12))))
	count = clamp(int((count * clamp(strength, .5, 1.5))), 6, 42)
	var tangent = road.right
	var forward = road.forward
	for i in range(0, count):
		_racer_spark_serial += 1
		var seed: int = _racer_spark_serial * 13
		var particle = _racer_sparks[_racer_spark_slot]
		_racer_spark_slot = (_racer_spark_slot + 1) % racer_spark_count
		var side: float = ((-1 if i % 2 == 0 else 1)) * (1.2 + vehicle_noise(seed) * 4.2)
		var velocity = Vector3.ZERO
		if kind == RacerEvent.WALL:
			velocity = forward * _vehicle.speed * .40 + normal * (2 + vehicle_noise(seed + 1) * 5) + road.up * (1 + vehicle_noise(seed + 2) * 4)
		else:
			velocity = tangent * side + normal * (1.2 + vehicle_noise(seed + 1) * 3.5) + forward * (_vehicle.speed * .15 - 2 - vehicle_noise(seed + 2) * 5)
		particle.position = p + tangent * (vehicle_noise(seed + 3) - .5) * ((.2 if kind == RacerEvent.WALL else 2.0))
		particle.velocity = velocity
		particle.gravity = road.up * ((-2 if kind == RacerEvent.PHASE else -10))
		particle.color = color.lerp(vehicle_silver, vehicle_noise(seed + 4) * .5)
		particle.life = .22 + vehicle_noise(seed + 5) * .34
		particle.duration = particle.life
		particle.width = .035 + vehicle_noise(seed + 6) * .07
		particle.length = ((.35 if kind == RacerEvent.WALL else .16)) + vehicle_noise(seed + 7) * .28
		particle.angle = vehicle_noise(seed + 8) * TAU
		particle.spin = (vehicle_noise(seed + 9) - .5) * 8
		particle.handle.set_visible(true)
	if kind != RacerEvent.WALL and kind != RacerEvent.PHASE:
		var pulse = _racer_pulses[_racer_pulse_slot]
		_racer_pulse_slot = (_racer_pulse_slot + 1) % racer_pulse_count
		pulse.position = (p + normal * .045 if kind == RacerEvent.PHASE else p - road.up * (p - road.position).dot(road.up) + road.up * .07)
		pulse.rotation = Quaternion(Vector3.BACK, normal)
		pulse.color = color
		pulse.life = (.55 if kind == RacerEvent.LAP else .34)
		pulse.duration = pulse.life
		pulse.size = 2.0
		pulse.handle.set_visible(true)

func update_racer_particles(dt):
	update_phase_shockwave(dt)
	var facing = camera.basis.get_rotation_quaternion()
	var camera_inverse = camera.basis.inverse()
	for p in _racer_sparks:
		if p.life <= 0:
			continue
		p.life -= dt
		if p.life <= 0:
			p.handle.set_visible(false)
			continue
		p.velocity += p.gravity * dt
		p.position += p.velocity * dt
		p.angle += p.spin * dt
		var fade: float = p.life / p.duration
		var direction = camera_inverse * p.velocity
		var angle: float = atan2(-direction.x, direction.y) + p.angle * .08
		p.handle.set_transform(p.position, facing * Quaternion(Vector3.BACK, angle), Vector3(p.width * (.5 + fade * .5), p.length, 1))
		p.handle.set_color(Color(p.color, minf(1, fade * 2) * .9))
	for p in _racer_pulses:
		if p.life <= 0:
			continue
		p.life -= dt
		if p.life <= 0:
			p.handle.set_visible(false)
			continue
		var age: float = 1 - p.life / p.duration
		var size: float = .5 + (1 - pow(1 - age, 3)) * p.size
		p.handle.set_transform(p.position, p.rotation, Vector3.ONE * size)
		p.handle.set_color(Color(p.color, (1 - age) * (1 - age) * .7))

static func vehicle_noise(value):
	var n: float = sin(value * 127.1 + 311.7) * 43758.5453
	return float((n - floor(n)))

# Native Control HUD
var hud_cyan = Color("00dfff")
var hud_amber = Color("ffb52e")
var hud_alert = Color("f04b40")
var hud_white = Color("f7fbff")
var hud_slate = Color("b4c5d6")
var hud_panel = Color("112d4b")
var _racer_speed_segments = []
var _racer_energy_segments = []
var _racer_phase_cyan = []
var _racer_phase_amber = []
var _racer_speed_lines = []
var _racer_start_lights = []
var _racer_start_frames = []
var _racer_lap_ticks = []
var _racer_hints = []
var _racer_speed_line_layer = null
var _racer_map_progress = null
var _racer_map_marker = null
var _racer_map_pulse = null
var _racer_energy_sweep = null
var _racer_phase_frame = null
var _racer_impact_left = null
var _racer_impact_right = null
var _racer_speed_needle = null
var _racer_map_points = []
var _racer_map_offset = Vector2.ZERO
var _racer_map_scale: float = 0.0
var _racer_hud_speed: float = 0.0
var _racer_hud_energy: float = 35
var _racer_hud_phase_blend: float = 0.0
var _racer_speed_line_visible: int = 0
var _racer_speed_line_tip_length: float = 0.0
class RacerHudHint:
	var parts = []
	var position = Vector2.ZERO
	var backing = null
	var reaction: float = 0.0
	var used: bool = false

func racer_hud_path(points, width, color, order = 16):
	var path = _polyline(points.map(func(p): return MoldPolylinePoint.new(Vector3(p.x, p.y, 0), Color.WHITE)), width)
	return hud.create_polyline(path, MoldStyle.transparent(color), order)

func build_racer_hud():
	racer_hud_path([Vector2(64, 654), Vector2(69, 649), Vector2(74, 654)], 1.7, hud_white)
	racer_hud_path([Vector2(64, 660), Vector2(69, 655), Vector2(74, 660)], 1.7, Color(hud_white, .45))
	for i in range(0, 12):
		var p = Vector2(91 + i * 14, 659)
		ui_shape(MoldShape.rectangle(Vector2(10, 4)), p, Color(hud_panel, .45), 14)
		_racer_speed_segments.append(ui_shape(MoldShape.rectangle(Vector2(10, 4)), p, hud_white, 17))
	_racer_speed_needle = ui_shape(MoldShape.rectangle(Vector2(2, 9)), Vector2(86, 648), hud_white, 18)
	for i in range(0, 8):
		var p = Vector2(1015 + i * 19, 659)
		ui_shape(MoldShape.rectangle(Vector2(14, 4)), p, Color(hud_panel, .45), 14)
		_racer_energy_segments.append(ui_shape(MoldShape.rectangle(Vector2(14, 4)), p, hud_cyan, 17))
	_racer_energy_sweep = ui_shape(MoldShape.rectangle(Vector2(18, 1.5)), Vector2(1015, 668), Color(hud_cyan, 0), 18)
	_racer_phase_frame = ui_shape(MoldShape.disc_rim(15, 1.2), Vector2(1185, 655), Color(hud_cyan, .4), 17)
	for y in [-3, 3]:
		_racer_phase_cyan.append(ui_shape(MoldShape.rectangle(Vector2(14, 2.5)), Vector2(1185, 655 + y), hud_cyan, 19))
	for i in range(0, 3):
		var h = racer_hud_path([Vector2(-3, -4), Vector2(1, 0), Vector2(-3, 4)], 1.7, hud_amber, 19)
		h.set_position(Vector2(1181 + i * 4, 655))
		_racer_phase_amber.append(h)
	build_racer_map()
	_racer_impact_left = ui_shape(MoldShape.rectangle(Vector2(2, 80)), Vector2(28, 360), Color(hud_alert, 0), 22)
	_racer_impact_right = ui_shape(MoldShape.rectangle(Vector2(2, 80)), Vector2(1252, 360), Color(hud_alert, 0), 22)
	for i in range(0, 3):
		_racer_start_frames.append(ui_shape(MoldShape.disc_rim(6, 1), Vector2(616 + i * 24, 242), Color(hud_white, .3), 23))
		_racer_start_lights.append(ui_shape(MoldShape.disc(3.5), Vector2(616 + i * 24, 242), Color(hud_white, .25), 24))
	build_racer_hints()
	build_racer_speed_lines()
	update_racer_hud(0)

func build_racer_map():
	var count: int = 128
	var raw = _array(count + 1, Vector2.ZERO)
	var map_min = Vector2(INF, INF)
	var map_max = -map_min
	for i in range(0, count + 1):
		var p = _track.sample(_track.length * i / count).position
		raw[i] = Vector2(p.x, p.z)
		map_min = map_min.min(raw[i])
		map_max = map_max.max(raw[i])
	var dimensions = map_max - map_min
	var scale: float = minf(124 / maxf(dimensions.x, 1), 78 / maxf(dimensions.y, 1))
	var center = (map_min + map_max) * .5
	var origin = Vector2(126, 96)
	_racer_map_scale = scale
	_racer_map_offset = origin - center * scale
	_racer_map_points = raw.map(func(p): return origin + (p - center) * scale)
	racer_hud_path(_racer_map_points, 5, Color(hud_panel, .3), 13)
	racer_hud_path(_racer_map_points, 1.5, Color(hud_white, .32), 14)
	_racer_map_progress = racer_hud_path(_racer_map_points, 2, Color(hud_white, .85), 15)
	_racer_map_marker = ui_shape(MoldShape.regular_polygon(3, 3.8), _racer_map_points[0], hud_cyan, 18)
	_racer_map_pulse = ui_shape(MoldShape.disc_rim(5, 1), _racer_map_points[0], Color(hud_cyan, 0), 17)
	for i in range(0, 5):
		_racer_lap_ticks.append(ui_shape(MoldShape.disc(1.6), Vector2(102 + i * 12, 151), Color(hud_slate, .3), 16))

func build_racer_hints():
	for i in range(0, 3):
		var hint = _init_object(RacerHudHint.new(), {"position": Vector2(566 + i * 74, 652)})
		hint.backing = ui_shape(MoldShape.rectangle(Vector2(60, 49), .12), hint.position + Vector2(0, -5), Color(hud_panel, .26), 23)
		_racer_hints.append(hint)
	var steering = _racer_hints[0]
	for entry_0 in [[Vector2(-22, 6), -PI / 2], [Vector2(0, 6), PI], [Vector2(22, 6), PI / 2], [Vector2(0, -16), 0]]:
		var p = entry_0[0]
		var rotation = entry_0[1]
		racer_hint_shape(steering, MoldShape.rectangle_rim(Vector2(19, 19), 1.6), p, hud_white)
		racer_hint_path(steering, [Vector2(-3, 1.5), Vector2(0, -1.5), Vector2(3, 1.5)], p, hud_white, rotation)
	var boost = _racer_hints[1]
	racer_hint_shape(boost, MoldShape.rectangle_rim(Vector2(44, 22), 1.6), Vector2(0, 3), hud_white)
	racer_hint_path(boost, [Vector2(-6, 0), Vector2(-6, -3), Vector2(-10, -3), Vector2(0, -11), Vector2(10, -3), Vector2(6, -3), Vector2(6, 0)], Vector2(0, 6), hud_white)
	racer_hint_path(boost, [Vector2(-12, -23), Vector2(-6, -26), Vector2(0, -23), Vector2(6, -26), Vector2(12, -23)], Vector2.ZERO, hud_cyan)
	var phase = _racer_hints[2]
	racer_hint_shape(phase, MoldShape.rectangle_rim(Vector2(24, 24), 1.6), Vector2(0, 3), hud_white)
	racer_hint_shape(phase, MoldShape.rectangle(Vector2(2.5, 14.5)), Vector2(-4.25, 3), hud_cyan)
	racer_hint_shape(phase, MoldShape.rectangle(Vector2(11, 2.5)), Vector2(0, -3), hud_cyan)
	racer_hint_shape(phase, MoldShape.rectangle(Vector2(8.5, 2.5)), Vector2(-1.25, 3), hud_cyan)
	racer_hint_shape(phase, MoldShape.rectangle(Vector2(11, 2.5)), Vector2(0, 9), hud_cyan)
	racer_hint_path(phase, [Vector2(-10, -20), Vector2(0, -20), Vector2(4, -24)], Vector2.ZERO, hud_amber)
	racer_hint_path(phase, [Vector2(10, -27), Vector2(0, -27), Vector2(-4, -23)], Vector2.ZERO, hud_cyan)

func racer_hint_shape(hint, shape, offset, color):
	var h = ui_shape(shape, hint.position + offset * .72, Color(color, .6), 25)
	h.set_scale(Vector2.ONE * .72)
	hint.parts.append([h, offset * .72, color])

func racer_hint_path(hint, points, offset, color, rotation = 0):
	var h = racer_hud_path(points, 1.8, Color(color, .9), 25)
	h.set_rotation(rotation)
	h.set_position(hint.position + offset * .72)
	h.set_scale(Vector2.ONE * .72)
	hint.parts.append([h, offset * .72, color])

func build_racer_speed_lines():
	var canvas = _init_object(CanvasLayer.new(), {"layer": 9})
	add_child(canvas)
	_racer_speed_line_layer = _init_object(MoldUiLayer.new(), {"name": "RacerSpeedLines"})
	canvas.add_child(_racer_speed_line_layer)
	_racer_speed_line_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var path = _polyline([MoldPolylinePoint.new(Vector3(0, 0, 0), Color.WHITE, 0), MoldPolylinePoint.new(Vector3(100, 0, 0), Color.WHITE, 1)], 4.5)
	for i in range(0, 28):
		var h = _racer_speed_line_layer.create_polyline(path, MoldStyle.transparent(hud_white))
		h.set_visible(false)
		_racer_speed_lines.append(h)

func update_racer_hud(dt):
	var smooth: float = 1 - exp(-dt * 9)
	_racer_hud_speed = lerpf(_racer_hud_speed, clampf(_vehicle.speed / 130, 0, 1), smooth)
	_racer_hud_energy = lerpf(_racer_hud_energy, clampf(_vehicle.energy, 0, 100), smooth)
	_racer_hud_phase_blend = lerpf(_racer_hud_phase_blend, _vehicle.phase, 1 - exp(-dt * 17))
	var phase_color = hud_cyan.lerp(hud_amber, _racer_hud_phase_blend)
	var pad: float = clampf(_vehicle.pad_pulse, 0, 1)
	var impact: float = clampf(_vehicle.impact_pulse, 0, 1)
	for i in range(0, _racer_speed_segments.size()):
		var fill: float = clampf(_racer_hud_speed * _racer_speed_segments.size() - i, 0, 1)
		_racer_speed_segments[i].set_color(Color(hud_white.lerp(phase_color, _vehicle.boost_blend * .7), fill * .9))
		_racer_speed_segments[i].set_scale(Vector2(1, 1 + ((0 if reduced_motion else _vehicle.boost_blend * .9))))
	_racer_speed_needle.set_position(Vector2(86 + _racer_hud_speed * 164, 649 - ((0 if reduced_motion else _vehicle.boost_blend * 2))))
	_racer_speed_needle.set_color(Color(hud_white.lerp(phase_color, _vehicle.boost_blend), .5 + _vehicle.boost_blend * .4))
	for i in range(0, _racer_energy_segments.size()):
		var fill: float = clampf(_racer_hud_energy / 100 * _racer_energy_segments.size() - i, 0, 1)
		var shimmer: float = (.8 + .2 * sin(elapsed * 15 - i * .35) if _vehicle.boosting else .9)
		_racer_energy_segments[i].set_color(Color(phase_color.lerp(hud_white, pad * .65), fill * shimmer))
	_racer_energy_sweep.set_position(Vector2(1015 + fposmod(elapsed * 76, 133), 669))
	_racer_energy_sweep.set_color(Color(phase_color, (pad * .7 if reduced_motion else _vehicle.boost_blend * .5 + pad * .7)))
	for i in range(0, _racer_phase_cyan.size()):
		_racer_phase_cyan[i].set_position(Vector2(1185, 652 + i * 6 - _racer_hud_phase_blend * 3))
		_racer_phase_cyan[i].set_color(Color(hud_cyan, 1 - _racer_hud_phase_blend))
	for i in range(0, _racer_phase_amber.size()):
		_racer_phase_amber[i].set_position(Vector2(1181 + i * 4, 655 + (1 - _racer_hud_phase_blend) * 3))
		_racer_phase_amber[i].set_color(Color(hud_amber, _racer_hud_phase_blend))
	_racer_phase_frame.set_color(Color(phase_color, .25 + _vehicle.phase_pulse * .65 + pad * .2))
	_racer_phase_frame.set_scale(Vector2.ONE * (1 + ((0 if reduced_motion else _vehicle.phase_pulse * .35))))
	var progress: float = _vehicle.progress / _track.length
	_racer_map_progress.set_reveal(progress)
	var map_position = _racer_map_offset + Vector2(_vehicle.position.x, _vehicle.position.z) * _racer_map_scale
	_racer_map_marker.set_position(map_position)
	_racer_map_marker.set_rotation(Vector2(_vehicle.frame.forward.x, _vehicle.frame.forward.z).angle() + PI / 2)
	_racer_map_marker.set_color(phase_color)
	_racer_map_pulse.set_position(map_position)
	_racer_map_pulse.set_scale(Vector2.ONE * (1 + (1 - _vehicle.lap_pulse) * 1.6))
	_racer_map_pulse.set_color(Color(phase_color, _vehicle.lap_pulse * .6))
	for i in range(0, _racer_lap_ticks.size()):
		_racer_lap_ticks[i].set_color(Color((hud_white if i < (_vehicle.laps % 6) else hud_slate), (1 if i < (_vehicle.laps % 6) else .3)))
	_racer_impact_left.set_color(Color(hud_alert, impact * .7))
	_racer_impact_right.set_color(Color(hud_alert, impact * .7))
	for i in range(0, _racer_start_lights.size()):
		var fade: float = clampf((1.9 - _vehicle.sim_time) * 2.5, 0, 1)
		var light = (hud_white if _vehicle.sim_time > 1.5 else (hud_alert if _vehicle.sim_time > i * .5 else hud_slate))
		_racer_start_lights[i].set_color(Color(light, fade * ((1 if _vehicle.sim_time > i * .5 else .3))))
		_racer_start_frames[i].set_color(Color(hud_white, fade * .25))
		_racer_start_lights[i].set_scale(Vector2.ONE * (1 + ((0 if reduced_motion else clampf(1 - abs(_vehicle.sim_time - i * .5) * 6, 0, 1) * .4))))
	update_racer_hints(dt, phase_color)
	update_racer_speed_lines(phase_color)

func update_racer_hints(dt, phase_color):
	for i in range(0, _racer_hints.size()):
		var expiry: float = clampf((5 - _vehicle.sim_time) / 1.25, 0, 1)
		var active: bool = (Input.is_action_pressed("racer_left") or Input.is_action_pressed("racer_right") or Input.is_action_pressed("racer_accelerate") or Input.is_action_pressed("racer_brake") if i == 0 else (_vehicle.boosting if i == 1 else (_vehicle.phase_pulse > .7 if i == 2 else false)))
		var hint = _racer_hints[i]
		if active:
			hint.used = true
			hint.reaction = 1
		hint.reaction = move_toward(hint.reaction, 0, dt * 2)
		var opacity: float = expiry * ((.12 + hint.reaction * .65 if hint.used else .65))
		hint.backing.set_position(hint.position + Vector2(0, -5 + (1 - expiry) * 10))
		hint.backing.set_color(Color(hud_panel, expiry * ((.08 + hint.reaction * .2 if hint.used else .26))))
		hint.backing.set_visible(expiry > .002)
		for entry_1 in hint.parts:
			var handle = entry_1[0]
			var offset = entry_1[1]
			var color = entry_1[2]
			handle.set_position(hint.position + offset + Vector2(0, (1 - expiry) * 10))
			handle.set_color(Color(color.lerp(phase_color, hint.reaction * .8), opacity))
			handle.set_visible(opacity > .002)

func update_racer_speed_lines(phase_color):
	var half_size = get_viewport().get_visible_rect().size * .5
	var ui_scale: float = minf(half_size.x / 640, half_size.y / 360)
	var amount: float = clampf((_vehicle.speed - 58.5) / (130 - 58.5), 0, 1)
	_racer_speed_line_visible = 0
	_racer_speed_line_tip_length = 0
	for i in range(0, _racer_speed_lines.size()):
		var h = _racer_speed_lines[i]
		var visible: bool = amount > .004 and not reduced_motion
		h.set_visible(visible)
		if not visible:
			continue
		_racer_speed_line_visible += 1
		var angle: float = TAU * (i + .37) / _racer_speed_lines.size()
		var direction = Vector2(cos(angle), sin(angle))
		var edge: float = minf(half_size.x / maxf(abs(direction.x), .001), half_size.y / maxf(abs(direction.y), .001))
		var phase: float = fposmod(elapsed * (1.8 + i % 3 * .13) + i * .618, 1)
		var tip: float = (28 + 75 * (1 - phase)) * amount * ui_scale
		var full_length: float = maxf(tip * 3, 180 * ui_scale)
		h.set_transform(half_size + direction * (edge - tip), angle, Vector2(full_length / 100, (.8 + i % 3 * .2) * ui_scale))
		h.set_color(Color(hud_white.lerp(phase_color, .17), (.12 + sin(phase * PI) * .55) * amount * (.7 + _vehicle.boost_blend * .3)))
		_racer_speed_line_tip_length = maxf(_racer_speed_line_tip_length, tip)
