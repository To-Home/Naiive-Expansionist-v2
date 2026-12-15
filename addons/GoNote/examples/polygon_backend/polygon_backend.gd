extends Node3D

## Animated concave polygon field. Each polygon owns a renderer and changes vertices every frame.
@export_range(1, 2048, 1) var polygon_count := 256
@export var backend := MoldPolygonBackend.Mode.AUTO
@export var transform_animation := false
@export var animate := true
var _runtime: MoldRuntimeInstance
var _renderers: Array[MoldPolygonRenderer] = []
var _vertices := PackedVector3Array()
var _rest := PackedVector3Array([Vector3(-0.45,-0.45,0),Vector3(0.45,-0.45,0),Vector3(0.45,-0.09,0),Vector3(-0.09,-0.09,0),Vector3(-0.09,0.45,0),Vector3(-0.45,0.45,0)])
var _origins := PackedVector3Array()
var _cell := 1.0
var _time := 0.0
var _frame_ms := 0.0
var _update_ms := 0.0
var _sync_ms := 0.0
var _uploads := 0
var _upload_bytes := 0
var _active_transform_animation := false
var _active_backend := MoldPolygonBackend.Mode.AUTO
var _status: Label
var _count: SpinBox

func _ready() -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 21
	camera.position.z = 20
	add_child(camera)
	camera.make_current()
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.025,0.025,0.035)
	add_child(environment)
	_runtime = MoldRuntime.create_instance(self)
	_vertices.resize(_rest.size())
	_build_ui()
	_build()

func _build_ui() -> void:
	var overlay := CanvasLayer.new()
	add_child(overlay)
	var panel := PanelContainer.new()
	panel.position = Vector2(18,18)
	overlay.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,12)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	var title := Label.new()
	title.text = "Polygon Backend"
	box.add_child(title)
	_status = Label.new()
	box.add_child(_status)
	var controls := HBoxContainer.new()
	box.add_child(controls)
	var label := Label.new()
	label.text = "Polygons"
	controls.add_child(label)
	_count = SpinBox.new()
	_count.min_value = 1
	_count.max_value = 2048
	_count.value = polygon_count
	controls.add_child(_count)
	var apply := Button.new()
	apply.text = "Set"
	apply.pressed.connect(func(): _count.apply(); polygon_count = int(_count.value); _build())
	controls.add_child(apply)
	var mode := OptionButton.new()
	mode.clear()
	for name in MoldPolygonBackend.Mode:
		var mode_label: String = name.to_pascal_case().replace("Gpu", "GPU").replace("Cpu", "CPU")
		mode.add_item(mode_label, MoldPolygonBackend.Mode[name])
	mode.select(mode.get_item_index(backend))
	mode.item_selected.connect(func(index: int): backend = mode.get_item_id(index) as MoldPolygonBackend.Mode; _apply_backend())
	controls.add_child(mode)
	var pause := CheckButton.new()
	pause.text = "Animate"
	pause.button_pressed = animate
	pause.toggled.connect(func(value: bool): animate = value)
	controls.add_child(pause)
	var motion := OptionButton.new()
	motion.add_item("Point deformation")
	motion.add_item("Transform animation")
	motion.select(1 if transform_animation else 0)
	motion.item_selected.connect(func(index: int): transform_animation = index == 1; _build())
	box.add_child(motion)

