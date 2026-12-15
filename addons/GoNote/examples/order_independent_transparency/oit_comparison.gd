extends Node3D

var camera: Camera3D
var oit: MoldOitController
var reversed := false
var opacity := 0.35
var layout: Dictionary
var orbit := true
var angle := 0.0
var label: Label
var opacity_label: Label
var panel: Panel

func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	layout = JSON.parse_string(FileAccess.get_file_as_string("res://examples/order_independent_transparency/mixed_primitives.json"))
	opacity = layout.opacity
	if OS.has_environment("MOLD_OIT_CAPTURE"): orbit = false
	camera = Camera3D.new()
	camera.fov = layout.fov
	camera.near = layout.near
	camera.far = layout.far
	add_child(camera)
	camera.make_current()
	update_camera()
	oit = MoldRuntime.enable_oit(get_viewport())
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = data_color(layout.background)
	add_child(environment)
	build()
	# Ordinary opaque meshes also exercise the scene-depth integration.
	add_box("Occluder",data_vector(layout.occluderSize),data_vector(layout.occluderPosition),data_color(layout.occluderColor))
	add_box("Floor",data_vector(layout.floorSize),data_vector(layout.floorPosition),data_color(layout.floorColor))
	if OS.get_environment("MOLD_OIT_BACKEND") == "adaptive_voxel": oit.backend = MoldOitController.Backend.ADAPTIVE_VOXEL
	build_ui()
	get_viewport().size_changed.connect(resize_ui)
	resize_ui()
	if OS.has_environment("MOLD_OIT_CAPTURE"):
		await get_tree().create_timer(2.0).timeout
		RenderingServer.force_draw()
		get_viewport().get_texture().get_image().save_png(OS.get_environment("MOLD_OIT_CAPTURE"))
		print("OIT_CAPTURE ",oit.status()," draws=",oit.last_draw_count())
		get_tree().quit(0 if oit.status()=="OIT available" and oit.last_draw_count()>0 else 1)

func build() -> void:
	$Geometry.rebuild(opacity,reversed,"sample")

func add_box(node_name: String, dimensions: Vector3, location: Vector3, color: Color) -> void:
	var box := MeshInstance3D.new()
	box.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	box.mesh = mesh
	box.position = location
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	box.material_override = material
	add_child(box)

func build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	panel = Panel.new()
	panel.size = Vector2(800,360)
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.015,0.015,0.015,0.85)
	background.border_color = Color(0.035,0.035,0.035)
	background.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel",background)
	var theme := Theme.new()
	theme.default_font_size = 14
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Arial"])
	theme.default_font = font
	panel.theme = theme
	canvas.add_child(panel)
	var content := VBoxContainer.new()
	content.position = Vector2(8,4)
	content.size = Vector2(784,352)
	content.add_theme_constant_override("separation",4)
	panel.add_child(content)
	var title := add_label(content,"Transparency Comparison")
	title.add_theme_font_size_override("font_size",25)
	var bold := SystemFont.new()
	bold.font_names = PackedStringArray(["Arial"])
	bold.font_weight = 700
	title.add_theme_font_override("font",bold)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 6
	content.add_child(spacer)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation",0)
	content.add_child(modes)
	var group := ButtonGroup.new()
	for text in ["Native compatible","Batched","Weighted blended","AdaptiveVoxel"]:
		var button := Button.new()
		button.text = text
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = text == ["Weighted blended","AdaptiveVoxel"][oit.backend]
		button.custom_minimum_size.y = 35
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func():
			var mode := ["Native compatible","Batched","Weighted blended","AdaptiveVoxel"].find(button.text)
			$Geometry.set_ordering_mode(mode if mode < 2 else -1)
			oit.oit_enabled = mode >= 2
			oit.backend = maxi(0,mode-2) as MoldOitController.Backend)
		modes.add_child(button)
	var options := HBoxContainer.new()
	content.add_child(options)
	var rotation := CheckBox.new()
	rotation.text = "Orbit camera"
	rotation.button_pressed = orbit
	rotation.custom_minimum_size.x = 155
	rotation.toggled.connect(func(value): orbit = value)
	options.add_child(rotation)
	var reverse := CheckBox.new()
	reverse.text = "Reverse insertion order"
	reverse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reverse.toggled.connect(func(value): reversed = value; build())
	options.add_child(reverse)
	var reset := Button.new()
	reset.text = "Reset view"
	reset.custom_minimum_size.x = 110
	reset.pressed.connect(func(): angle = 0.0; update_camera())
	options.add_child(reset)
	opacity_label = add_label(content,"Opacity  %.2f" % opacity)
	var slider := HSlider.new()
	slider.min_value = 0.05
	slider.max_value = 0.98
	slider.step = 0.001
	slider.value = opacity
	slider.value_changed.connect(func(value): opacity = value; opacity_label.text = "Opacity  %.2f" % opacity; build())
	content.add_child(slider)
	label = add_label(content,"")
	var explanation := add_label(content,"White bar: opaque occluder")
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func add_label(parent: Node, text: String) -> Label:
	var result := Label.new()
	result.text = text
	parent.add_child(result)
	return result

func resize_ui() -> void:
	var ui_scale := maxf(0.65,get_viewport().get_visible_rect().size.x/1440.0)
	panel.scale = Vector2.ONE*ui_scale
	panel.position = Vector2(24,24)*ui_scale

func update_camera() -> void:
	var target := data_vector(layout.cameraTarget)
	camera.position = target + data_vector(layout.cameraOffset).rotated(Vector3.UP, angle)
	camera.look_at(target)

func _process(delta: float) -> void:
	if orbit: angle = fposmod(angle + delta*layout.orbitSpeed, TAU)
	update_camera()
	label.text = "%s  |  %d OIT draws" % [oit.ordering_status(),oit.last_draw_count()] if oit.oit_enabled else "Native / batched ordering"

func data_vector(value: Array) -> Vector3:
	return Vector3(value[0],value[1],value[2])

func data_color(value: Array) -> Color:
	return Color(value[0],value[1],value[2])
