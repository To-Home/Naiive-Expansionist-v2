extends Node3D

## A camera-fixed HUD with a scene-authored MoldPrimitiveControl speedometer.
##
## Mold owns the gauge plate, disc rims, ticks, dividers, and boost feedback. Native
## Godot labels remain responsible for text shaping and accessibility. All HUD
## gauge geometry is authored in speedometer.tscn; only color and arc span are
## mutated while the simulated car accelerates.

const CANVAS_HEIGHT := 9.0
const TICK_COUNT := 41
const MAX_SPEED := 280.0
const SPEED_TOPS: Array[float] = [0.0, 52.0, 88.0, 128.0, 172.0, 224.0, MAX_SPEED]

const TRACK := Color(0.72, 0.80, 0.86, 0.16)
const WHITE := Color(0.94, 0.97, 0.98, 0.98)
const CYAN := Color(0.18, 0.82, 1.0, 0.95)
const AMBER := Color(1.0, 0.74, 0.14, 1.0)
const REDLINE := Color(1.0, 0.22, 0.28, 0.92)

@onready var interface: CanvasLayer = $Interface
@onready var showcase_block: CharacterBody3D = $ThirdPersonShowcaseWorld/ThirdPersonBlock

var world: MoldUiLayer
var handles: Array[MoldUiHandle] = []
@onready var speedometer: Control = $Interface/Speedometer
var tach_tracks: Array[MoldPrimitiveControl] = []
var tach_fills: Array[MoldPrimitiveControl] = []

var boost_fill: MoldPrimitiveControl
var boost_ready_disc_rim: MoldPrimitiveControl

var speed_label: Label
var gear_label: Label
var boost_label: Label
var title_label: Label

var elapsed := 0.0
var speed := 96.0
var boost := 0.62
var rpm_normalized := 0.45
var gear := 3
var smoke_test := false
var smoke_frames := 0
var initial_block_position := Vector3.ZERO


func _enter_tree() -> void:
	var args := OS.get_cmdline_user_args()
	smoke_test = "--smoke-test" in args


func _ready() -> void:
	initial_block_position = showcase_block.global_position

	world = MoldUiLayer.new()
	world.name = "UiShowcaseGraphics"
	interface.add_child(world)
	_layout_layer()

	_bind_speedometer()
	_build_decoration()
	_build_copy()
	get_viewport().size_changed.connect(_layout_hud)
	_layout_hud()
	_update_hud()


func _process(delta: float) -> void:
	elapsed += delta
	_update_simulation(delta)
	_update_hud()

	if smoke_test:
		smoke_frames += 1
		if smoke_frames >= 12:
			for component_path in ["MotionTracker", "NavigationCompass", "WeaponWheel"]:
				var component := get_node_or_null(component_path)
				if component == null or component.get_script() == null or component.get("world") == null:
					push_error("UI showcase component failed to initialize: %s" % component_path)
					get_tree().quit(1)
					return
			if showcase_block.global_position.distance_to(initial_block_position) < 0.01:
				push_error("Third-person showcase block did not move during smoke test.")
				get_tree().quit(1)
				return
			print("MOLD_UI_SHOWCASE_SMOKE_OK port=gdscript")
			get_tree().quit()


func _exit_tree() -> void:
	for handle in handles:
		if handle and handle.is_valid:
			handle.release()
	handles.clear()
	tach_tracks.clear()
	tach_fills.clear()
	if world:
		world.dispose()
	world = null


func _bind_speedometer() -> void:
	for prefix in ["TachMinor", "TachMajor", "RedlineMinor", "RedlineMajor"]:
		tach_tracks.append(speedometer.get_node(prefix + "Track") as MoldPrimitiveControl)
		tach_fills.append(speedometer.get_node(prefix + "Fill") as MoldPrimitiveControl)
	boost_fill = speedometer.get_node("BoostFill") as MoldPrimitiveControl
	boost_ready_disc_rim = speedometer.get_node("BoostReady") as MoldPrimitiveControl
	speed_label = speedometer.get_node("Labels/Speed") as Label
	gear_label = speedometer.get_node("Labels/Gear") as Label
	boost_label = speedometer.get_node("Labels/Boost") as Label


func _build_decoration() -> void:
	# A few low-contrast lines keep the empty screen intentional without turning
	# the showcase into a dashboard.
	_add_fixed(MoldShape.line_2d(Vector3(-7.5, 2.7, 0), Vector3(-4.7, 2.7, 0), 0.015),
		MoldStyle.transparent(Color(0.25, 0.78, 1.0, 0.14)), Vector3.ZERO, -50)
	_add_fixed(MoldShape.line_2d(Vector3(-7.5, 2.55, 0), Vector3(-6.2, 2.55, 0), 0.008),
		MoldStyle.transparent(Color(0.75, 0.84, 0.9, 0.10)), Vector3.ZERO, -50)


