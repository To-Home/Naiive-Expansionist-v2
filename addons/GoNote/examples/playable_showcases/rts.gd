extends "res://examples/playable_showcases/shared/showcase_scene.gd"
## A text-free, entirely Mold-rendered formation playground.
## Navigation and selection are ordinary gameplay code, independent of Mold.

## Four colored primitives stay readable against the navy deck; white rings mark selection.
const ReflectionPass = preload("res://examples/playable_showcases/shared/planar_reflections.gd")
const REFLECTION_PLANE := -.06

const WHITE := Color("f0faf8")
const AMBER := Color("ffbf45")
const SLATE := Color("304d65")
const DARK := Color("102938")
const BEACON := Color("43b6cb")
const MAX_ORDERS := 4
const UNIT_SPACING := 1.65
const UNIT_COLORS: Array[Color] = [Color("27dae5"), Color("ff735d"), Color("ffd05b"), Color("ad8cf5")]
const UNIT_HALF_HEIGHTS: Array[float] = [.62, .54, .71, .775]

var _reflections
var _units: Array[Dictionary] = []
var _buildings: Array[Rect2] = []
var _building_occluders: Array[AABB] = []
var _nav := AStarGrid2D.new()
var _selection: Array[int] = []
var _focus := Vector3(0, 0, 0)
var _zoom := 39.0
var _zoom_target := 39.0
var _left_down := false
var _box_start := Vector2.ZERO
var _box_end := Vector2.ZERO
var _box_shift := false
var _right_down := false
var _right_start := Vector2.ZERO
var _command_center := Vector3.ZERO
var _command_facing := 0.0
var _queued_command := false
var _formation := 0
var _drag_fill: MoldUiHandle
var _drag_corners: Array[MoldUiHandle] = []
var _tray: Array[MoldUiHandle] = []
var _unit_icons: Array[Dictionary] = []
var _formation_icons: Array[Dictionary] = []
var _hint: Array[MoldUiHandle] = []
var _hint_alpha := 1.0
var _tray_open := 0.0
var _ghosts: Array[MoldHandle] = []
var _ghost_rims: Array[MoldHandle] = []
var _preview_slots: Array[Vector3] = []
var _preview_valid := false
var _destination_timer := 0.0
var _route: MoldHandle
var _route_age := 99.0
var _route_marker: MoldHandle
var _route_points: Array[Vector3] = []
var _route_length := 0.0
var _selection_done := false
var _command_done := false
var _demo_phase := -1
var _arrival_cooldown := 0.0
var _mouse_ground := Vector3.ZERO
var _hovered := -1
var _pad_rims: Array[MoldHandle] = []


func configure_world(settings: MoldWorldSettings) -> void:
	# Solid reflection readers write depth, so they remain correctly occluded
	# with batch ordering and do not exhaust Compatibility's instance uniforms.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		settings.transparent_ordering_mode = MoldWorldSettings.TransparentOrderingMode.BATCHED


func build_scene() -> void:
	_reflections = ReflectionPass.new(world, REFLECTION_PLANE, 1, .52)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = _zoom
	_update_camera()
	_build_field()
	_build_navigation()
	for i in 12:
		_build_unit(i, Vector3((i % 4 - 1.5) * 1.95, 0, 9.0 + floori(float(i) / 4.0) * 2.0))
	_build_interface()
	for i in 12:
		var ghost := world.create(MoldShape.cuboid(Vector3(1.12, .22, 1.15), .15), MoldStyle.transparent(Color(ICE, .25)))
		ghost.set_visible(false)
		_ghosts.append(ghost)
		var rim := add_shape(MoldShape.disc_rim(.77, .055), Vector3.ZERO, ICE, FLAT)
		rim.set_visible(false)
		_ghost_rims.append(rim)
	_route_marker = add_shape(MoldShape.regular_polygon(3, .17), Vector3.ZERO, AMBER, FLAT)
	_route_marker.set_visible(false)
	_set_selection([])


func _build_field() -> void:
	bind_geometry("Field", _reflections)
	_buildings.clear()
	for child in authored_children("Field"):
		if "/Building" in child:
			var box := authored_bounds(child + "/Foundation")
			var body := authored_bounds(child + "/Body")
			_building_occluders.append(AABB(Vector3(box.position.x,0,box.position.z),Vector3(box.size.x,body.end.y,box.size.z)))
			_buildings.append(Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z)))
		if "/PadRim" in child: _pad_rims.append(authored_handle(child))


