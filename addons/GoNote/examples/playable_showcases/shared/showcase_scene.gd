extends Node3D
## Common lifecycle, geometric chrome, bounded effects and deterministic capture.
## Every visible surface is submitted through Mold; input remains native.

const INK := Color("091f33")
const PALE := Color("f1faf8")
const ICE := Color("27dae5")
const GOLD := Color("ffc65a")
const RUST := Color("ff684a")
const FLAT := Quaternion(Vector3.RIGHT, -PI * 0.5)
var world: MoldRuntimeInstance
var camera: Camera3D
var hud: MoldUiLayer
var backdrop: MoldHandle
var elapsed := 0.0
var particle_scale := 1.0
var demo_mode := false
var reduced_motion := false
var paused := false
var _fx: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _fx_index := 0
var _ring_index := 0
var _rng := RandomNumberGenerator.new()
var _buttons: Array[Dictionary] = []
var _pause_shade: MoldUiHandle
var _pause_glyphs: Array[MoldUiHandle] = []
var _intro: MoldUiHandle
var _capture_path := ""
var _frame_limit := 0
var _frame := 0
var _finishing := false
var _hud_scale := 1.0
var _hud_offset := Vector2.ZERO

func _ready() -> void:
	_rng.seed = 73019
	for argument in OS.get_cmdline_user_args():
		if argument == "--showcase-demo": demo_mode = true
		elif argument.begins_with("--showcase-capture="): _capture_path = argument.get_slice("=", 1)
		elif argument.begins_with("--showcase-frames="): _frame_limit = int(argument.get_slice("=", 1))
		elif argument == "--showcase-reduced-motion": reduced_motion = true
	var settings := MoldWorldSettings.new()
	settings.capacity = 10000
	settings.retained_unused_mesh_count = 48
	settings.culling_bounds_padding = 2.0
	configure_world(settings)
	world = MoldRuntime.create_instance(self, settings)
	world.performance_metrics.enabled = true
	camera = Camera3D.new()
	camera.near = 0.05
	camera.far = 2000.0
	add_child(camera)
	camera.current = true
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	hud = MoldUiLayer.new()
	layer.add_child(hud)
	backdrop = add_gradient(MoldShape.sphere(800.0, MoldShape.Detail.LOW), Vector3.ZERO, Color("081e33"), Color("103554"))
	_prepare_effects()
	build_scene()
	_build_chrome()
	_layout()
	get_viewport().size_changed.connect(_layout)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("MOLD_SHOWCASE_READY ", scene_file_path)

func build_scene() -> void: pass
func configure_world(_settings:MoldWorldSettings)->void:pass
func update_scene(_delta: float) -> void: pass
func scene_input(_event: InputEvent) -> void: pass
func scene_pause_changed(_value: bool) -> void: pass

func get_rendering_state() -> Dictionary:
	var stats:=world.statistics
	return {"active_molds":stats.active_mold_count,"batches":stats.batch_count,"cached_meshes":stats.cached_mesh_count,"mesh_cache_misses":stats.mesh_cache_misses}

func get_runtime_cpu_ms()->float:
	return world.performance_metrics.render_cpu_milliseconds

func _process(delta: float) -> void:
	if _finishing: return
	var dt := 1.0 / 60.0 if _frame_limit > 0 else minf(delta, 0.05)
	if not paused:
		elapsed += dt
		update_scene(dt)
		_update_effects(dt)
	_update_chrome(dt)
	_frame += 1
	if _frame_limit > 0 and _frame >= _frame_limit:
		_finishing = true
		_finish_capture.call_deferred()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_set_paused(not paused)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		_set_paused(not paused)
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		var point := hud_point(event.position)
		for button in _buttons:
			if point.distance_to(button.pos) < 23.0:
				button.punch = 1.0
				get_viewport().set_input_as_handled()
				_run_button(button.action)
				return
	if not paused: scene_input(event)