func _build_copy() -> void:
	title_label = _make_label("UI Showcase", 20, Color(0.88, 0.94, 0.97, 0.92), HORIZONTAL_ALIGNMENT_LEFT)


func _update_simulation(delta: float) -> void:
	var target := 122.0 + sin(elapsed * 0.72) * 76.0 + sin(elapsed * 1.83) * 18.0
	speed = move_toward(speed, clampf(target, 18.0, 238.0), delta * 48.0)
	boost = clampf(0.58 + sin(elapsed * 0.46) * 0.48, 0.04, 1.0)

	gear = _gear_for_speed(speed)
	var lower_speed := SPEED_TOPS[maxi(0, gear - 1)] * (0.74 if gear > 1 else 0.0)
	var upper_speed := SPEED_TOPS[gear]
	rpm_normalized = clampf(remap(speed, lower_speed, upper_speed, 0.27, 1.0), 0.18, 1.0)


func _update_hud() -> void:
	speed_label.text = "%03d" % roundi(speed)
	gear_label.text = str(gear)
	var active_ticks := roundi(rpm_normalized * float(TICK_COUNT))
	var boost_ready := boost > 0.92

	var active_color := AMBER if boost_ready else WHITE
	_set_tach_fill(0, active_ticks, active_color)
	_set_tach_fill(1, ceili(float(active_ticks) / 5.0), active_color)
	_set_tach_fill(2, active_ticks - 35, REDLINE)
	_set_tach_fill(3, ceili(float(active_ticks - 35) / 5.0), REDLINE)

	var boost_span := maxf(deg_to_rad(1.0), deg_to_rad(164.0) * boost)
	boost_fill.shape.span_degrees = rad_to_deg(boost_span)
	boost_fill.style.color = AMBER if boost_ready else CYAN
	boost_label.text = "READY" if boost_ready else "N2O"
	boost_label.add_theme_color_override("font_color", AMBER if boost_ready else CYAN)
	boost_ready_disc_rim.style.color = Color(AMBER.r, AMBER.g, AMBER.b,
		0.42 + sin(elapsed * 6.0) * 0.22 if boost_ready else 0.0)


func _set_tach_fill(index: int, count: int, color: Color) -> void:
	var track := tach_tracks[index].shape
	var fill := tach_fills[index]
	count = clampi(count, 0, track.dash_count)
	# Keep the authored pitch fixed; only reveal complete dashes as RPM rises.
	var pitch := track.span_degrees / (float(track.dash_count) - track.dash_spacing)
	var span := pitch * (float(maxi(1, count)) - track.dash_spacing)
	fill.shape.dash_count = maxi(1, count)
	fill.shape.start_degrees = track.start_degrees
	fill.shape.span_degrees = span
	fill.style.color = color if count > 0 else Color(color.r, color.g, color.b, 0.0)


func _gear_for_speed(value: float) -> int:
	for index in range(1, SPEED_TOPS.size()):
		if value <= SPEED_TOPS[index]:
			return index
	return SPEED_TOPS.size() - 1


func _add_fixed(shape: MoldShape, style: MoldStyle, position: Vector3, order: int) -> MoldUiHandle:
	var handle := world.create(shape, style, _ui_state(order))
	handle.set_position(position)
	handles.append(handle)
	return handle


func _ui_state(order: int) -> int:
	return order


func _gauge_center() -> Vector3:
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
	var half_width := CANVAS_HEIGHT * aspect * 0.5
	return Vector3(half_width - 1.55, -CANVAS_HEIGHT * 0.5 + 1.50, 0.0)


func _layout_hud() -> void:
	_layout_layer()
	var center := _gauge_center()
	var pixels := get_viewport().get_visible_rect().size.y / CANVAS_HEIGHT
	speedometer.position = _screen_position(center)
	speedometer.scale = Vector2(pixels, -pixels)
	var labels: Control = speedometer.get_node("Labels")
	labels.scale = Vector2(1.0/pixels, -1.0/pixels)
	for child in labels.get_children():
		var label := child as Label
		var local: Vector2 = label.get_meta("gauge_position")
		label.position = Vector2(local.x,-local.y)*pixels - label.size * .5

	title_label.position = Vector2(42.0, 38.0)
	title_label.size = Vector2(360.0, 28.0)


func _make_label(text: String, font_size: int, color: Color,
		alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = alignment
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.88))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_font_size_override("font_size", font_size)
	interface.add_child(label)
	return label


func _screen_position(point: Vector3) -> Vector2:
	var viewport_size := get_viewport().get_visible_rect().size
	return viewport_size*.5 + Vector2(point.x,-point.y)*(viewport_size.y/CANVAS_HEIGHT)

func _layout_layer() -> void:
	if not world:return
	var viewport_size := get_viewport().get_visible_rect().size
	world.position = viewport_size*.5
	world.scale = Vector2(1,-1)*(viewport_size.y/CANVAS_HEIGHT)