func _reflect_shape(shape: MoldShape, position: Vector3, color: Color, rotation := Quaternion.IDENTITY) -> MoldHandle:
	var source := add_shape(shape, position, color, rotation)
	if not shape.is_2d:
		_reflections.register_shape(source, shape, MoldStyle.opaque(color), position, rotation)
	return source


func _reflect_gradient(shape: MoldShape, position: Vector3, negative: Color, positive: Color, rotation := Quaternion.IDENTITY) -> MoldHandle:
	var source := add_gradient(shape, position, negative, positive, rotation)
	_reflections.register_shape(source, shape, MoldStyle.dual_directional(negative, positive), position, rotation)
	return source


func get_reflection_state() -> Dictionary:
	return _reflections.get_state()


func set_reflection_enabled(enabled: bool) -> void:
	_reflections.set_enabled(enabled)


func set_reflection_reader_reference(reference: int) -> void:
	_reflections.set_reader_reference(reference)


func _build_navigation() -> void:
	_nav.region = Rect2i(-26, -20, 53, 41)
	_nav.cell_size = Vector2.ONE
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_nav.update()
	for x in range(-26, 27):
		for z in range(-20, 21):
			for rect in _buildings:
				if rect.grow(1.1).has_point(Vector2(x, z)):
					_nav.set_point_solid(Vector2i(x, z))
					break


func _unit_shape(unit_type: int) -> MoldShape:
	match unit_type:
		0: return MoldShape.sphere(.62)
		1: return MoldShape.cuboid(Vector3.ONE * 1.08, .055)
		2: return MoldShape.cone(.65, 1.42)
		_: return MoldShape.capsule(.4, 1.55)


func _unit_icon_shape(unit_type: int) -> MoldShape:
	match unit_type:
		0: return MoldShape.disc(8.5)
		1: return MoldShape.rectangle(Vector2(17, 17), .055)
		2: return MoldShape.regular_polygon(3, 11)
		_: return MoldShape.rectangle(Vector2(11, 21), 1.0)


func _build_unit(index: int, position: Vector3) -> void:
	var unit_type := index % UNIT_COLORS.size()
	var color := UNIT_COLORS[unit_type]
	var shape := _unit_shape(unit_type)
	var unit: Dictionary = {"position": position, "velocity": Vector3.ZERO, "yaw": 0.0, "orders": [], "path": [], "type": unit_type, "shape": shape, "color": color, "selected": 0.0, "arrival": 0.0, "distance": 0.0, "stuck": 0.0}
	# Each unit is exactly one visible 3D body. Rings and shadows are state feedback.
	unit.body = _reflect_gradient(shape, position, color.darkened(.23), color)
	unit.rim = world.create_transformed(MoldShape.disc_rim(.9, .065, .12, TAU - .24), position + Vector3(0, .06, 0), FLAT, Vector3.ONE, MoldStyle.transparent(WHITE), _reflections.overlay_state(0))
	unit.rim.set_visible(false)
	unit.shadow = add_shadow(position, Vector2(1.65, 1.7), .25)
	# A matching silhouette only appears through an occluding building when selected.
	unit.occlusion = world.create(shape, MoldStyle.transparent(Color(color, .3)),
		MoldRenderState.new(1, 0, MoldRenderState.DepthTest.GREATER, MoldRenderState.DepthWrite.DISABLED))
	unit.occlusion.set_visible(false)
	_units.append(unit)
	_pose_unit(index)