func _notification(what: int) -> void:
	if _frame_limit > 0: return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(hud):
		_set_paused(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and is_instance_valid(hud):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _set_paused(value: bool) -> void:
	if paused == value: return
	paused = value
	scene_pause_changed(value)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _run_button(action: String) -> void:
	match action:
		"pause": _set_paused(not paused)
		"reset": get_tree().reload_current_scene()

func hud_point(point: Vector2) -> Vector2:
	return (point - _hud_offset) / _hud_scale

func _layout() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	_hud_scale = minf(viewport_size.x / 1280.0, viewport_size.y / 720.0)
	_hud_offset = (viewport_size - Vector2(1280, 720) * _hud_scale) * 0.5
	hud.scale = Vector2.ONE * _hud_scale
	hud.position = _hud_offset

func add_shape(desc: MoldShape, pos: Vector3, color: Color, rotation := Quaternion.IDENTITY) -> MoldHandle:
	var style := MoldStyle.transparent(color) if color.a < 0.999 else MoldStyle.opaque(color)
	return world.create_transformed(desc, pos, rotation, Vector3.ONE, style)

func add_gradient(desc: MoldShape, pos: Vector3, negative: Color, positive: Color, rotation := Quaternion.IDENTITY) -> MoldHandle:
	return world.create_transformed(desc, pos, rotation, Vector3.ONE, MoldStyle.dual_directional(negative, positive))

func add_shadow(pos: Vector3, size: Vector2, alpha := 0.18) -> MoldHandle:
	return world.create_transformed(MoldShape.ellipse(size), pos, FLAT, Vector3.ONE,
		MoldStyle.dual_radial_bounds(Color(0.08, 0.12, 0.17, alpha), Color(0.08, 0.12, 0.17, 0.0), MoldStyle.BlendMode.TRANSPARENT))

func add_line(a: Vector3, b: Vector3, width: float, color: Color) -> MoldHandle:
	return add_shape(MoldShape.line_3d(a, b, width, 0.0, MoldShape.Detail.LOW), Vector3.ZERO, color)

func ui_shape(desc: MoldShape, pos: Vector2, color: Color, order := 0) -> MoldUiHandle:
	var handle := hud.create(desc, MoldStyle.transparent(color), order)
	handle.set_position(pos)
	return handle

func _prepare_effects() -> void:
	for i in 192:
		var h := add_shape(MoldShape.cuboid(Vector3(0.075, 0.075, 0.22), 0.02, MoldShape.Detail.LOW), Vector3.ZERO, Color(1, 1, 1, 0.9))
		h.set_visible(false)
		_fx.append({"h":h, "life":0.0, "total":1.0, "pos":Vector3.ZERO, "vel":Vector3.ZERO, "color":PALE, "spin":0.0})
	for i in 20:
		var h := add_shape(MoldShape.disc_rim(1.0, 0.035), Vector3.ZERO, Color(1, 1, 1, 0.7), FLAT)
		h.set_visible(false)
		_rings.append({"h":h, "life":0.0, "total":0.65, "radius":1.0, "color":PALE})

func burst(pos: Vector3, direction: Vector3, color: Color, strength := 1.0) -> void:
	for i in clampi(int(10 * strength), 5, 24):
		var particle := _fx[_fx_index]
		_fx_index = (_fx_index + 1) % _fx.size()
		particle.pos = pos
		particle.vel = (Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.2, 1.6), _rng.randf_range(-1, 1)) + direction * 1.7) * _rng.randf_range(1.2, 3.5) * strength
		particle.total = _rng.randf_range(0.25, 0.6)
		particle.life = particle.total
		particle.color = color
		particle.spin = _rng.randf_range(-PI, PI)
		particle.h.set_position(pos)
		particle.h.set_scale(Vector3.ONE * particle_scale)
		particle.h.set_color(color)
		particle.h.set_visible(true)

func ring_fx(pos: Vector3, color: Color, size := 1.0) -> void:
	var effect := _rings[_ring_index]
	_ring_index = (_ring_index + 1) % _rings.size()
	effect.life = effect.total
	effect.color = color
	effect.radius = size
	effect.h.set_position(pos)
	effect.h.set_color(color)
	effect.h.set_visible(true)
	effect.h.set_scale(Vector3.ONE * 0.05)

func _update_effects(delta: float) -> void:
	for p in _fx:
		if p.life <= 0: continue
		p.life -= delta
		if p.life <= 0:
			p.h.set_visible(false)
			continue
		p.vel.y -= delta * 5.0 * particle_scale
		p.pos += p.vel * delta
		var t: float = p.life / p.total
		p.h.set_transform(p.pos, Quaternion(Vector3.UP, p.spin + elapsed * 5.0), Vector3.ONE * (0.4 + t) * particle_scale)
		p.h.set_color(Color(p.color, t))
	for r in _rings:
		if r.life <= 0: continue
		r.life -= delta
		if r.life <= 0:
			r.h.set_visible(false)
			continue
		var t: float = 1.0 - r.life / r.total
		r.h.set_scale(Vector3.ONE * (0.1 + (1.0 - pow(1.0 - t, 3)) * r.radius))
		r.h.set_color(Color(r.color, (1.0 - t) * 0.65))

