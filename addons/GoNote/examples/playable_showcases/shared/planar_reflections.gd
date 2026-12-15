extends RefCounted
## Retained Mold copies, reflected across a horizontal receiver plane.
## Opaque scene -> depth-free receiver (-100) -> solid stencil readers (-90)
## -> surface details (-80) -> normal transparent effects and HUD.
## Sources must remain above plane_y; mirrored copies then remain below the receiver.
## Source transforms are explicit: no private Mold state or per-frame geometry copies.

const RECEIVER_ORDER := -100
const REFLECTION_ORDER := -90
const OVERLAY_ORDER := -80
var plane_y: float
var reference: int
var darkening: float
var _world: MoldRuntimeInstance
var _shapes: Dictionary = {}
var _polygons: Dictionary = {}
var _enabled := true
var _reader_reference: int

func _init(world: MoldRuntimeInstance, height: float, stencil_reference := 1, shade := .52) -> void:
	_world = world
	plane_y = height
	reference = clampi(stencil_reference, 1, 255)
	_reader_reference = reference
	darkening = clampf(shade, 0, 1)

func surface_state(write := true, order := RECEIVER_ORDER) -> MoldRenderState:
	return MoldRenderState.new(1, order, MoldRenderState.DepthTest.LESS_EQUAL,
		MoldRenderState.DepthWrite.DISABLED,
		MoldRenderState.StencilFlags.WRITE if write else MoldRenderState.StencilFlags.DISABLED,
		MoldRenderState.StencilCompare.ALWAYS, reference if write else 0)

func overlay_state(order := OVERLAY_ORDER) -> MoldRenderState:
	return surface_state(false, order)

func reader_state() -> MoldRenderState:
	return MoldRenderState.new(1, REFLECTION_ORDER, MoldRenderState.DepthTest.LESS_EQUAL,
		MoldRenderState.DepthWrite.ENABLED, MoldRenderState.StencilFlags.READ,
		MoldRenderState.StencilCompare.EQUAL, _reader_reference,
		MoldRenderState.FaceCull.DISABLED)

func shade_color(color: Color) -> Color:
	return color.darkened(darkening)

func reflection_style(source: MoldStyle) -> MoldStyle:
	assert(source.mode != MoldStyle.BlendMode.CUSTOM, "Reflection copies use Mold's stock shading contract.")
	var style := source.duplicate_style()
	# Alpha 1 still uses the transparent pass so priority and stencil reads apply.
	style.mode = MoldStyle.BlendMode.TRANSPARENT
	style.color = shade_color(source.color)
	style.secondary_color = shade_color(source.secondary_color)
	style.emission_strength = 0.0
	if style.gradient_space == MoldStyle.GradientSpace.WORLD:
		style.gradient_direction.y = -style.gradient_direction.y
	return style

func register_shape(source: MoldHandle, shape: MoldShape, style: MoldStyle, position: Vector3,
		rotation := Quaternion.IDENTITY, scale := Vector3.ONE) -> MoldHandle:
	if _shapes.has(source): return _shapes[source].copy
	var copy := _world.create(shape, reflection_style(style), reader_state())
	_shapes[source] = {"copy": copy, "visible": true, "position": position,
		"rotation": rotation, "scale": scale, "color": style.color}
	pose(source, position, rotation, scale)
	return copy

func pose(source: MoldHandle, position: Vector3, rotation := Quaternion.IDENTITY, scale := Vector3.ONE) -> void:
	if not _shapes.has(source): return
	var pair: Dictionary = _shapes[source]
	pair.position = position
	pair.rotation = rotation
	pair.scale = scale
	pair.copy.set_transform(mirror_position(position), mirror_rotation(rotation), Vector3(scale.x, -scale.y, scale.z))

func set_color(source: MoldHandle, color: Color) -> void:
	if not _shapes.has(source): return
	_shapes[source].color = color
	_shapes[source].copy.set_color(shade_color(color))

func set_secondary_color(source: MoldHandle, color: Color) -> void:
	if _shapes.has(source): _shapes[source].copy.set_secondary_color(shade_color(color))

func set_shape(source: MoldHandle, shape: MoldShape) -> void:
	if _shapes.has(source): _shapes[source].copy.set_shape(shape)

func set_line_positions(source: MoldHandle, start: Vector3, end: Vector3) -> void:
	if _shapes.has(source): _shapes[source].copy.set_line_positions(start, end)

func set_visible(source: MoldHandle, visible: bool) -> void:
	if not _shapes.has(source): return
	_shapes[source].visible = visible
	_shapes[source].copy.set_visible(visible and _enabled)

func register_polygon(source: MoldPolygonRenderer, polygon: MoldPolygon, style: MoldStyle) -> MoldPolygonRenderer:
	if _polygons.has(source): return _polygons[source].copy
	# The style multiplies the polygon's retained per-vertex colors; those colors
	# stay intact, avoiding both lost wing detail and double darkening.
	var copy := _world.create_polygon(polygon, reflection_style(style), reader_state())
	_polygons[source] = {"copy": copy, "visible": true, "transform": Transform3D.IDENTITY}
	return copy

func pose_polygon(source: MoldPolygonRenderer, transform: Transform3D) -> void:
	if not _polygons.has(source): return
	_polygons[source].transform = transform
	_polygons[source].copy.set_transform(mirror_transform(transform))

func set_polygon_visible(source: MoldPolygonRenderer, visible: bool) -> void:
	if not _polygons.has(source): return
	_polygons[source].visible = visible
	_polygons[source].copy.set_visible(visible and _enabled)

func mirror_position(position: Vector3) -> Vector3:
	return Vector3(position.x, 2.0 * plane_y - position.y, position.z)

static func mirror_rotation(rotation: Quaternion) -> Quaternion:
	return Quaternion(-rotation.x, rotation.y, -rotation.z, rotation.w)

func mirror_transform(transform: Transform3D) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(1, -1, 1)) * transform.basis, mirror_position(transform.origin))

func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	for pair in _shapes.values(): pair.copy.set_visible(enabled and pair.visible)
	for pair in _polygons.values(): pair.copy.set_visible(enabled and pair.visible)

## Diagnostic isolation: a mismatched reference must draw no reflected pixels.
func set_reader_reference(value: int) -> void:
	_reader_reference = clampi(value, 1, 255)
	var state := reader_state()
	for pair in _shapes.values(): pair.copy.set_render_state(state)
	for pair in _polygons.values(): pair.copy.set_render_state(state)

func get_state() -> Dictionary:
	var visible := 0
	for pair in _shapes.values():
		if pair.visible and _enabled: visible += 1
	for pair in _polygons.values():
		if pair.visible and _enabled: visible += 1
	return {"plane_y": plane_y, "reference": reference, "reader_reference": _reader_reference,
		"darkening": darkening, "shapes": _shapes.size(), "polygons": _polygons.size(),
		"visible": visible, "enabled": _enabled, "receiver_order": RECEIVER_ORDER,
		"reflection_order": REFLECTION_ORDER, "overlay_order": OVERLAY_ORDER}