func _build() -> void:
	for renderer in _renderers: renderer.dispose()
	_renderers.clear()
	polygon_count = clampi(polygon_count,1,2048)
	_count.value = polygon_count
	var columns := ceili(sqrt(polygon_count * 26.0 / 14.0))
	var rows := ceili(float(polygon_count) / columns)
	_cell = minf(26.0 / columns,14.0 / rows)
	_origins.resize(polygon_count)
	_active_backend = backend
	_active_transform_animation = transform_animation
	for i in polygon_count:
		_origins[i] = Vector3((i % columns - (columns-1)*0.5)*_cell,(floori(float(i)/columns)-(rows-1)*0.5)*_cell-2,0)
		_generate(i)
		var colors := PackedColorArray()
		for j in _rest.size(): colors.append(Color.from_hsv(fposmod(i*0.037+j/6.0,1),0.72,1))
		var renderer := _runtime.create_polygon(MoldPolygon.new(_rest if transform_animation else _vertices,colors),MoldStyle.transparent(Color.WHITE),null,backend)
		renderer.profile_synchronization = true
		var half := Vector3(.46*_cell,.40*_cell,.001)
		renderer.set_local_bounds(AABB(Vector3(-.45,-.45,-.001),Vector3(.9,.9,.002)) if transform_animation else AABB(_origins[i]-half,half*2))
		renderer.set_transform(global_transform * _animation_transform(i) if transform_animation else global_transform)
		_renderers.append(renderer)
	_update_ms = 0

func _apply_backend() -> void:
	for renderer in _renderers: renderer.backend = backend
	_active_backend = backend
	_update_ms = 0

func _animation_transform(index: int) -> Transform3D:
	var phase := _time + index*0.731
	var sx := 0.78 + 0.1*sin(phase*1.3)
	var sy := 0.78 + 0.1*cos(phase*1.1)
	var shear := 0.14*sin(phase*0.8)
	return Transform3D(Basis(Vector3(sx*_cell,0,0),Vector3(shear*_cell,sy*_cell,0),Vector3.BACK),_origins[index])

func _generate(index: int) -> void:
	var pose := _animation_transform(index)
	for j in _rest.size(): _vertices[j] = pose * _rest[j]

func _process(delta: float) -> void:
	if not _runtime: return
	if polygon_count != _renderers.size() or transform_animation != _active_transform_animation: _build()
	elif backend != _active_backend: _apply_backend()
	_sync_ms = 0
	var uploads_before := 0
	var bytes_before := 0
	for renderer in _renderers:
		_sync_ms += renderer.last_synchronization_milliseconds
		uploads_before += renderer.point_upload_count
		bytes_before += renderer.point_upload_bytes
	if animate:
		_time += delta
		var start := Time.get_ticks_usec()
		for i in _renderers.size():
			if transform_animation:
				_renderers[i].set_transform(global_transform * _animation_transform(i))
			else:
				_generate(i)
				_renderers[i].update_points(_vertices, PackedColorArray(), false)
		_update_ms = (Time.get_ticks_usec()-start)/1000.0
	else: _update_ms = 0
	_uploads = -uploads_before
	_upload_bytes = -bytes_before
	for i in _renderers.size():
		var renderer := _renderers[i]
		if not animate or not transform_animation:
			renderer.set_transform(global_transform * _animation_transform(i) if transform_animation else global_transform)
		_uploads += renderer.point_upload_count
		_upload_bytes += renderer.point_upload_bytes
	_frame_ms = lerpf(delta*1000 if _frame_ms <= 0 else _frame_ms,delta*1000,0.04)
	var gpu := 0
	for renderer in _renderers:
		if renderer.is_using_gpu_backend: gpu += 1
	_status.text = "%d polygons · %d vertices · %d triangles\nRequested: %s · Active: %d GPU / %d CPU\n%.2f ms/frame · %.2f ms animation update%s\n%.2f ms last sync pass · %d point uploads · %.1f KiB/frame" % [polygon_count,polygon_count*6,polygon_count*4,"Auto" if backend == 0 else "CPU",gpu,polygon_count-gpu,_frame_ms,_update_ms,"" if animate else " (paused)",_sync_ms,_uploads,_upload_bytes/1024.0]

func _exit_tree() -> void:
	if _runtime: _runtime.dispose()
	_runtime = null

func GetMeasurement() -> Dictionary:
	return {"update_ms": _update_ms, "sync_ms": _sync_ms, "point_uploads": _uploads,
		"point_bytes": _upload_bytes, "gpu": not _renderers.is_empty() and _renderers[0].is_using_gpu_backend}
