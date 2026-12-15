extends Node3D
## Keep dimensions in shape descriptors: SetScale would stretch the fillets instead.
const COUNT := 100
const PALETTE := [Color(.18,.91,.86), Color(1,.48,.35), Color(.68,.52,1), Color(1,.79,.32)]
var _runtime: MoldRuntimeInstance
var _handles: Array[MoldHandle] = []
var _time := 0.0
var _speed := 1.0
var _paused := false
var _warm_misses := 0
var _update_ms := 0.0

func _ready() -> void:
	var settings := MoldWorldSettings.new()
	settings.capacity = 128
	settings.lod_mode = MoldWorldSettings.LodMode.MANUAL
	settings.transparent_ordering_mode = MoldWorldSettings.TransparentOrderingMode.BATCHED
	_runtime = MoldRuntime.create_instance(self, settings)
	for i in COUNT:
		var color: Color = PALETTE[i / 25]
		_handles.append(_runtime.create(_shape(i), MoldStyle.dual_directional(Color(color.r*.3,color.g*.3,color.b*.3),color,Vector3(.35,1,.2))))
	_animate_shapes()
	_warm_misses = _runtime.statistics.mesh_cache_misses
	$Overlay/Pause.toggled.connect(func(value: bool): _paused = value)
	$Overlay/Speed.value_changed.connect(func(value: float): _speed = value)

func _wave(phase: float) -> float:
	return .5 + .5 * sin(phase)

func _shape(index: int) -> MoldShape:
	var family := index / 25
	var cell := index % 25
	var phase := _time * 1.2 + cell * .57 + family * .8
	var size := 1.65 if cell == 0 else .48
	var width := size * (.48 + .4 * _wave(phase))
	var height := size * (.55 + .95 * _wave(phase + 1.3))
	var depth := size * (.5 + .35 * _wave(phase + 2.1))
	# Never cross zero: sharp shapes deliberately use a different topology.
	var roundness := .08 + .9 * _wave(phase * .83)
	match family:
		0: return MoldShape.cuboid(Vector3(width,height,depth),roundness,MoldShape.Detail.MEDIUM)
		1: return MoldShape.cylinder(width*.5,height,roundness,MoldShape.Detail.MEDIUM)
		2: return MoldShape.regular_prism(5,width*.5,height,roundness,MoldShape.Detail.MEDIUM)
		_: return MoldShape.line_3d(Vector3(-width*.4,-height*.5,0),Vector3(width*.4,height*.5,depth*.35*sin(phase)),width*.48,roundness,MoldShape.Detail.MEDIUM)

func _animate_shapes() -> void:
	for i in COUNT:
		var family := i / 25
		var cell := i % 25
		var x := (family - 1.5) * 4.8
		var y := .9
		if cell > 0:
			x += ((cell-1)%4-1.5)*.88
			y = -1.25-((cell-1)/4)*.57
		_handles[i].set_shape(_shape(i))
		var rotation := Quaternion.from_euler(Vector3(.314,.436+.279*sin(_time*.4+family),-.14))
		_handles[i].set_transform(Vector3(x,y,0),rotation,Vector3.ONE)

func _process(delta: float) -> void:
	if not _paused:
		_time += delta * _speed
		var start := Time.get_ticks_usec()
		_animate_shapes()
		_update_ms = lerpf(_update_ms,(Time.get_ticks_usec()-start)/1000.0,.08)
	var stats := _runtime.statistics
	$Overlay/Status.text = "100 ANIMATED SHAPES     /     %d SHARED MESHES     /     %d NEW MESHES SINCE START     /     %.2f ms CPU update" % [stats.cached_mesh_count,stats.mesh_cache_misses-_warm_misses,0.0 if _paused else _update_ms]
	$Overlay/SpeedLabel.text = "Speed %.2f×" % _speed

func _exit_tree() -> void:
	if _runtime: _runtime.dispose()