func _build_interface() -> void:
	_tray.append(ui_shape(MoldShape.rectangle(Vector2(568, 52), .2), Vector2(640, 655), Color(DARK, .32), 10))
	for i in 12:
		var center := Vector2(390 + i * 30, 653)
		var icon: Dictionary = {"position": center, "emphasis": 0.0, "parts": []}
		icon.rim = ui_shape(MoldShape.rectangle(Vector2(16, 1.5)), center, Color(ICE, .15), 13)
		var unit_type: int = _units[i].type
		var silhouette := ui_shape(_unit_icon_shape(unit_type), center, _units[i].color, 14)
		silhouette.set_scale(Vector2.ONE * .75)
		if unit_type == 2: silhouette.set_rotation(PI)
		icon.parts.append(silhouette)
		_unit_icons.append(icon)
	for mode in 3:
		var center := Vector2(794 + mode * 50, 655)
		var icon: Dictionary = {"position": center, "emphasis": 0.0, "dots": []}
		icon.rim = ui_shape(MoldShape.disc_rim(19, 1), center, ICE, 13)
		for j in 5:
			var p := _formation_offset(j, 5, mode) * 4.5
			icon.dots.append(ui_shape(MoldShape.disc(1.8), center + p, WHITE, 14))
		_formation_icons.append(icon)
	_drag_fill = ui_shape(MoldShape.rectangle(Vector2.ONE), Vector2.ZERO, Color(ICE, .035), 4)
	_drag_fill.set_visible(false)
	for i in 8:
		var part := ui_shape(MoldShape.rectangle(Vector2(12, 1.2)), Vector2.ZERO, ICE, 5)
		part.set_visible(false)
		_drag_corners.append(part)
	# One small mouse gesture: left press selects, then right press commands.
	_hint.append(ui_shape(MoldShape.rectangle_rim(Vector2(21, 29), 1, .45), Vector2(81, 655), Color(WHITE, .7), 12))
	_hint.append(ui_shape(MoldShape.rectangle(Vector2(6, 9), .25), Vector2(76, 649), ICE, 13))
	_hint.append(ui_shape(MoldShape.rectangle(Vector2(6, 9), .25), Vector2(86, 649), AMBER, 13))
	for j in 3:
		_hint.append(ui_shape(MoldShape.disc(1.7), Vector2(108 + j * 8, 655), ICE, 12))
	_hint.append(ui_shape(MoldShape.regular_polygon(3, 4), Vector2(141, 655), AMBER, 12))


func scene_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.pressed and mouse.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom_target = clampf(_zoom_target + (-3.0 if mouse.button_index == MOUSE_BUTTON_WHEEL_UP else 3.0), 24, 52)
			return
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			if mouse.pressed:
				if _interface_click(hud_point(mouse.position), mouse.shift_pressed):
					return
				_left_down = true
				_box_start = mouse.position
				_box_end = mouse.position
				_box_shift = mouse.shift_pressed
			elif _left_down:
				_finish_selection(mouse.position)
				_left_down = false
		if mouse.button_index == MOUSE_BUTTON_RIGHT and not _selection.is_empty():
			if mouse.pressed:
				_right_down = true
				_right_start = mouse.position
				_command_center = _ground_point(mouse.position)
				_command_facing = _group_facing(_command_center)
				_queued_command = mouse.shift_pressed
				_update_preview()
			elif _right_down:
				_right_down = false
				_issue_command(_command_center, _command_facing, _queued_command)
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _left_down:
			_box_end = motion.position
		if _right_down:
			var displacement := _ground_point(motion.position) - _command_center
			if motion.position.distance_to(_right_start) > 9.0 and displacement.length() > .2:
				_command_facing = atan2(-displacement.x, -displacement.z)
			_update_preview()
		if motion.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			var right := camera.global_basis.x
			var forward := Vector3(camera.global_basis.z.x, 0, camera.global_basis.z.z).normalized()
			_focus -= (right * motion.relative.x + forward * motion.relative.y) * _zoom / get_viewport().get_visible_rect().size.y
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_left_down = false
			_right_down = false
			_set_selection([])
		elif event.keycode == KEY_SPACE:
			var everyone: Array[int] = []
			for i in _units.size(): everyone.append(i)
			_set_selection(everyone)


func scene_pause_changed(value: bool) -> void:
	if not value: return
	_left_down = false
	_right_down = false
	_destination_timer = 0.0
	if _drag_fill != null: _drag_fill.set_visible(false)
	for item in _drag_corners: item.set_visible(false)
	for item in _ghosts: item.set_visible(false)
	for item in _ghost_rims: item.set_visible(false)


