extends Node3D
var world: MoldRuntimeInstance
var other: MoldRuntimeInstance
var handles: Array = []
func _initialize_worlds() -> void:
	var settings := MoldWorldSettings.new()
	settings.transparent_ordering_mode = MoldWorldSettings.TransparentOrderingMode.WEIGHTED_BLENDED
	settings.lod_mode = MoldWorldSettings.LodMode.MANUAL
	world = MoldRuntime.create_instance(self,settings)
	var owner := Node3D.new()
	add_child(owner)
	other = MoldRuntime.create_instance(owner,settings)
func rebuild(alpha: float, reverse: bool, kind: String) -> void:
	if world == null: _initialize_worlds()
	for h in handles: h.release()
	handles.clear()
	if kind == "empty": return
	if kind == "dense-stack":
		for j in 48:
			var i := 47-j if reverse else j
			_add_sample(MoldShape.rectangle(Vector2(4,4)),[Color(1,0.1,0.1,alpha),Color(0.1,1,0.1,alpha),Color(0.1,0.1,1,alpha)][i%3],Vector3(0,0,-i*0.035),Quaternion.IDENTITY)
		return
	if kind == "sample":
		_build_sample(alpha, reverse)
		return
	for j in (1 if kind.ends_with("single") else 3):
		var i := 2-j if reverse else j
		var color: Color = [Color(1,0.1,0.1,alpha),Color(0.1,1,0.1,alpha),Color(0.1,0.1,1,alpha)][i]
		var target := other if kind == "multi-world" and i == 1 else world
		var shape := MoldShape.sphere(1.4) if kind == "sphere" else MoldShape.rectangle(Vector2(4,4),0.12)
		if kind.begins_with("pyramid"): shape = MoldShape.pyramid(5, 1.4, 3.0, 0.45)
		if kind == "mixed" and i == 1: shape = MoldShape.cuboid(Vector3(3.5,3.5,0.5))
		var h: MoldHandle
		if kind.begins_with("cpu-line") or kind == "gpu-line":
			var path := MoldPolyline.new([MoldPolylinePoint.new(Vector3(-1.5,-1,0)),MoldPolylinePoint.new(Vector3(0,1,0)),MoldPolylinePoint.new(Vector3(1.5,-1,0))],0.2)
			h = target.create_polyline(path,MoldStyle.transparent(color),null,MoldPolylineBackend.Mode.CPU if kind.begins_with("cpu-line") else MoldPolylineBackend.Mode.AUTO)
		else: h = target.create(shape,MoldStyle.transparent(color))
		if kind.begins_with("state"): h.set_render_state(MoldRenderState.new(1,1))
		if kind.begins_with("cull"):
			var rs := MoldRenderState.new()
			rs.face_cull = MoldRenderState.FaceCull.BACK if kind == "cull-back-single" else MoldRenderState.FaceCull.FRONT
			h.set_render_state(rs)
		h.set_transform(Vector3.ZERO,Quaternion(Vector3.UP,(i-1)*0.65 if not kind.ends_with("single") else 0.0),Vector3.ONE)
		if kind == "depth-stack": h.set_transform(Vector3(0,0,-i*0.5),Quaternion.IDENTITY,Vector3.ONE)
		handles.append(h)

# Canonical scene data uses Godot coordinates.
func _build_sample(alpha: float, reverse: bool) -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://examples/order_independent_transparency/mixed_primitives.json"))
	var objects: Array = layout.objects
	for j in objects.size():
		var item: Dictionary = objects[objects.size()-1-j if reverse else j]
		var d: Array = item.dimensions
		var color := Color(item.color[0],item.color[1],item.color[2],clampf(alpha*item.opacityScale,0.01,0.95))
		var handle: MoldHandle
		if item.kind == "polyline":
			var points: Array[MoldPolylinePoint] = []
			for k in range(0,layout.polylineCoordinates.size(),3): points.append(MoldPolylinePoint.new(Vector3(layout.polylineCoordinates[k],layout.polylineCoordinates[k+1],layout.polylineCoordinates[k+2])))
			handle = world.create_polyline(MoldPolyline.new(points,d[0]),MoldStyle.transparent(color),null,MoldPolylineBackend.Mode.CPU)
		else:
			var shape: MoldShape
			match item.kind:
				"sphere": shape = MoldShape.sphere(d[0])
				"box": shape = MoldShape.cuboid(_data_vector(d))
				"cylinder": shape = MoldShape.cylinder(d[0],d[1])
				"cone": shape = MoldShape.cone(d[0],d[1])
				"torus": shape = MoldShape.torus(d[0],d[1])
				"rectangle": shape = MoldShape.rectangle(Vector2(d[0],d[1]))
				"triangle": shape = MoldShape.regular_polygon(3,d[0])
			handle = world.create(shape,MoldStyle.transparent(color))
		var q: Array = item.rotation
		handle.set_transform(_data_vector(item.position),Quaternion(q[0],q[1],q[2],q[3]),Vector3.ONE)
		handles.append(handle)

func _data_vector(value: Array) -> Vector3:
	return Vector3(value[0],value[1],value[2])

func _add_sample(shape: MoldShape, color: Color, position: Vector3, rotation: Quaternion) -> void:
	var handle := world.create(shape,MoldStyle.transparent(color))
	handle.set_transform(position,rotation,Vector3.ONE)
	handles.append(handle)

func _process(_delta: float) -> void:
	if world == null: return
	var camera = get_viewport().get_meta("mold_oit_controller") if get_viewport().has_meta("mold_oit_controller") else null
	var mode: int = ordering_override if ordering_override >= 0 else (1 if camera == null or not camera.oit_enabled else camera.backend + 2)
	world.transparent_ordering_mode = mode
	other.transparent_ordering_mode = mode

var ordering_override := -1
func set_ordering_mode(mode: int) -> void:
	ordering_override = mode
