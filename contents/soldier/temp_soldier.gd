extends Node3D

class_name temp_soldier

var dir = Vector3.ZERO

var mouse_in = false

var length = 1

var size_tween : Tween

#func _ready() -> void:
	#self.position.x += length-1

func _on_area_3d_mouse_entered() -> void:
	mouse_in = true
	if size_tween != null:
		size_tween.kill()
	size_tween = get_tree().create_tween()
	size_tween.tween_property(self, "scale", Vector3.ONE*1.2, 0.1)
	
	var rot_tween = get_tree().create_tween()
	rot_tween.tween_property(self, "rotation_degrees", Vector3(0,360,0), 0.2)
	
	brighten()
	on_arrow_mouse_entered.emit(self)
	

func _on_area_3d_mouse_exited() -> void:
	mouse_in = false
	if size_tween != null:
		size_tween.kill()
	size_tween = get_tree().create_tween()
	size_tween.tween_property(self, "scale", Vector3.ONE*0.8, 0.1)
	
	var rot_tween = get_tree().create_tween()
	rot_tween.tween_property(self, "rotation_degrees", Vector3(0,0,0), 0.2)
	
	darken()
	on_arrow_mouse_exited.emit(self)

signal on_arrow_pressed_to_dir
signal on_arrow_mouse_entered
signal on_arrow_mouse_exited

func _on_area_3d_input_event(camera: Node, event: InputEvent, event_position: Vector3, normal: Vector3, shape_idx: int) -> void:
	if event.is_action_pressed("l_click"):# or event.is_action_released("l_click"):
		on_arrow_pressed_to_dir.emit(dir, length)

@onready var cone: MeshInstance3D = $Cone
@onready var omni_light_3d: OmniLight3D = $OmniLight3D
@onready var arrow: CSGPolygon3D = $Arrow

func update_color(new_color : Color):
	omni_light_3d.light_color = new_color
	
	var mat : StandardMaterial3D = arrow.material
	new_color.a = 1
	mat.albedo_color = Color.WHITE
	cone.set_surface_override_material(0, mat)
	arrow.material = mat
	
func brighten():
	var t = self.create_tween()
	t.tween_property(omni_light_3d, "light_energy", 2, 0.1)
	
func darken():
	var t = self.create_tween()
	t.tween_property(omni_light_3d, "light_energy", 0.1, 0.1)

@onready var area_3d: Area3D = $Area3D

func _on_timer_timeout() -> void:
	area_3d.input_ray_pickable = true
	