func update_scene(delta: float) -> void:
	var pan := Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)), float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if pan.length_squared() > 0:
		var forward := Vector3(camera.global_basis.z.x, 0, camera.global_basis.z.z).normalized()
		_focus += (camera.global_basis.x * pan.x + forward * pan.y).normalized() * delta * 14
	_focus.x = clampf(_focus.x, -15, 15)
	_focus.z = clampf(_focus.z, -12, 12)
	_zoom = lerpf(_zoom, _zoom_target, 1.0 - exp(-delta * 12))
	_update_camera()
	_arrival_cooldown = maxf(0, _arrival_cooldown - delta)
	_mouse_ground = _ground_point(get_viewport().get_mouse_position())
	_hovered = _pick_unit(get_viewport().get_mouse_position()) if not _left_down and not _right_down else -1
	for i in _units.size():
		_move_unit(i, delta)
		_pose_unit(i)
	_update_interface(delta)
	_update_route(delta)
	if _right_down:
		_show_ghosts(_preview_slots, true)
	elif _destination_timer > 0:
		_destination_timer -= delta
		_show_ghosts(_preview_slots, false)
	else:
		for h in _ghosts: h.set_visible(false)
		for h in _ghost_rims: h.set_visible(false)
	for i in _pad_rims.size():
		_pad_rims[i].set_rotation(Quaternion(Vector3.UP, elapsed * .055 + i * .6) * FLAT)
	if demo_mode:
		_run_demo()


func _update_camera() -> void:
	camera.size = _zoom
	camera.position = _focus + Vector3(23, 34, 30)
	camera.look_at(_focus, Vector3.UP)