func _build_chrome() -> void:
	_pause_shade = ui_shape(MoldShape.rectangle(Vector2(4000, 2400)), Vector2(640, 360), Color(0.035, 0.05, 0.08, 0), 900)
	for x in [-15.0, 15.0]:
		var h := ui_shape(MoldShape.rectangle(Vector2(10, 50), 0.6), Vector2(640 + x, 350), PALE, 910)
		h.set_visible(false)
		_pause_glyphs.append(h)
	for i in 2:
		var pos := Vector2(1160 + i * 48, 40)
		var bg := ui_shape(MoldShape.disc(19), pos, Color(Color("102c43"),0.9), 920)
		var rim := ui_shape(MoldShape.disc_rim(20, 1.2), pos, Color(ICE,0.5), 922)
		var action: String = ["reset", "pause"][i]
		_buttons.append({"pos":pos, "bg":bg, "rim":rim, "action":action, "punch":0.0})
		match action:
			"reset":
				rotation_icon(pos, 8, 923)
			"pause":
				for x in [-3.0, 3.0]: ui_shape(MoldShape.rectangle(Vector2(2.5, 12), 1), pos + Vector2(x, 0), PALE, 923)
	_intro = ui_shape(MoldShape.rectangle(Vector2(4000, 2400)), Vector2(640, 360), INK, 1100)

func _update_chrome(delta: float) -> void:
	var point := hud_point(get_viewport().get_mouse_position())
	var cursor_visible := not demo_mode and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	for b in _buttons:
		b.punch = move_toward(b.punch, 0.0, delta * 6)
		var active: bool = (b.action == "pause" and paused)
		var hover := point.distance_to(b.pos) < 23 and cursor_visible
		b.rim.set_color(Color(GOLD if active else ICE, 1.0 if hover or active else 0.5))
		b.bg.set_scale(Vector2.ONE * (1.08 if hover else 1.0) * (1.0 - b.punch * 0.1))
	_pause_shade.set_color(Color(0.035, 0.05, 0.08, 0.72 if paused else 0.0))
	for h in _pause_glyphs: h.set_visible(paused)
	_intro.set_color(Color(INK, maxf(0, 1.0 - _frame / 24.0)))
	if _frame == 25: _intro.set_visible(false)

func _finish_capture() -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		if not _capture_path.is_empty():
			var image := get_viewport().get_texture().get_image()
			var result := image.save_png(_capture_path)
			print("MOLD_SHOWCASE_CAPTURE ", _capture_path, " status=", result)
	print("MOLD_SHOWCASE_COMPLETE scene=", scene_file_path, " frames=", _frame)
	get_tree().quit()

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if world: world.dispose()

func rotation_icon(pos: Vector2, radius: float, order := 0) -> void:
	# Mold arcs measure from +Y toward +X; leave the top-right quadrant open.
	ui_shape(MoldShape.disc_rim(radius, 2, PI, PI * 1.5), pos, PALE, order)
	var arrow := ui_shape(MoldShape.regular_polygon(3, 4), pos + Vector2(0, -radius), PALE, order)
	arrow.set_rotation(-PI * .5)

# Native scene geometry binds to the same owned renderer as procedural effects.
func authored_node(path: String) -> Node3D:
	return get_node("Geometry/" + path)

func authored_children(path: String) -> Array[String]:
	var result: Array[String] = []
	for child in authored_node(path).get_children():
		if child is Node3D: result.append(path + "/" + child.name)
	return result

func authored_position(path: String) -> Vector3: return authored_node(path).global_position
func authored_rotation(path: String) -> Quaternion: return authored_node(path).global_basis.get_rotation_quaternion()
func authored_shape(path: String) -> MoldShape: return authored_node(path).shape.to_shape()
func authored_handle(path: String) -> MoldHandle: return authored_node(path).handle
func authored_bounds(path: String) -> AABB:
	var node := authored_node(path)
	var size: Vector3 = node.shape.size_3d if node is MoldPrimitive3D else node.get_meta("bounds_size")
	return node.global_transform * AABB(-size * .5, size)

func authored_obstacles(path: String) -> Array[String]:
	var result: Array[String] = []
	for child in authored_children(path):
		if authored_node(child).has_meta("bounds_size"): result.append(child)
		result.append_array(authored_obstacles(child))
	return result

func bind_geometry(path: String, reflections = null) -> void:
	_bind_geometry_node(authored_node(path), reflections)

var _authored_materials: Dictionary = {}

func _bind_geometry_node(node: Node, reflections) -> void:
	if node is MoldPrimitive3D:
		var material: MoldMaterialHandle
		if node.style.custom_material:
			if not _authored_materials.has(node.style.custom_material):
				_authored_materials[node.style.custom_material] = world.register_material(node.style.custom_material)
			material = _authored_materials[node.style.custom_material]
		node.bind_runtime(world, material)
		if reflections and node.get_meta("reflected", false):
			var style: MoldStyle = MoldStyle.opaque(node.style.color) if node.style.mode == MoldStyle.BlendMode.CUSTOM else node.style.to_style()
			reflections.register_shape(node.handle, node.shape.to_shape(), style, node.global_position, node.global_basis.get_rotation_quaternion(), node.global_basis.get_scale())
			reflections.set_visible(node.handle, node.is_visible_in_tree())
	for child in node.get_children(): _bind_geometry_node(child, reflections)
