extends Node3D

var _runtime: MoldRuntimeInstance
var _handles: Array[MoldHandle] = []
var _time := 0.0

func _ready() -> void:
    _runtime = MoldRuntime.create_instance(self)
    # Register once; every shape shares this material identity.
    var material := preload("res://examples/custom_dissolve/custom_dissolve.tres")
    var registration := _runtime.register_material(material)
    for i in 10:
        var shape := MoldShape.sphere(0.78) if i < 5 else MoldShape.cuboid(Vector3(1.4,1.4,1.4),0.3)
        var color := Color(0.18,0.91,0.86) if i < 5 else Color(0.55,0.43,1.0)
        # Data 2 stores raw linear highlight RGB and brightness, independently per shape.
        var highlight := Color.from_hsv(float(i % 5) / 5.0, 0.75, 1.0).srgb_to_linear()
        var handle := _runtime.create(shape, MoldStyle.custom(registration,color,Vector4(0.0,5.0,i*3.17,0.06),
            Vector4(highlight.r,highlight.g,highlight.b,1.5)))
        handle.set_transform(Vector3((i%5-2)*2.25,1.25 if i<5 else -1.25,0),Quaternion.from_euler(Vector3(0.25,0.4,0.12)),Vector3.ONE)
        _handles.append(handle)
    _update_data()

func _process(delta: float) -> void:
    if $Overlay/Panel/Controls/Animate.button_pressed:
        _time += delta
    _update_data()

func _update_data() -> void:
    var controls := $Overlay/Panel/Controls
    var animated: bool = controls.get_node("Animate").button_pressed
    var progress: float = controls.get_node("Progress").value
    var frequency: float = controls.get_node("Frequency").value
    var edge: float = controls.get_node("Edge").value
    for i in _handles.size():
        # The plateau at either end demonstrates exact intact/invisible endpoints.
        var amount := clampf(0.5+0.65*sin(_time*0.8+i*0.55),0.0,1.0) if animated else progress
        _handles[i].set_shader_data(Vector4(amount,frequency,i*3.17,edge))
    controls.get_node("ProgressLabel").text = "Manual dissolve: %.2f (disable animation)" % progress
    controls.get_node("FrequencyLabel").text = "Noise frequency: %.1f" % frequency
    controls.get_node("EdgeLabel").text = "Edge width: %.3f" % edge

func _exit_tree() -> void:
    if _runtime: _runtime.dispose()