func _ground_point(screen: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(screen)
	var direction := camera.project_ray_normal(screen)
	if absf(direction.y) < .001: return _focus
	return origin + direction * (-origin.y / direction.y)


func _pick_unit(screen: Vector2) -> int:
	var best := -1
	var best_distance := 900.0
	for i in _units.size():
		var p: Vector3 = _units[i].position + Vector3(0, .65, 0)
		if camera.is_position_behind(p): continue
		var center := camera.unproject_position(p)
		var radius := maxf(15.0, camera.unproject_position(p + camera.global_basis.x * .85).distance_to(center))
		var distance := center.distance_to(screen)
		if distance < radius and distance < best_distance:
			best = i
			best_distance = distance
	return best


func _finish_selection(screen: Vector2) -> void:
	var chosen: Array[int] = []
	if _box_shift: chosen.assign(_selection)
	if screen.distance_to(_box_start) < 7:
		var hit := _pick_unit(screen)
		if hit >= 0:
			if _box_shift and chosen.has(hit): chosen.erase(hit)
			elif not chosen.has(hit): chosen.append(hit)
	else:
		var rect := Rect2(_box_start, screen - _box_start).abs()
		for i in _units.size():
			var p: Vector3 = _units[i].position + Vector3(0, .6, 0)
			if not camera.is_position_behind(p) and rect.has_point(camera.unproject_position(p)) and not chosen.has(i): chosen.append(i)
	_set_selection(chosen)


func _set_selection(chosen: Array[int]) -> void:
	_selection = chosen
	_selection.sort()
	if not chosen.is_empty():
		_selection_done = true


func _interface_click(p: Vector2, additive: bool) -> bool:
	if _tray_open < .1: return false
	p -= Vector2(0, 0 if reduced_motion else (1 - _tray_open) * (1 - _tray_open) * 18)
	for i in _unit_icons.size():
		if Rect2(_unit_icons[i].position - Vector2(15, 23), Vector2(30, 46)).has_point(p):
			var chosen: Array[int] = []
			if additive: chosen.assign(_selection)
			if chosen.has(i): chosen.erase(i)
			else: chosen.append(i)
			_set_selection(chosen)
			return true
	for mode in 3:
		if Rect2(_formation_icons[mode].position - Vector2(24, 25), Vector2(48, 50)).has_point(p):
			_formation = mode
			if _right_down: _update_preview()
			return true
	return Rect2(356, 629, 568, 52).has_point(p)


func _group_facing(target: Vector3) -> float:
	var center := Vector3.ZERO
	for i in _selection: center += _units[i].position
	center /= maxf(1, _selection.size())
	var direction := target - center
	return atan2(-direction.x, -direction.z)


func _formation_offset(index: int, count: int, mode: int) -> Vector2:
	if mode == 0:
		var columns := mini(6, count)
		return Vector2((index % columns - (columns - 1) * .5) * UNIT_SPACING, floori(float(index) / columns) * UNIT_SPACING)
	if mode == 1:
		if index == 0: return Vector2.ZERO
		var rank := ceili(index * .5)
		return Vector2((-1.0 if index % 2 else 1.0) * rank * 1.25, rank * 1.25)
	var columns := ceili(sqrt(float(count)))
	return Vector2((index % columns - (columns - 1) * .5) * UNIT_SPACING, (floori(float(index) / columns) - floorf(float(count - 1) / columns) * .5) * UNIT_SPACING)


func _formation_slots(center: Vector3, facing: float) -> Array[Vector3]:
	var slots: Array[Vector3] = []
	var used: Array[Vector2i] = []
	for j in _selection.size():
		var offset := _formation_offset(j, _selection.size(), _formation)
		var candidate := center + Quaternion(Vector3.UP, facing) * Vector3(offset.x, 0, offset.y)
		var cell := _nearest_cell(candidate, used)
		if not _valid_cell(cell): return []
		used.append(cell)
		# Retain precise locations when clear and safely separated from earlier slots.
		var point := Vector3(cell.x, 0, cell.y)
		if _point_clear(candidate):
			point = candidate
			for previous in slots:
				if previous.distance_to(point) < 1.4:
					point = Vector3(cell.x, 0, cell.y)
					break
		for previous in slots:
			if previous.distance_to(point) < 1.2:
				# Search farther for a genuinely separated final footprint.
				for dz in range(-5, 6):
					for dx in range(-5, 6):
						var test := point + Vector3(dx, 0, dz)
						var free := _point_clear(test)
						for p in slots:
							if p.distance_to(test) < 1.4: free = false
						if free:
							point = test
							break
					if point.distance_to(previous) >= 1.2: break
		slots.append(point)
	return slots


func _valid_cell(cell: Vector2i) -> bool:
	return _nav.region.has_point(cell) and not _nav.is_point_solid(cell)


func _nearest_cell(point: Vector3, used: Array[Vector2i] = []) -> Vector2i:
	var origin := Vector2i(clampi(roundi(point.x), -25, 25), clampi(roundi(point.z), -19, 19))
	var best := Vector2i(999, 999)
	var score := INF
	for z in range(-5, 6):
		for x in range(-5, 6):
			var cell := origin + Vector2i(x, z)
			if not _valid_cell(cell) or used.has(cell): continue
			var d := Vector2(cell.x, cell.y).distance_squared_to(Vector2(point.x, point.z))
			if d < score:
				score = d
				best = cell
	return best


func _point_clear(p: Vector3) -> bool:
	if absf(p.x) > 25.4 or absf(p.z) > 19.4: return false
	for rect in _buildings:
		if rect.grow(.82).has_point(Vector2(p.x, p.z)): return false
	return true


func _path_to(from: Vector3, destination: Vector3) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var start := _nearest_cell(from)
	var finish := _nearest_cell(destination)
	if not _valid_cell(start) or not _valid_cell(finish): return result
	var ids := _nav.get_id_path(start, finish)
	if ids.is_empty(): return result
	for i in range(1, ids.size()):
		if i < ids.size() - 1 and ids[i] - ids[i - 1] == ids[i + 1] - ids[i]: continue
		result.append(Vector3(ids[i].x, 0, ids[i].y))
	if result.is_empty() or result[-1].distance_to(destination) > .12:
		result.append(destination)
	else:
		result[-1] = destination
	return result


func _update_preview() -> void:
	_preview_valid = _point_clear(_command_center)
	_preview_slots.clear()
	if _preview_valid: _preview_slots = _formation_slots(_command_center, _command_facing)
	_preview_valid = _preview_slots.size() == _selection.size() and not _preview_slots.is_empty()
	_show_ghosts(_preview_slots, true)


func _show_ghosts(slots: Array[Vector3], preview: bool) -> void:
	for j in _ghosts.size():
		var visible := j < slots.size()
		if visible and not preview:
			visible = true
			for unit in _units:
				if unit.position.distance_to(slots[j]) < .5: visible = false
		_ghosts[j].set_visible(visible)
		_ghost_rims[j].set_visible(visible)
		if visible:
			var fade := 1.0 if preview else minf(1, _destination_timer)
			_ghosts[j].set_transform(slots[j] + Vector3(0, .38, 0), Quaternion(Vector3.UP, _command_facing), Vector3.ONE)
			_ghosts[j].set_color(Color(ICE, fade * (.19 + .04 * sin(elapsed * 4 + j))))
			_ghost_rims[j].set_position(slots[j] + Vector3(0, .07, 0))
			_ghost_rims[j].set_scale(Vector3.ONE * (1.0 + .06 * sin(elapsed * 3.0 + j)))


func _issue_command(center: Vector3, facing: float, queued: bool) -> void:
	if _selection.is_empty(): return
	if not _point_clear(center):
		ring_fx(center + Vector3(0, .12, 0), AMBER, .8)
		_destination_timer = 0
		return
	var slots := _formation_slots(center, facing)
	if slots.size() != _selection.size(): return
	# Greedy nearest-slot assignment avoids avoidable crossing at the destination.
	var remaining := slots.duplicate()
	var assignments: Array[Dictionary] = []
	for index in _selection:
		var unit: Dictionary = _units[index]
		if queued and unit.orders.size() >= MAX_ORDERS: continue
		var from: Vector3 = unit.orders[-1] if queued and not unit.orders.is_empty() else unit.position
		var nearest := 0
		for j in range(1, remaining.size()):
			if from.distance_squared_to(remaining[j]) < from.distance_squared_to(remaining[nearest]): nearest = j
		var target: Vector3 = remaining[nearest]
		remaining.remove_at(nearest)
		var path := _path_to(from, target)
		if path.is_empty(): continue
		assignments.append({"index": index, "target": target, "path": path})
	if assignments.is_empty():
		ring_fx(center, AMBER, .8)
		return
	for assignment in assignments:
		var unit: Dictionary = _units[assignment.index]
		if not queued:
			unit.orders.clear()
			unit.path.clear()
		unit.orders.append(assignment.target)
		if unit.path.is_empty(): unit.path = _path_to(unit.position, assignment.target)
		unit.stuck = 0.0
	_preview_slots = slots
	_command_facing = facing
	_destination_timer = 12.0
	_command_done = true
	_build_route(_units[assignments[0].index].position, assignments[0].path)
	ring_fx(center + Vector3(0, .04, 0), ICE, 1.5)


func _move_unit(index: int, delta: float) -> void:
	var u: Dictionary = _units[index]
	var velocity: Vector3 = Vector3.ZERO
	var moving: bool = not u.path.is_empty()
	if moving:
		var target: Vector3 = u.path[0]
		var distance: float = u.position.distance_to(target)
		if distance < .2:
			u.path.pop_front()
			if u.path.is_empty():
				u.orders.pop_front()
				u.arrival = 1.0
				if not u.orders.is_empty(): u.path = _path_to(u.position, u.orders[0])
				elif _arrival_cooldown <= 0:
					ring_fx(u.position + Vector3(0, .05, 0), ICE, .7)
					_arrival_cooldown = .16
			return
		var speed := 4.4
		velocity = (target - u.position).normalized() * minf(speed, distance * 5.5)
		# Units intentionally pass through one another; only scenery blocks movement.
		var next: Vector3 = u.position + velocity * delta
		if not _point_clear(next):
			var x_only: Vector3 = u.position + Vector3(velocity.x * delta, 0, 0)
			var z_only: Vector3 = u.position + Vector3(0, 0, velocity.z * delta)
			if _point_clear(x_only): next = x_only
			elif _point_clear(z_only): next = z_only
			else: next = u.position
		var step: float = next.distance_to(u.position)
		u.position = next
		u.distance += step
		u.stuck = u.stuck + delta if step < delta * .12 else 0.0
		if u.stuck > 1.2:
			u.path = _path_to(u.position, u.orders[0])
			u.stuck = 0.0
		if velocity.length_squared() > .08:
			u.yaw = lerp_angle(u.yaw, atan2(-velocity.x, -velocity.z), 1 - exp(-delta * 8))
	else:
		velocity = Vector3.ZERO
	u.velocity = u.velocity.lerp(velocity, 1 - exp(-delta * 9))
	u.selected = move_toward(u.selected, 1.0 if _selection.has(index) else (.35 if _hovered == index else 0.0), delta * 7)
	u.arrival = maxf(0, u.arrival - delta * 2.5)


func _pose_unit(index: int) -> void:
	var u: Dictionary = _units[index]
	var q := Quaternion(Vector3.UP, u.yaw)
	var moving: float = minf(1, u.velocity.length() / 4.4)
	var bob := sin(elapsed * 3 + index * .8) * .045 if not reduced_motion else 0.0
	var squash := sin(u.arrival * PI) * .12 if not reduced_motion else 0.0
	var body_scale := Vector3(1 + squash * .5, 1 - squash, 1 + squash * .5)
	var body_position: Vector3 = u.position + Vector3(0, UNIT_HALF_HEIGHTS[u.type] * body_scale.y + .12 + bob + u.selected * .055, 0)
	var body_rotation := q * Quaternion(Vector3.RIGHT, -.1 * moving if not reduced_motion else 0.0)
	u.body.set_transform(body_position, body_rotation, body_scale)
	_reflections.pose(u.body, body_position, body_rotation, body_scale)
	var highlight: float = u.selected * .08 + u.arrival * .15
	u.body.set_color(u.color.darkened(.23).lerp(u.color, highlight))
	u.body.set_secondary_color(u.color.lerp(WHITE, highlight))
	_reflections.set_color(u.body, u.color.darkened(.23).lerp(u.color, highlight))
	_reflections.set_secondary_color(u.body, u.color.lerp(WHITE, highlight))
	u.rim.set_visible(u.selected > .01)
	u.rim.set_transform(u.position + Vector3(0, .075, 0), q * FLAT, Vector3.ONE * (.8 + .2 * u.selected + .08 * u.arrival))
	u.rim.set_color(WHITE)
	if u.shadow is MoldHandle: u.shadow.set_position(u.position + Vector3(0, .022, 0))
	u.occlusion.set_transform(body_position, body_rotation, body_scale)
	u.occlusion.set_visible(u.selected > .5 and _behind_building(body_position))


func _behind_building(point: Vector3) -> bool:
	var ray_origin := camera.project_ray_origin(camera.unproject_position(point))
	for bounds in _building_occluders:
		if bounds.intersects_segment(ray_origin, point) != null: return true
	return false


func _build_route(start: Vector3, points: Array[Vector3]) -> void:
	if _route != null and _route.is_valid: _route.release()
	_route_points.clear()
	_route_points.append(start + Vector3(0, .13, 0))
	for p in points:
		if p.distance_to(_route_points[-1]) > .18: _route_points.append(p + Vector3(0, .13, 0))
	if _route_points.size() < 2: return
	var path_points: Array[MoldPolylinePoint] = []
	_route_length = 0.0
	for i in _route_points.size():
		var p := _route_points[i]
		path_points.append(MoldPolylinePoint.new(Vector3(p.x, -p.z, 0), ICE, 1.0))
		if i > 0: _route_length += p.distance_to(_route_points[i - 1])
	var path := MoldPolyline.new(path_points, .07, false, MoldPolyline.Join.ROUND, MoldPolyline.Cap.ROUND)
	_route = world.create_polyline(path, MoldStyle.transparent(Color(ICE, .65)))
	_route.set_rotation(FLAT)
	_route.set_position(Vector3(0, .13, 0))
	_route_age = 0


func _update_route(delta: float) -> void:
	_route_age += delta
	if _route != null and _route.is_valid:
		_route.set_polyline_reveal(clampf(_route_age / .24, 0, 1))
		_route.set_color(Color(ICE, clampf(1 - (_route_age - 3.0) / 3.0, 0, .65)))
		_route.set_visible(_route_age < 6)
	_route_marker.set_visible(_route_age < 5.5 and _route_points.size() > 1)
	if _route_age < 5.5 and _route_points.size() > 1:
		var distance := fmod(_route_age * 7, maxf(.01, _route_length))
		for i in range(1, _route_points.size()):
			var segment := _route_points[i].distance_to(_route_points[i - 1])
			if distance <= segment:
				_route_marker.set_position(_route_points[i - 1].lerp(_route_points[i], distance / maxf(.01, segment)) + Vector3(0, .04, 0))
				break
			distance -= segment


func _update_interface(delta: float) -> void:
	_tray_open = move_toward(_tray_open, 1.0 if not _selection.is_empty() else 0.0, delta * 4.5)
	var shift := Vector2(0, 0 if reduced_motion else (1 - _tray_open) * (1 - _tray_open) * 18)
	var smooth := 1 - exp(-delta * 14)
	for item in _tray:
		item.set_position(Vector2(640, 655) + shift)
		item.control.modulate = Color(1, 1, 1, _tray_open)
		item.set_visible(_tray_open > .001)
	for i in _unit_icons.size():
		var icon: Dictionary = _unit_icons[i]
		icon.emphasis = lerpf(icon.emphasis, 1.0 if _selection.has(i) else 0.0, smooth)
		icon.rim.set_visible(_tray_open > .001)
		icon.rim.set_position(icon.position + shift + Vector2(0, 16))
		icon.rim.set_scale(Vector2(.4 + icon.emphasis * .6, 1))
		icon.rim.set_color(Color(_units[i].color, icon.emphasis * _tray_open * .85))
		for handle in icon.parts:
			handle.set_visible(_tray_open > .001)
			handle.set_position(icon.position + shift + Vector2(0, 0 if reduced_motion else -icon.emphasis * 3 - _units[i].arrival * 2))
			handle.control.modulate = Color(1, 1, 1, _tray_open * (.22 + icon.emphasis * .78))
	for mode in 3:
		var icon: Dictionary = _formation_icons[mode]
		icon.emphasis = lerpf(icon.emphasis, 1.0 if _formation == mode else 0.0, smooth)
		icon.rim.set_visible(_tray_open > .001)
		icon.rim.set_position(icon.position + shift)
		icon.rim.set_scale(Vector2.ONE * (1 if reduced_motion else 1.15 - icon.emphasis * .15))
		icon.rim.set_color(Color(AMBER, icon.emphasis * _tray_open * .8))
		for j in icon.dots.size():
			var handle: MoldUiHandle = icon.dots[j]
			handle.set_visible(_tray_open > .001)
			handle.set_position(icon.position + _formation_offset(j, 5, mode) * 4.5 + shift)
			handle.set_color(Color(WHITE.lerp(AMBER, icon.emphasis), _tray_open * (.3 + icon.emphasis * .7)))
	var dragging := _left_down and _box_end.distance_to(_box_start) > 7
	_drag_fill.set_visible(dragging)
	for corner in _drag_corners: corner.set_visible(dragging)
	if dragging:
		var rect := Rect2(hud_point(_box_start), hud_point(_box_end) - hud_point(_box_start)).abs()
		_drag_fill.set_position(rect.get_center())
		_drag_fill.set_scale(Vector2(maxf(1, rect.size.x), maxf(1, rect.size.y)))
		for i in 4:
			var side := Vector2(-1 if i % 2 == 0 else 1, -1 if i < 2 else 1)
			var p := rect.get_center() + side * rect.size * .5
			_drag_corners[i * 2].set_position(p - Vector2(side.x * 6, 0))
			_drag_corners[i * 2 + 1].set_position(p - Vector2(0, side.y * 6))
			_drag_corners[i * 2 + 1].set_rotation(PI / 2)
	_hint_alpha = lerpf(_hint_alpha, 0.0 if _command_done or demo_mode or elapsed > 35 else 1.0, 1 - exp(-delta * 6))
	for i in _hint.size():
		_hint[i].control.modulate = Color(1, 1, 1, _hint_alpha * ((.8 if reduced_motion else .7 + .1 * sin(elapsed * 3)) if i == (2 if _selection_done else 1) else .4))


func _run_demo() -> void:
	var phase := floori(maxf(0, elapsed - 1.0) / 7.5)
	if phase == _demo_phase: return
	_demo_phase = phase
	var chosen: Array[int] = []
	for i in 12: chosen.append(i)
	_set_selection(chosen)
	_formation = phase % 3
	var destinations := [Vector3(0, 0, -11), Vector3(-19, 0, 9), Vector3(18, 0, -10), Vector3(0, 0, 10)]
	_command_center = destinations[phase % destinations.size()]
	_command_facing = _group_facing(_command_center)
	_issue_command(_command_center, _command_facing, false)
